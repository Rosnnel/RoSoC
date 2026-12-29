`timescale 1ns / 1ps
`include "RoSCore_Profile.vh"

// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
// Revision 2026-11-02: camino corto para alineacion de datos, sin nueva etapa.

// Four-stage, in-order, two-issue RV32I core. Lane 0 accepts every RV32I
// instruction. Lane 1 accepts an independent integer ALU instruction or a
// safe conditional branch; the single data bus remains owned by lane 0.
// Both lanes retire together and in program order. M, when enabled, uses
// only lane 0 without a companion; EX waits while older MEM/WB drains once.
module ROSCoreRV32IDualIssue #(
    parameter EnableM=1,
    parameter PhysicalLanes=2,
    parameter EarlyLoadForward=1,
    parameter FetchDuringMemoryWait=1,
    parameter EarlyBranchResolution=1,
    parameter BranchInSecondLane=1,
    // Alias historicos. Los parametros de replay al final son la interfaz actual.
    parameter RedirectPairCache=1,
    parameter RedirectCacheIndexBits=3,
    parameter EnableZba=1,
    parameter ZbaSecondLane=1,
    parameter EnableRedirectReplay=RedirectPairCache,
    parameter RedirectReplayIndexBits=RedirectCacheIndexBits,
    parameter EnableZbb=0,
    parameter ZbbSecondLane=1
)(
    clk,
    reset,
    InstructionRequest,
    InstructionAddress,
    InstructionData,
    InstructionDataSecond,
    InstructionReady,
    InstructionError,
    InstructionErrorSecond,
    DataRequest,
    DataWrite,
    DataAddress,
    DataWriteData,
    DataByteEnable,
    DataReadData,
    DataReady,
    DataError,
    StoreQueueEmpty,
    EnableSecondIssue,
    TrapValid,
    TrapCause,
    TrapPC,
    TrapValue,
    CommitValid,
    CommitPC,
    CommitInstruction,
    CommitValidSecond,
    CommitPCSecond,
    CommitInstructionSecond,
    ProfileEvents,
    ProfileRawMask
);

    input clk,reset;

    output InstructionRequest;
    output [31:0] InstructionAddress;
    input [31:0] InstructionData,InstructionDataSecond;
    input InstructionReady,InstructionError,InstructionErrorSecond;

    output DataRequest,DataWrite;
    output [31:0] DataAddress,DataWriteData;
    output [3:0] DataByteEnable;
    input [31:0] DataReadData;
    input DataReady,DataError;
    input StoreQueueEmpty,EnableSecondIssue;

    output TrapValid;
    output [31:0] TrapCause,TrapPC,TrapValue;

    output CommitValid;
    output [31:0] CommitPC,CommitInstruction;
    output CommitValidSecond;
    output [31:0] CommitPCSecond,CommitInstructionSecond;

    // Internal experimental observer, identical in the four study cells.
    // No event feeds back into issue, retirement or either memory interface.
    output [`ROS_PROFILE_COUNT-1:0] ProfileEvents;
    output [15:0] ProfileRawMask;

    localparam [31:0] InstructionAddressMisalignedCause=32'd0;
    localparam [31:0] InstructionAccessFaultCause=32'd1;
    localparam [31:0] IllegalInstructionCause=32'd2;
    localparam [31:0] BreakpointCause=32'd3;
    localparam [31:0] LoadAddressMisalignedCause=32'd4;
    localparam [31:0] LoadAccessFaultCause=32'd5;
    localparam [31:0] StoreAddressMisalignedCause=32'd6;
    localparam [31:0] StoreAccessFaultCause=32'd7;
    localparam [31:0] EnvironmentCallCause=32'd8;

    // ---------------------------------------------------------------------
    // Pipeline state
    // ---------------------------------------------------------------------

    reg [31:0] FetchPC;

    // Four-entry instruction queue decouples the two-word ROM response from
    // the variable issue width. A rejected second instruction stays queued;
    // it is never re-read and never skipped.
    reg [1:0] FetchHead,FetchTail;
    reg [2:0] FetchQueueCount;
    reg [31:0] FetchQueuePC [0:3];
    reg [31:0] FetchQueueInstruction [0:3];
    reg FetchQueueError [0:3];
    // A small read-only instruction-pair replay cache shortens repeated
    // branch-target refill. Lookup starts from a registered redirected PC,
    // never from the EX target-adder output in the same cycle.
    localparam RedirectCacheEntries=(1<<RedirectReplayIndexBits);
    reg [RedirectCacheEntries-1:0] RedirectCacheValid;
    reg [31:0] RedirectCacheTag [0:RedirectCacheEntries-1];
    reg [31:0] RedirectCacheFirst [0:RedirectCacheEntries-1];
    reg [31:0] RedirectCacheSecond [0:RedirectCacheEntries-1];
    reg RedirectCacheErrorFirst [0:RedirectCacheEntries-1];
    reg RedirectCacheErrorSecond [0:RedirectCacheEntries-1];
    reg RedirectLookupPending;
    wire [RedirectReplayIndexBits-1:0] RedirectCacheIndex=
                                  FetchPC[RedirectReplayIndexBits+1:2];
    wire RedirectCacheHit=EnableRedirectReplay && RedirectLookupPending &&
         RedirectCacheValid[RedirectCacheIndex] &&
         (RedirectCacheTag[RedirectCacheIndex]==FetchPC);
    wire IFIDValid=(FetchQueueCount!=3'd0);
    wire IFIDSecondAvailable=(FetchQueueCount>=3'd2);
    wire [1:0] FetchSecondIndex=FetchHead+2'd1;
    wire [31:0] IFIDPC=FetchQueuePC[FetchHead];
    wire [31:0] IFIDInstruction=FetchQueueInstruction[FetchHead];
    wire IFIDInstructionError=FetchQueueError[FetchHead];
    wire [31:0] IFIDInstructionSecond=
                FetchQueueInstruction[FetchSecondIndex];
    wire IFIDInstructionErrorSecond=FetchQueueError[FetchSecondIndex];

    wire [2:0] DecodeALUMode,DecodeSecondALUMode;
    wire [4:0] DecodeZbbOperation,DecodeSecondZbbOperation;
    wire DecodeZbbUsesSource2,DecodeSecondZbbUsesSource2;
    reg [4:0] IDEXZbbOperation,IDEXSecondZbbOperation;

    reg IDEXValid;
    reg [31:0] IDEXPC,IDEXInstruction;
    reg [31:0] IDEXSourceData1,IDEXSourceData2;
    reg [31:0] IDEXImmediateI,IDEXImmediateS,IDEXImmediateB;
    reg [31:0] IDEXImmediateU,IDEXImmediateJ;
    reg [4:0] IDEXSourceRegister1,IDEXSourceRegister2;
    reg [4:0] IDEXDestinationRegister;
    reg IDEXRegisterWriteEnable,IDEXWriteBackSourceSelect;
    reg IDEXMemoryReadRequest,IDEXMemoryWriteRequest,IDEXLoadUnsigned;
    reg [1:0] IDEXMemoryAccessSize;
    reg [1:0] IDEXALUOperandASelect,IDEXALUOperandBSelect;
    reg [3:0] IDEXALUOperation,IDEXNextPCOperation;
    reg IDEXExceptionValid;
    reg [31:0] IDEXExceptionCause,IDEXExceptionValue;
    reg IDEXEarlyControlTransfer;
    reg IDEXIsMulDiv;
    reg MulDivStarted;

    reg IDEXSecondValid;
    reg [31:0] IDEXSecondPC,IDEXSecondInstruction;
    reg [31:0] IDEXSecondSourceData1,IDEXSecondSourceData2;
    reg [31:0] IDEXSecondImmediateI,IDEXSecondImmediateB;
    reg [31:0] IDEXSecondImmediateU;
    reg [4:0] IDEXSecondSourceRegister1,IDEXSecondSourceRegister2;
    reg [4:0] IDEXSecondDestinationRegister;
    reg [1:0] IDEXSecondALUOperandASelect,IDEXSecondALUOperandBSelect;
    reg [3:0] IDEXSecondALUOperation;
    reg [3:0] IDEXSecondNextPCOperation;
    reg IDEXSecondRegisterWriteEnable,IDEXSecondIsBranch;

    reg EXMEMValid;
    reg [31:0] EXMEMPC,EXMEMInstruction,EXMEMALUResult;
    reg [31:0] EXMEMStoreData;
    reg [4:0] EXMEMDestinationRegister;
    reg EXMEMRegisterWriteEnable,EXMEMWriteBackSourceSelect;
    reg EXMEMMemoryReadRequest,EXMEMMemoryWriteRequest;
    reg EXMEMLoadUnsigned;
    reg [1:0] EXMEMMemoryAccessSize;
    reg EXMEMExceptionValid;
    reg [31:0] EXMEMExceptionCause,EXMEMExceptionValue;

    reg EXMEMSecondValid;
    reg [31:0] EXMEMSecondPC,EXMEMSecondInstruction;
    reg [31:0] EXMEMSecondALUResult;
    reg [4:0] EXMEMSecondDestinationRegister;
    reg EXMEMSecondRegisterWriteEnable;

    // ---------------------------------------------------------------------
    // IF: external instruction interface
    // ---------------------------------------------------------------------

    wire FetchResponseValid=InstructionRequest && InstructionReady;
    wire FetchFillValid=FetchResponseValid || RedirectCacheHit;
    wire [31:0] FetchFillFirst=RedirectCacheHit ?
                RedirectCacheFirst[RedirectCacheIndex] : InstructionData;
    wire [31:0] FetchFillSecond=RedirectCacheHit ?
                RedirectCacheSecond[RedirectCacheIndex] :
                InstructionDataSecond;
    wire FetchFillErrorFirst=RedirectCacheHit ?
                RedirectCacheErrorFirst[RedirectCacheIndex] :
                InstructionError;
    wire FetchFillErrorSecond=RedirectCacheHit ?
                RedirectCacheErrorSecond[RedirectCacheIndex] :
                InstructionErrorSecond;
    wire [31:0] FetchPCPlus8=FetchPC+32'd8;

    assign InstructionAddress=FetchPC;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            RedirectCacheValid<={RedirectCacheEntries{1'b0}};
        else if(FetchResponseValid)
        begin
            RedirectCacheTag[RedirectCacheIndex]<=FetchPC;
            RedirectCacheFirst[RedirectCacheIndex]<=InstructionData;
            RedirectCacheSecond[RedirectCacheIndex]<=InstructionDataSecond;
            RedirectCacheErrorFirst[RedirectCacheIndex]<=InstructionError;
            RedirectCacheErrorSecond[RedirectCacheIndex]<=
                                                  InstructionErrorSecond;
            RedirectCacheValid[RedirectCacheIndex]<=1'b1;
        end
    end

    // ---------------------------------------------------------------------
    // ID: strict instruction decode and register read
    // ---------------------------------------------------------------------

    wire [2:0] DecodeFunct3=IFIDInstruction[14:12];
    wire [6:0] DecodeFunct7=IFIDInstruction[31:25];
    wire [4:0] DecodeSourceRegister1=IFIDInstruction[19:15];
    wire [4:0] DecodeSourceRegister2=(EnableZbb && DecodeALUMode==3'b110 && !DecodeZbbUsesSource2) ?
                5'b0 : IFIDInstruction[24:20];
    wire [4:0] DecodeDestinationRegister=IFIDInstruction[11:7];

    wire [31:0] DecodeImmediateI,DecodeImmediateS,DecodeImmediateB;
    wire [31:0] DecodeImmediateU,DecodeImmediateJ;

    ImmediateGenerator ImmediateGenerator
    (.Instruction(IFIDInstruction[31:7]),.ImmediateI(DecodeImmediateI),
    .ImmediateS(DecodeImmediateS),.ImmediateB(DecodeImmediateB),
    .ImmediateU(DecodeImmediateU),.ImmediateJ(DecodeImmediateJ));

    wire DecodeRegisterWriteEnable,DecodeWriteBackSourceSelect;
    wire DecodeMemoryReadRequest,DecodeMemoryWriteRequest;
    wire DecodeLoadUnsigned,DecodeInstructionValid;
    wire DecodeEnvironmentCall,DecodeBreakpoint;
    wire [1:0] DecodeALUOperandASelect,DecodeALUOperandBSelect;
    wire [1:0] DecodeMemoryAccessSize;
    wire [3:0] DecodeNextPCOperation;

    ControlUnit #(.EnableM(EnableM),.EnableZba(EnableZba),.EnableZbb(EnableZbb)) ControlUnit
    (.Instruction(IFIDInstruction),
    .ZbbOperation(DecodeZbbOperation),.ZbbUsesSource2(DecodeZbbUsesSource2),
    .RegisterWriteEnable(DecodeRegisterWriteEnable),
    .ALUDecodeMode(DecodeALUMode),
    .ALUOperandASelect(DecodeALUOperandASelect),
    .ALUOperandBSelect(DecodeALUOperandBSelect),
    .WriteBackSourceSelect(DecodeWriteBackSourceSelect),
    .MemoryReadRequest(DecodeMemoryReadRequest),
    .MemoryWriteRequest(DecodeMemoryWriteRequest),
    .MemoryAccessSize(DecodeMemoryAccessSize),
    .LoadUnsigned(DecodeLoadUnsigned),
    .NextPCOperation(DecodeNextPCOperation),
    .InstructionValid(DecodeInstructionValid),
    .EnvironmentCall(DecodeEnvironmentCall),
    .Breakpoint(DecodeBreakpoint));

    wire DecodeIsMulDiv=EnableM && DecodeInstructionValid &&
         (IFIDInstruction[6:0]==7'b0110011) &&
         (DecodeFunct7==7'b0000001);

    wire [3:0] DecodeALUOperation;

    ALUDecoder ALUDecoder
    (.DecodeMode(DecodeALUMode),.Funct3(DecodeFunct3),
    .Funct7(DecodeFunct7),.ALUOperation(DecodeALUOperation));

    wire [31:0] DecodeSourceData1,DecodeSourceData2;
    wire [31:0] DecodeControlSourceData1,DecodeControlSourceData2;

    // Resolve independent control transfers one stage earlier. There is no
    // ID forwarding path: a pending source producer forces EX resolution.
    // The independent comparator reads the bank before write-through,
    // removing the ID-side EX/MEM result-to-FetchPC path. EX forwarding
    // remains for dependent transfers and needs separate timing analysis.
    wire DecodeIsBranch=(DecodeNextPCOperation>=4'b0001) &&
                        (DecodeNextPCOperation<=4'b0110);
    wire DecodeIsDirectJump=(DecodeNextPCOperation==4'b0111);
    wire DecodeIsIndirectJump=(DecodeNextPCOperation==4'b1000);
    wire DecodeBranchUsesPendingRegister=
        (IDEXValid && IDEXRegisterWriteEnable &&
         (IDEXDestinationRegister!=5'b0) &&
         ((IDEXDestinationRegister==DecodeSourceRegister1) ||
          (IDEXDestinationRegister==DecodeSourceRegister2))) ||
        (IDEXSecondValid &&
         (IDEXSecondDestinationRegister!=5'b0) &&
         ((IDEXSecondDestinationRegister==DecodeSourceRegister1) ||
          (IDEXSecondDestinationRegister==DecodeSourceRegister2))) ||
        (EXMEMValid && EXMEMRegisterWriteEnable &&
         (EXMEMDestinationRegister!=5'b0) &&
         ((EXMEMDestinationRegister==DecodeSourceRegister1) ||
          (EXMEMDestinationRegister==DecodeSourceRegister2))) ||
        (EXMEMSecondValid &&
         (EXMEMSecondDestinationRegister!=5'b0) &&
         ((EXMEMSecondDestinationRegister==DecodeSourceRegister1) ||
          (EXMEMSecondDestinationRegister==DecodeSourceRegister2)));
    wire DecodeBranchTaken;
    wire [31:0] DecodeBranchTarget=IFIDPC+DecodeImmediateB;
    wire [31:0] DecodeDirectJumpTarget=IFIDPC+DecodeImmediateJ;
    wire [31:0] DecodeIndirectJumpTargetRaw=
                DecodeControlSourceData1+DecodeImmediateI;
    wire [31:0] DecodeIndirectJumpTarget=
                {DecodeIndirectJumpTargetRaw[31:1],1'b0};
    wire [31:0] DecodeEarlyTarget=DecodeIsBranch ? DecodeBranchTarget :
                DecodeIsDirectJump ? DecodeDirectJumpTarget :
                DecodeIndirectJumpTarget;

    NextPCController DecodeBranchComparator
    (.NextPCOperation(DecodeNextPCOperation),
    .SourceData1(DecodeControlSourceData1),
    .SourceData2(DecodeControlSourceData2),
    .TakeControlTransfer(DecodeBranchTaken),
    .TargetBaseIsRegister(),.TargetImmediateSelect());

    wire [2:0] DecodeSecondFunct3=IFIDInstructionSecond[14:12];
    wire [6:0] DecodeSecondFunct7=IFIDInstructionSecond[31:25];
    wire [4:0] DecodeSecondSourceRegister1=IFIDInstructionSecond[19:15];
    wire [4:0] DecodeSecondSourceRegister2=(EnableZbb && ZbbSecondLane && DecodeSecondALUMode==3'b110 && !DecodeSecondZbbUsesSource2) ?
                5'b0 : IFIDInstructionSecond[24:20];
    wire [4:0] DecodeSecondDestinationRegister=IFIDInstructionSecond[11:7];
    wire [31:0] DecodeSecondImmediateI,DecodeSecondImmediateB;
    wire [31:0] DecodeSecondImmediateU;

    generate
        if(PhysicalLanes==2)
        begin: WithSecondImmediate
            ImmediateGenerator ImmediateGeneratorSecond
            (.Instruction(IFIDInstructionSecond[31:7]),.ImmediateI(DecodeSecondImmediateI),
            .ImmediateS(),.ImmediateB(DecodeSecondImmediateB),
            .ImmediateU(DecodeSecondImmediateU),.ImmediateJ());
        end
        else
        begin: WithoutSecondImmediate
            assign DecodeSecondImmediateI=32'b0;
            assign DecodeSecondImmediateB=32'b0;
            assign DecodeSecondImmediateU=32'b0;
        end
    endgenerate

    wire DecodeSecondRegisterWriteEnable;
    wire DecodeSecondMemoryReadRequest,DecodeSecondMemoryWriteRequest;
    wire DecodeSecondInstructionValid;
    wire DecodeSecondEnvironmentCall,DecodeSecondBreakpoint;
    wire [1:0] DecodeSecondALUOperandASelect,DecodeSecondALUOperandBSelect;
    wire [3:0] DecodeSecondNextPCOperation,DecodeSecondALUOperation;

    generate
        if(PhysicalLanes==2)
        begin: WithSecondDecode
            ControlUnit #(.EnableM(EnableM),.EnableZba(EnableZba && ZbaSecondLane),
            .EnableZbb(EnableZbb && ZbbSecondLane)) ControlUnitSecond
            (.Instruction(IFIDInstructionSecond),
            .ZbbOperation(DecodeSecondZbbOperation),.ZbbUsesSource2(DecodeSecondZbbUsesSource2),
            .RegisterWriteEnable(DecodeSecondRegisterWriteEnable),
            .ALUDecodeMode(DecodeSecondALUMode),
            .ALUOperandASelect(DecodeSecondALUOperandASelect),
            .ALUOperandBSelect(DecodeSecondALUOperandBSelect),
            .WriteBackSourceSelect(),
            .MemoryReadRequest(DecodeSecondMemoryReadRequest),
            .MemoryWriteRequest(DecodeSecondMemoryWriteRequest),
            .MemoryAccessSize(),
            .LoadUnsigned(),
            .NextPCOperation(DecodeSecondNextPCOperation),
            .InstructionValid(DecodeSecondInstructionValid),
            .EnvironmentCall(DecodeSecondEnvironmentCall),
            .Breakpoint(DecodeSecondBreakpoint));

            ALUDecoder ALUDecoderSecond
            (.DecodeMode(DecodeSecondALUMode),.Funct3(DecodeSecondFunct3),
            .Funct7(DecodeSecondFunct7),.ALUOperation(DecodeSecondALUOperation));
        end
        else
        begin: WithoutSecondDecode
            assign DecodeSecondZbbOperation=5'b0;
            assign DecodeSecondZbbUsesSource2=1'b0;
            assign DecodeSecondRegisterWriteEnable=1'b0;
            assign DecodeSecondMemoryReadRequest=1'b0;
            assign DecodeSecondMemoryWriteRequest=1'b0;
            assign DecodeSecondInstructionValid=1'b0;
            assign DecodeSecondEnvironmentCall=1'b0;
            assign DecodeSecondBreakpoint=1'b0;
            assign DecodeSecondALUMode=3'b0;
            assign DecodeSecondALUOperandASelect=2'b0;
            assign DecodeSecondALUOperandBSelect=2'b0;
            assign DecodeSecondNextPCOperation=4'b0;
            assign DecodeSecondALUOperation=4'b0;
        end
    endgenerate

    wire DecodeSecondIsMulDiv=EnableM && DecodeSecondInstructionValid &&
         (IFIDInstructionSecond[6:0]==7'b0110011) &&
         (DecodeSecondFunct7==7'b0000001);

    wire [31:0] DecodeSecondSourceData1,DecodeSecondSourceData2;
    wire RegisterFileWriteEnable;
    wire RegisterFileWriteEnableSecond;
    wire [31:0] RegisterWriteData;

    DualIssueRegisterFile #(.Width(32),.NREGS(32),
    .SecondLane(PhysicalLanes==2)) RegisterFile
    (.clk(clk),.WriteEnable(RegisterFileWriteEnable),
    .WriteEnableSecond(RegisterFileWriteEnableSecond),
    .SourceRegister1(DecodeSourceRegister1),
    .SourceRegister2(DecodeSourceRegister2),
    .SourceRegister3(DecodeSecondSourceRegister1),
    .SourceRegister4(DecodeSecondSourceRegister2),
    .DestinationRegister(EXMEMDestinationRegister),
    .DestinationRegisterSecond(EXMEMSecondDestinationRegister),
    .WriteData(RegisterWriteData),.WriteDataSecond(EXMEMSecondALUResult),
    .SourceData1(DecodeSourceData1),.SourceData2(DecodeSourceData2),
    .SourceData3(DecodeSecondSourceData1),
    .SourceData4(DecodeSecondSourceData2),
    .SourceDataRaw1(DecodeControlSourceData1),
    .SourceDataRaw2(DecodeControlSourceData2));

    reg DecodeExceptionValid;
    reg [31:0] DecodeExceptionCause,DecodeExceptionValue;

    always@(*)
    begin
        DecodeExceptionValid=1'b0;
        DecodeExceptionCause=32'b0;
        DecodeExceptionValue=32'b0;
        if(IFIDValid)
        begin
            if(IFIDPC[1:0]!=2'b00)
            begin
                DecodeExceptionValid=1'b1;
                DecodeExceptionCause=InstructionAddressMisalignedCause;
                DecodeExceptionValue=IFIDPC;
            end
            else if(IFIDInstructionError)
            begin
                DecodeExceptionValid=1'b1;
                DecodeExceptionCause=InstructionAccessFaultCause;
                DecodeExceptionValue=IFIDPC;
            end
            else if(!DecodeInstructionValid)
            begin
                DecodeExceptionValid=1'b1;
                DecodeExceptionCause=IllegalInstructionCause;
                DecodeExceptionValue=IFIDInstruction;
            end
            else if(DecodeBreakpoint)
            begin
                DecodeExceptionValid=1'b1;
                DecodeExceptionCause=BreakpointCause;
            end
            else if(DecodeEnvironmentCall)
            begin
                DecodeExceptionValid=1'b1;
                DecodeExceptionCause=EnvironmentCallCause;
            end
        end
    end

    // ---------------------------------------------------------------------
    // EX: forwarding, ALU and dedicated control-transfer comparator
    // ---------------------------------------------------------------------

    wire MemoryForwardDataValid;
    wire ForwardSource1,ForwardSource2,LoadUseHazard;

    PipelineHazardUnit PipelineHazardUnit
    (.DecodeOpCode(IFIDInstruction[6:0]),
    .DecodeSourceRegister1(DecodeSourceRegister1),
    .DecodeSourceRegister2(DecodeSourceRegister2),.DecodeValid(IFIDValid),
    .ExecuteValid(IDEXValid),.ExecuteMemoryRead(IDEXMemoryReadRequest),
    .ExecuteDestinationRegister(IDEXDestinationRegister),
    .MemoryValid(EXMEMValid),
    .MemoryRegisterWriteEnable(EXMEMRegisterWriteEnable),
    .MemoryDestinationRegister(EXMEMDestinationRegister),
    .MemoryForwardDataValid(MemoryForwardDataValid),
    .ExecuteSourceRegister1(IDEXSourceRegister1),
    .ExecuteSourceRegister2(IDEXSourceRegister2),
    .LoadUseHazard(LoadUseHazard),.ForwardSource1(ForwardSource1),
    .ForwardSource2(ForwardSource2));

    // A pair is legal only if slot 1 is a pure integer producer and reads
    // neither a result produced by slot 0 nor a pending load result. A
    // rejected slot 1 is fetched again as slot 0; it is never discarded.
    wire DecodeSecondIsBranch=(DecodeSecondNextPCOperation>=4'b0001) &&
                              (DecodeSecondNextPCOperation<=4'b0110);
    wire DecodeSecondUsesSource1=(IFIDInstructionSecond[6:0]==7'b0110011) ||
          (IFIDInstructionSecond[6:0]==7'b0010011) ||
          DecodeSecondIsBranch;
    wire DecodeSecondUsesSource2=(IFIDInstructionSecond[6:0]==7'b0110011) ||
          DecodeSecondIsBranch;
    wire DecodeSecondALUClass=DecodeSecondUsesSource1 ||
          (IFIDInstructionSecond[6:0]==7'b0110111) ||
          (IFIDInstructionSecond[6:0]==7'b0010111);
    wire PairReadAfterWrite=DecodeRegisterWriteEnable &&
          (DecodeDestinationRegister!=5'b0) &&
          ((DecodeSecondUsesSource1 &&
            DecodeSecondSourceRegister1==DecodeDestinationRegister) ||
           (DecodeSecondUsesSource2 &&
            DecodeSecondSourceRegister2==DecodeDestinationRegister));
    wire PairWriteAfterWrite=DecodeRegisterWriteEnable &&
          DecodeSecondRegisterWriteEnable &&
          (DecodeDestinationRegister!=5'b0) &&
          (DecodeDestinationRegister==DecodeSecondDestinationRegister);
    wire PairSecondLoadUse=IDEXValid && IDEXMemoryReadRequest &&
          (IDEXDestinationRegister!=5'b0) &&
          ((DecodeSecondUsesSource1 &&
            DecodeSecondSourceRegister1==IDEXDestinationRegister) ||
           (DecodeSecondUsesSource2 &&
            DecodeSecondSourceRegister2==IDEXDestinationRegister));
    // A branch in lane 1 that consumes a preceding result is retried
    // in lane 0 after that result reaches the register bank.
    wire PairSecondControlDependency=DecodeSecondIsBranch &&
          ((IDEXValid && IDEXRegisterWriteEnable &&
            (IDEXDestinationRegister!=5'b0) &&
            ((DecodeSecondSourceRegister1==IDEXDestinationRegister) ||
             (DecodeSecondSourceRegister2==IDEXDestinationRegister))) ||
           (IDEXSecondValid && IDEXSecondRegisterWriteEnable &&
            (IDEXSecondDestinationRegister!=5'b0) &&
            ((DecodeSecondSourceRegister1==IDEXSecondDestinationRegister) ||
             (DecodeSecondSourceRegister2==IDEXSecondDestinationRegister))));
    wire PairSecondALU=DecodeSecondALUClass &&
          DecodeSecondRegisterWriteEnable &&
          (DecodeSecondNextPCOperation==4'b0);
    // PC is word-aligned. A B-immediate with bit 1 set would trap in RV32I;
    // keep that branch in lane 0 so its precise exception path is unchanged.
    wire PairSecondBranch=BranchInSecondLane && DecodeSecondIsBranch &&
          !IFIDInstructionSecond[8] && DecodeRegisterWriteEnable &&
          !DecodeMemoryReadRequest && !DecodeMemoryWriteRequest &&
          !PairSecondControlDependency;
    wire PairIssue=(PhysicalLanes==2) && EnableSecondIssue && IFIDSecondAvailable &&
          !DecodeIsMulDiv && !DecodeSecondIsMulDiv &&
          !IFIDInstructionErrorSecond &&
          !DecodeExceptionValid && (DecodeNextPCOperation==4'b0) &&
          DecodeSecondInstructionValid &&
          (PairSecondALU || PairSecondBranch) &&
          !DecodeSecondMemoryReadRequest &&
          !DecodeSecondMemoryWriteRequest &&
          !DecodeSecondEnvironmentCall && !DecodeSecondBreakpoint &&
          !PairReadAfterWrite && !PairWriteAfterWrite &&
          !PairSecondLoadUse;

    // Only a committed lane-1 register producer may source a bypass.
    // A lane-1 branch is valid but its B-immediate overlaps the rd field.
    wire ForwardSecondToFirst=EXMEMSecondValid &&
          EXMEMSecondRegisterWriteEnable &&
          (EXMEMSecondDestinationRegister!=5'b0) &&
          (IDEXSourceRegister1==EXMEMSecondDestinationRegister);
    wire ForwardSecondToSecond=EXMEMSecondValid &&
          EXMEMSecondRegisterWriteEnable &&
          (EXMEMSecondDestinationRegister!=5'b0) &&
          (IDEXSourceRegister2==EXMEMSecondDestinationRegister);
    wire [31:0] ExecuteSourceData1=ForwardSecondToFirst ?
                EXMEMSecondALUResult : ForwardSource1 ?
                RegisterWriteData : IDEXSourceData1;
    wire [31:0] ExecuteSourceData2=ForwardSecondToSecond ?
                EXMEMSecondALUResult : ForwardSource2 ?
                RegisterWriteData : IDEXSourceData2;

    wire ForwardFirstToThird=EXMEMValid &&
          EXMEMRegisterWriteEnable && MemoryForwardDataValid &&
          (EXMEMDestinationRegister!=5'b0) &&
          (IDEXSecondSourceRegister1==EXMEMDestinationRegister);
    wire ForwardFirstToFourth=EXMEMValid &&
          EXMEMRegisterWriteEnable && MemoryForwardDataValid &&
          (EXMEMDestinationRegister!=5'b0) &&
          (IDEXSecondSourceRegister2==EXMEMDestinationRegister);
    wire ForwardSecondToThird=EXMEMSecondValid &&
          EXMEMSecondRegisterWriteEnable &&
          (EXMEMSecondDestinationRegister!=5'b0) &&
          (IDEXSecondSourceRegister1==EXMEMSecondDestinationRegister);
    wire ForwardSecondToFourth=EXMEMSecondValid &&
          EXMEMSecondRegisterWriteEnable &&
          (EXMEMSecondDestinationRegister!=5'b0) &&
          (IDEXSecondSourceRegister2==EXMEMSecondDestinationRegister);
    wire [31:0] ExecuteSecondSourceData1=ForwardSecondToThird ?
          EXMEMSecondALUResult : ForwardFirstToThird ? RegisterWriteData :
          IDEXSecondSourceData1;
    wire [31:0] ExecuteSecondSourceData2=ForwardSecondToFourth ?
          EXMEMSecondALUResult : ForwardFirstToFourth ? RegisterWriteData :
          IDEXSecondSourceData2;
    // Control transfers consume only operands captured in ID/EX. Any
    // immediately preceding producer gets one decode bubble, including
    // a load; this removes the entire MEM-to-PC data bypass.
    wire [31:0] ExecuteSecondControlData1=IDEXSecondSourceData1;
    wire [31:0] ExecuteSecondControlData2=IDEXSecondSourceData2;
    wire [31:0] ExecuteSecondPCPlus4=IDEXSecondPC+32'd4;

    reg [31:0] ExecuteSecondALUOperandA,ExecuteSecondALUOperandB;

    always@(*)
    begin
        case(IDEXSecondALUOperandASelect)
            2'b00: ExecuteSecondALUOperandA=ExecuteSecondSourceData1;
            2'b01: ExecuteSecondALUOperandA=IDEXSecondPC;
            2'b10: ExecuteSecondALUOperandA=ExecuteSecondPCPlus4;
            2'b11: ExecuteSecondALUOperandA=32'b0;
            default: ExecuteSecondALUOperandA=ExecuteSecondSourceData1;
        endcase
    end

    always@(*)
    begin
        case(IDEXSecondALUOperandBSelect)
            2'b00: ExecuteSecondALUOperandB=ExecuteSecondSourceData2;
            2'b01: ExecuteSecondALUOperandB=IDEXSecondImmediateI;
            2'b11: ExecuteSecondALUOperandB=IDEXSecondImmediateU;
            default: ExecuteSecondALUOperandB=32'b0;
        endcase
    end

    wire [31:0] ExecuteSecondALUResult;

    generate
        if(PhysicalLanes==2)
        begin: WithSecondLane
            ALU #(.Width(32),.EnableZba(EnableZba && ZbaSecondLane),
            .EnableZbb(EnableZbb && ZbbSecondLane)) ALUSecond
            (.OperandA(ExecuteSecondALUOperandA),
            .OperandB(ExecuteSecondALUOperandB),
            .Operation(IDEXSecondALUOperation),.ZbbOperation(IDEXSecondZbbOperation),
            .Result(ExecuteSecondALUResult));
        end
        else
        begin: WithoutSecondLane
            assign ExecuteSecondALUResult=32'b0;
        end
    endgenerate
    wire ExecuteSecondBranchTaken;

    generate
        if(PhysicalLanes==2)
        begin: WithSecondBranch
            NextPCController SecondBranchComparator
            (.NextPCOperation(IDEXSecondNextPCOperation),
            .SourceData1(ExecuteSecondControlData1),.SourceData2(ExecuteSecondControlData2),
            .TakeControlTransfer(ExecuteSecondBranchTaken),
            .TargetBaseIsRegister(),.TargetImmediateSelect());
        end
        else
        begin: WithoutSecondBranch
            assign ExecuteSecondBranchTaken=1'b0;
        end
    endgenerate

    wire [31:0] ExecuteSecondBranchTarget=
                IDEXSecondPC+IDEXSecondImmediateB;
    wire [31:0] ExecutePCPlus4=IDEXPC+32'd4;

    reg [31:0] ExecuteALUOperandA,ExecuteALUOperandB;

    always@(*)
    begin
        case(IDEXALUOperandASelect)
            2'b00: ExecuteALUOperandA=ExecuteSourceData1;
            2'b01: ExecuteALUOperandA=IDEXPC;
            2'b10: ExecuteALUOperandA=ExecutePCPlus4;
            2'b11: ExecuteALUOperandA=32'b0;
            default: ExecuteALUOperandA=ExecuteSourceData1;
        endcase
    end

    always@(*)
    begin
        case(IDEXALUOperandBSelect)
            2'b00: ExecuteALUOperandB=ExecuteSourceData2;
            2'b01: ExecuteALUOperandB=IDEXImmediateI;
            2'b10: ExecuteALUOperandB=IDEXImmediateS;
            2'b11: ExecuteALUOperandB=IDEXImmediateU;
            default: ExecuteALUOperandB=ExecuteSourceData2;
        endcase
    end

    wire [31:0] ExecuteALUResult;

    ALU #(.Width(32),.EnableZba(EnableZba),.EnableZbb(EnableZbb)) ALU
    (.OperandA(ExecuteALUOperandA),.OperandB(ExecuteALUOperandB),
    .Operation(IDEXALUOperation),.ZbbOperation(IDEXZbbOperation),.Result(ExecuteALUResult));

    // EX captures qualified older bypass operands exactly once. The MDU
    // registers those operands before multiplication/division; its live
    // arithmetic never feeds a control-transfer comparator or target adder.
    wire MulDivRequest,MulDivBusy,MulDivDone,ExecuteWait;
    wire [31:0] MulDivResult;
    wire [31:0] ExecuteResult=IDEXIsMulDiv ? MulDivResult : ExecuteALUResult;

    generate
        if(EnableM)
        begin: WithM
            MulDivUnit MulDivUnit
            (.clk(clk),.reset(reset),.Request(MulDivRequest),
            .Operation(IDEXInstruction[14:12]),
            .OperandA(ExecuteSourceData1),.OperandB(ExecuteSourceData2),
            .Busy(MulDivBusy),.Done(MulDivDone),.Result(MulDivResult));
        end
        else
        begin: WithoutM
            assign MulDivBusy=1'b0;
            assign MulDivDone=1'b0;
            assign MulDivResult=32'b0;
        end
    endgenerate

    wire ExecuteTakeControlTransfer,ExecuteTargetBaseIsRegister;
    wire [1:0] ExecuteTargetImmediateSelect;
    wire [31:0] ExecuteControlData1=IDEXSourceData1;
    wire [31:0] ExecuteControlData2=IDEXSourceData2;

    NextPCController NextPCController
    (.NextPCOperation(IDEXNextPCOperation),
    .SourceData1(ExecuteControlData1),
    .SourceData2(ExecuteControlData2),
    .TakeControlTransfer(ExecuteTakeControlTransfer),
    .TargetBaseIsRegister(ExecuteTargetBaseIsRegister),
    .TargetImmediateSelect(ExecuteTargetImmediateSelect));

    reg [31:0] ExecuteControlTransferOffset;

    always@(*)
    begin
        case(ExecuteTargetImmediateSelect)
            2'b00: ExecuteControlTransferOffset=IDEXImmediateI;
            2'b01: ExecuteControlTransferOffset=IDEXImmediateB;
            2'b10: ExecuteControlTransferOffset=IDEXImmediateJ;
            default: ExecuteControlTransferOffset=IDEXImmediateB;
        endcase
    end

    wire [31:0] ExecuteControlTransferBase=ExecuteTargetBaseIsRegister ?
                ExecuteControlData1 : IDEXPC;
    wire [31:0] ExecuteControlTransferTargetRaw=
                ExecuteControlTransferBase+ExecuteControlTransferOffset;
    wire [31:0] ExecuteControlTransferTarget=
                (IDEXNextPCOperation==4'b1000) ?
                {ExecuteControlTransferTargetRaw[31:1],1'b0} :
                ExecuteControlTransferTargetRaw;
    wire ExecuteControlTransferMisaligned=ExecuteTakeControlTransfer &&
                (ExecuteControlTransferTarget[1:0]!=2'b00);

    wire ExecuteIsHalfword=(IDEXMemoryAccessSize==2'b01);
    wire ExecuteIsWord=(IDEXMemoryAccessSize==2'b10);
    // En loads/stores la direccion es base + inmediato (operacion ADD).
    // Su alineacion solo depende de los dos bits bajos de esa suma: no
    // debe atravesar los comparadores ni el mux de resultados de toda la ALU.
    // Se conservan el forwarding y las fronteras de pipeline existentes.
    wire [1:0] ExecuteDataAddressLow;
    assign ExecuteDataAddressLow=ExecuteALUOperandA[1:0]+ExecuteALUOperandB[1:0];
    wire ExecuteDataAddressMisaligned=
                (ExecuteIsHalfword && ExecuteDataAddressLow[0]) ||
                (ExecuteIsWord && (ExecuteDataAddressLow!=2'b00));

    reg ExecuteExceptionValid;
    reg [31:0] ExecuteExceptionCause,ExecuteExceptionValue;

    always@(*)
    begin
        ExecuteExceptionValid=IDEXExceptionValid;
        ExecuteExceptionCause=IDEXExceptionCause;
        ExecuteExceptionValue=IDEXExceptionValue;
        if(IDEXValid && !IDEXExceptionValid)
        begin
            if(ExecuteControlTransferMisaligned)
            begin
                ExecuteExceptionValid=1'b1;
                ExecuteExceptionCause=InstructionAddressMisalignedCause;
                ExecuteExceptionValue=ExecuteControlTransferTarget;
            end
            else if(ExecuteDataAddressMisaligned && IDEXMemoryReadRequest)
            begin
                ExecuteExceptionValid=1'b1;
                ExecuteExceptionCause=LoadAddressMisalignedCause;
                ExecuteExceptionValue=ExecuteALUResult;
            end
            else if(ExecuteDataAddressMisaligned && IDEXMemoryWriteRequest)
            begin
                ExecuteExceptionValid=1'b1;
                ExecuteExceptionCause=StoreAddressMisalignedCause;
                ExecuteExceptionValue=ExecuteALUResult;
            end
        end
    end

    // ---------------------------------------------------------------------
    // MEM/WB: held bus request, precise retirement and register writeback
    // ---------------------------------------------------------------------

    wire RawDataRequest,RawDataWrite;
    wire [31:0] RawDataAddress,RawDataWriteData;
    wire [3:0] RawDataByteEnable;
    wire MemoryAddressMisaligned,LoadDataValid,DataAccessFault;
    wire [31:0] LoadData;

    LoadStoreUnit LoadStoreUnit
    (.MemoryReadRequest(EXMEMMemoryReadRequest && EXMEMValid &&
                        !EXMEMExceptionValid),
    .MemoryWriteRequest(EXMEMMemoryWriteRequest && EXMEMValid &&
                         !EXMEMExceptionValid),
    .EffectiveAddress(EXMEMALUResult),.StoreData(EXMEMStoreData),
    .AccessSize(EXMEMMemoryAccessSize),.LoadUnsigned(EXMEMLoadUnsigned),
    .DataReadData(DataReadData),.DataReady(DataReady),.DataError(DataError),
    .BusRequest(RawDataRequest),.BusWrite(RawDataWrite),
    .BusAddress(RawDataAddress),.BusWriteData(RawDataWriteData),
    .BusByteEnable(RawDataByteEnable),
    .AddressMisaligned(MemoryAddressMisaligned),.LoadData(LoadData),
    .LoadDataValid(LoadDataValid),.AccessFault(DataAccessFault));

    assign DataRequest=RawDataRequest && !TrapValid;
    assign DataWrite=RawDataWrite;
    assign DataAddress=RawDataAddress;
    assign DataWriteData=RawDataWriteData;
    assign DataByteEnable=RawDataByteEnable;

    wire EXMEMMemoryOperation=EXMEMValid && !EXMEMExceptionValid &&
         (EXMEMMemoryReadRequest || EXMEMMemoryWriteRequest);
    // FENCE was a no-op only while stores completed before retirement.
    // With the committed-store queue, it must wait for physical completion.
    wire EXMEMFence=EXMEMValid && !EXMEMExceptionValid &&
                    (EXMEMInstruction[6:0]==7'b0001111) &&
                    (EXMEMInstruction[14:12]==3'b000);
    wire FenceWait=EXMEMFence && !StoreQueueEmpty;
    wire MemoryWait=(EXMEMMemoryOperation && !DataReady) || FenceWait;
    wire EXMEMComplete=EXMEMValid &&
         (!EXMEMMemoryOperation || DataReady) && !FenceWait;

    reg MemoryExceptionValid;
    reg [31:0] MemoryExceptionCause,MemoryExceptionValue;

    always@(*)
    begin
        MemoryExceptionValid=EXMEMExceptionValid;
        MemoryExceptionCause=EXMEMExceptionCause;
        MemoryExceptionValue=EXMEMExceptionValue;
        if(EXMEMMemoryOperation && DataReady && DataError)
        begin
            MemoryExceptionValid=1'b1;
            MemoryExceptionCause=EXMEMMemoryReadRequest ?
                                 LoadAccessFaultCause : StoreAccessFaultCause;
            MemoryExceptionValue=EXMEMALUResult;
        end
    end

    assign RegisterWriteData=EXMEMWriteBackSourceSelect ?
                             EXMEMALUResult : LoadData;
    assign MemoryForwardDataValid=!MemoryExceptionValid &&
           (!EXMEMMemoryReadRequest || LoadDataValid);
    assign RegisterFileWriteEnable=EXMEMComplete &&
           EXMEMRegisterWriteEnable && !MemoryExceptionValid && !TrapValid;
    assign RegisterFileWriteEnableSecond=EXMEMComplete &&
           EXMEMSecondValid && EXMEMSecondRegisterWriteEnable &&
           !MemoryExceptionValid && !TrapValid;

    wire RetireTrapRequest=EXMEMComplete && MemoryExceptionValid &&
                           !TrapValid;

    // An M instruction has no EX-generated address/target exception. Use
    // only its captured decode exception here, not the live ALU/PC adders.
    assign MulDivRequest=IDEXValid && IDEXIsMulDiv &&
           !IDEXExceptionValid && !MulDivStarted && !MulDivBusy &&
           !MemoryWait && !RetireTrapRequest && !TrapValid && !reset;
    assign ExecuteWait=IDEXValid && IDEXIsMulDiv &&
           !IDEXExceptionValid && !MulDivDone;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            MulDivStarted<=1'b0;
        else if(RetireTrapRequest || TrapValid || !IDEXValid ||
                !IDEXIsMulDiv || (!MemoryWait && !ExecuteWait))
            MulDivStarted<=1'b0;
        else if(MulDivRequest)
            MulDivStarted<=1'b1;
    end

    PipelineExceptionController ExceptionController
    (.clk(clk),.reset(reset),.Capture(RetireTrapRequest),
    .CaptureCause(MemoryExceptionCause),.CapturePC(EXMEMPC),
    .CaptureValue(MemoryExceptionValue),.TrapValid(TrapValid),
    .TrapCause(TrapCause),.TrapPC(TrapPC),.TrapValue(TrapValue));

    assign CommitValid=EXMEMComplete && !MemoryExceptionValid && !TrapValid;
    assign CommitPC=EXMEMPC;
    assign CommitInstruction=EXMEMInstruction;
    assign CommitValidSecond=EXMEMComplete && EXMEMSecondValid &&
                             !MemoryExceptionValid && !TrapValid;
    assign CommitPCSecond=(PhysicalLanes==2) ? EXMEMSecondPC : 32'b0;
    assign CommitInstructionSecond=(PhysicalLanes==2) ? EXMEMSecondInstruction : 32'b0;

    // A taken transfer or an exception discovered in EX invalidates both
    // younger stages. Control operands from a preceding ALU producer are
    // captured after a decode bubble, not forwarded through the PC path.
    wire SecondControlRedirect=IDEXSecondValid && IDEXSecondIsBranch &&
                               ExecuteSecondBranchTaken;
    wire ControlRedirect=IDEXValid && !ExecuteExceptionValid &&
                         ((ExecuteTakeControlTransfer ^
                           IDEXEarlyControlTransfer) ||
                          SecondControlRedirect) && !MemoryWait && !ExecuteWait &&
                         !RetireTrapRequest && !TrapValid;
    wire [31:0] ExecuteRedirectTarget=SecondControlRedirect ?
                ExecuteSecondBranchTarget :
                ExecuteTakeControlTransfer ?
                ExecuteControlTransferTarget : ExecutePCPlus4;
    wire ExecuteFlush=IDEXValid &&
                      (ControlRedirect || ExecuteExceptionValid);
    // EXMEM keeps a pending load stable until DataReady. Its dependent
    // instruction may occupy ID/EX during that wait: it executes only on
    // the response cycle, when the existing MEM-to-EX bypass is valid.
    // The switch permits a controlled timing comparison with the 00B bubble.
    wire LoadUseBubble=!EarlyLoadForward && LoadUseHazard &&
                       !MemoryWait && !ExecuteWait && !ExecuteFlush &&
                       !RetireTrapRequest && !TrapValid;
    wire DecodeControlUsesSource1=DecodeIsBranch || DecodeIsIndirectJump;
    wire DecodeControlUsesSource2=DecodeIsBranch;
    wire ControlDependencyBubble=IFIDValid && DecodeInstructionValid &&
         !DecodeExceptionValid &&
         ((IDEXValid && IDEXRegisterWriteEnable &&
           (IDEXDestinationRegister!=5'b0) &&
           ((DecodeControlUsesSource1 &&
             (DecodeSourceRegister1==IDEXDestinationRegister)) ||
            (DecodeControlUsesSource2 &&
             (DecodeSourceRegister2==IDEXDestinationRegister)))) ||
          (IDEXSecondValid && IDEXSecondRegisterWriteEnable &&
           (IDEXSecondDestinationRegister!=5'b0) &&
           ((DecodeControlUsesSource1 &&
             (DecodeSourceRegister1==IDEXSecondDestinationRegister)) ||
            (DecodeControlUsesSource2 &&
             (DecodeSourceRegister2==IDEXSecondDestinationRegister))))) &&
         !MemoryWait && !ExecuteWait && !ExecuteFlush &&
         !RetireTrapRequest && !TrapValid;
    wire DecodeIssueBubble=LoadUseBubble || ControlDependencyBubble;
    wire EarlyControlRedirect=EarlyBranchResolution && IFIDValid &&
         (DecodeIsBranch || DecodeIsDirectJump || DecodeIsIndirectJump) &&
         DecodeInstructionValid && !DecodeExceptionValid &&
         (DecodeIsDirectJump || !DecodeBranchUsesPendingRegister) &&
         DecodeBranchTaken && (DecodeEarlyTarget[1:0]==2'b00) &&
         !MemoryWait && !ExecuteWait && !ExecuteFlush && !DecodeIssueBubble &&
         !RetireTrapRequest && !TrapValid;
    /* verilator lint_off UNUSEDSIGNAL */
    wire PairSerialized=IFIDSecondAvailable && !PairIssue &&
                    !DecodeExceptionValid &&
                    !MemoryWait && !ExecuteWait && !DecodeIssueBubble && !ExecuteFlush &&
                    !RetireTrapRequest && !TrapValid;
    /* verilator lint_on UNUSEDSIGNAL */
    wire [1:0] IssueCount=ExecuteWait ? 2'd0 : PairIssue ? 2'd2 :
                          IFIDValid ? 2'd1 : 2'd0;
    wire [2:0] QueueRemaining=FetchQueueCount-{1'b0,IssueCount};

    // Keep this name stable because the demonstration waveform exports it.
    /* verilator lint_off UNUSEDSIGNAL */
    wire ProcessorStall=MemoryWait || ExecuteWait || DecodeIssueBubble || ExecuteFlush ||
                        RetireTrapRequest || TrapValid;
    /* verilator lint_on UNUSEDSIGNAL */

    // A blocked data access freezes issue, not the instruction queue. Only
    // fetch into its two free slots; never overwrite unissued instructions.
    assign InstructionRequest=!reset && !TrapValid &&
                              !DecodeIssueBubble && !ExecuteFlush &&
                              !EarlyControlRedirect &&
                              !RedirectCacheHit &&
                              !RetireTrapRequest &&
                              ((FetchDuringMemoryWait &&
                                (FetchQueueCount<=3'd2)) ||
                               (!MemoryWait && !ExecuteWait &&
                                (QueueRemaining<=3'd2)));

    // ---------------------------------------------------------------------
    // Pipeline register control
    // ---------------------------------------------------------------------

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            FetchPC<=32'b0;
            FetchHead<=2'b0;
            FetchTail<=2'b0;
            FetchQueueCount<=3'b0;
            RedirectLookupPending<=1'b0;

            IDEXZbbOperation<=5'b0;
            IDEXSecondZbbOperation<=5'b0;
            IDEXValid<=1'b0;
            IDEXPC<=32'b0;
            IDEXInstruction<=32'h0000_0013;
            IDEXSourceData1<=32'b0;
            IDEXSourceData2<=32'b0;
            IDEXImmediateI<=32'b0;
            IDEXImmediateS<=32'b0;
            IDEXImmediateB<=32'b0;
            IDEXImmediateU<=32'b0;
            IDEXImmediateJ<=32'b0;
            IDEXSourceRegister1<=5'b0;
            IDEXSourceRegister2<=5'b0;
            IDEXDestinationRegister<=5'b0;
            IDEXRegisterWriteEnable<=1'b0;
            IDEXWriteBackSourceSelect<=1'b1;
            IDEXMemoryReadRequest<=1'b0;
            IDEXMemoryWriteRequest<=1'b0;
            IDEXLoadUnsigned<=1'b0;
            IDEXMemoryAccessSize<=2'b10;
            IDEXALUOperandASelect<=2'b0;
            IDEXALUOperandBSelect<=2'b0;
            IDEXALUOperation<=4'b0;
            IDEXNextPCOperation<=4'b0;
            IDEXExceptionValid<=1'b0;
            IDEXExceptionCause<=32'b0;
            IDEXExceptionValue<=32'b0;
            IDEXEarlyControlTransfer<=1'b0;
            IDEXIsMulDiv<=1'b0;

            IDEXSecondValid<=1'b0;
            IDEXSecondPC<=32'b0;
            IDEXSecondInstruction<=32'h0000_0013;
            IDEXSecondSourceData1<=32'b0;
            IDEXSecondSourceData2<=32'b0;
            IDEXSecondImmediateI<=32'b0;
            IDEXSecondImmediateB<=32'b0;
            IDEXSecondImmediateU<=32'b0;
            IDEXSecondSourceRegister1<=5'b0;
            IDEXSecondSourceRegister2<=5'b0;
            IDEXSecondDestinationRegister<=5'b0;
            IDEXSecondALUOperandASelect<=2'b0;
            IDEXSecondALUOperandBSelect<=2'b0;
            IDEXSecondALUOperation<=4'b0;
            IDEXSecondNextPCOperation<=4'b0;
            IDEXSecondRegisterWriteEnable<=1'b0;
            IDEXSecondIsBranch<=1'b0;

            EXMEMValid<=1'b0;
            EXMEMPC<=32'b0;
            EXMEMInstruction<=32'h0000_0013;
            EXMEMALUResult<=32'b0;
            EXMEMStoreData<=32'b0;
            EXMEMDestinationRegister<=5'b0;
            EXMEMRegisterWriteEnable<=1'b0;
            EXMEMWriteBackSourceSelect<=1'b1;
            EXMEMMemoryReadRequest<=1'b0;
            EXMEMMemoryWriteRequest<=1'b0;
            EXMEMLoadUnsigned<=1'b0;
            EXMEMMemoryAccessSize<=2'b10;
            EXMEMExceptionValid<=1'b0;
            EXMEMExceptionCause<=32'b0;
            EXMEMExceptionValue<=32'b0;

            EXMEMSecondValid<=1'b0;
            EXMEMSecondPC<=32'b0;
            EXMEMSecondInstruction<=32'h0000_0013;
            EXMEMSecondALUResult<=32'b0;
            EXMEMSecondDestinationRegister<=5'b0;
            EXMEMSecondRegisterWriteEnable<=1'b0;
        end
        else if(RetireTrapRequest || TrapValid)
        begin
            FetchHead<=2'b0;
            FetchTail<=2'b0;
            FetchQueueCount<=3'b0;
            RedirectLookupPending<=1'b0;
            IDEXValid<=1'b0;
            IDEXSecondValid<=1'b0;
            EXMEMValid<=1'b0;
            EXMEMSecondValid<=1'b0;
        end
        else if(MemoryWait || ExecuteWait)
        begin
            // A memory wait holds MEM/WB. An execution wait instead lets
            // its older pair retire once, then invalidates that pair so it
            // cannot repeat a commit or a bus request while M stays in EX.
            if(!MemoryWait)
            begin
                EXMEMValid<=1'b0;
                EXMEMSecondValid<=1'b0;
            end
            if(RedirectLookupPending)
                RedirectLookupPending<=1'b0;
            if((FetchDuringMemoryWait && FetchResponseValid) ||
               RedirectCacheHit)
            begin
                FetchQueuePC[FetchTail]<=FetchPC;
                FetchQueuePC[FetchTail+2'd1]<=FetchPC+32'd4;
                FetchQueueInstruction[FetchTail]<=FetchFillFirst;
                FetchQueueInstruction[FetchTail+2'd1]<=
                                        FetchFillSecond;
                FetchQueueError[FetchTail]<=FetchFillErrorFirst;
                FetchQueueError[FetchTail+2'd1]<=FetchFillErrorSecond;
                FetchTail<=FetchTail+2'd2;
                FetchQueueCount<=FetchQueueCount+3'd2;
                FetchPC<=FetchPCPlus8;
            end
        end
        else
        begin
            EXMEMValid<=IDEXValid;
            EXMEMPC<=IDEXPC;
            EXMEMInstruction<=IDEXInstruction;
            EXMEMALUResult<=ExecuteResult;
            EXMEMStoreData<=ExecuteSourceData2;
            EXMEMDestinationRegister<=IDEXDestinationRegister;
            EXMEMRegisterWriteEnable<=IDEXRegisterWriteEnable;
            EXMEMWriteBackSourceSelect<=IDEXWriteBackSourceSelect;
            EXMEMMemoryReadRequest<=IDEXMemoryReadRequest;
            EXMEMMemoryWriteRequest<=IDEXMemoryWriteRequest;
            EXMEMLoadUnsigned<=IDEXLoadUnsigned;
            EXMEMMemoryAccessSize<=IDEXMemoryAccessSize;
            EXMEMExceptionValid<=ExecuteExceptionValid;
            EXMEMExceptionCause<=ExecuteExceptionCause;
            EXMEMExceptionValue<=ExecuteExceptionValue;

            EXMEMSecondValid<=IDEXSecondValid && !ExecuteExceptionValid;
            EXMEMSecondPC<=IDEXSecondPC;
            EXMEMSecondInstruction<=IDEXSecondInstruction;
            EXMEMSecondALUResult<=ExecuteSecondALUResult;
            EXMEMSecondDestinationRegister<=IDEXSecondDestinationRegister;
            EXMEMSecondRegisterWriteEnable<=IDEXSecondRegisterWriteEnable;

            if(ExecuteFlush)
            begin
                FetchHead<=2'b0;
                FetchTail<=2'b0;
                FetchQueueCount<=3'b0;
                RedirectLookupPending<=ControlRedirect;
                IDEXValid<=1'b0;
                IDEXSecondValid<=1'b0;
                if(ControlRedirect)
                    FetchPC<=ExecuteRedirectTarget;
            end
            else if(DecodeIssueBubble)
            begin
                // The producer advances while IF/ID waits; the following
                // cycle captures its write-through result into ID/EX.
                IDEXValid<=1'b0;
                IDEXSecondValid<=1'b0;
            end
            else
            begin
                IDEXValid<=IFIDValid;
                IDEXPC<=IFIDPC;
                IDEXInstruction<=IFIDInstruction;
                IDEXSourceData1<=DecodeSourceData1;
                IDEXSourceData2<=DecodeSourceData2;
                IDEXImmediateI<=DecodeImmediateI;
                IDEXImmediateS<=DecodeImmediateS;
                IDEXImmediateB<=DecodeImmediateB;
                IDEXImmediateU<=DecodeImmediateU;
                IDEXImmediateJ<=DecodeImmediateJ;
                IDEXSourceRegister1<=DecodeSourceRegister1;
                IDEXSourceRegister2<=DecodeSourceRegister2;
                IDEXDestinationRegister<=DecodeDestinationRegister;
                IDEXRegisterWriteEnable<=DecodeRegisterWriteEnable;
                IDEXWriteBackSourceSelect<=DecodeWriteBackSourceSelect;
                IDEXMemoryReadRequest<=DecodeMemoryReadRequest;
                IDEXMemoryWriteRequest<=DecodeMemoryWriteRequest;
                IDEXLoadUnsigned<=DecodeLoadUnsigned;
                IDEXMemoryAccessSize<=DecodeMemoryAccessSize;
                IDEXALUOperandASelect<=DecodeALUOperandASelect;
                IDEXALUOperandBSelect<=DecodeALUOperandBSelect;
                IDEXALUOperation<=DecodeALUOperation;
                IDEXZbbOperation<=DecodeZbbOperation;
                IDEXNextPCOperation<=DecodeNextPCOperation;
                IDEXExceptionValid<=DecodeExceptionValid;
                IDEXExceptionCause<=DecodeExceptionCause;
                IDEXExceptionValue<=DecodeExceptionValue;
                IDEXEarlyControlTransfer<=EarlyControlRedirect;
                IDEXIsMulDiv<=DecodeIsMulDiv;

                IDEXSecondValid<=PairIssue;
                IDEXSecondPC<=IFIDPC+32'd4;
                IDEXSecondInstruction<=IFIDInstructionSecond;
                IDEXSecondSourceData1<=DecodeSecondSourceData1;
                IDEXSecondSourceData2<=DecodeSecondSourceData2;
                IDEXSecondImmediateI<=DecodeSecondImmediateI;
                IDEXSecondImmediateB<=DecodeSecondImmediateB;
                IDEXSecondImmediateU<=DecodeSecondImmediateU;
                IDEXSecondSourceRegister1<=DecodeSecondSourceRegister1;
                IDEXSecondSourceRegister2<=DecodeSecondSourceRegister2;
                IDEXSecondDestinationRegister<=DecodeSecondDestinationRegister;
                IDEXSecondALUOperandASelect<=DecodeSecondALUOperandASelect;
                IDEXSecondALUOperandBSelect<=DecodeSecondALUOperandBSelect;
                IDEXSecondALUOperation<=DecodeSecondALUOperation;
                IDEXSecondZbbOperation<=DecodeSecondZbbOperation;
                IDEXSecondNextPCOperation<=DecodeSecondNextPCOperation;
                IDEXSecondRegisterWriteEnable<=DecodeSecondRegisterWriteEnable;
                IDEXSecondIsBranch<=PairSecondBranch;

                if(EarlyControlRedirect)
                begin
                    FetchHead<=2'b0;
                    FetchTail<=2'b0;
                    FetchQueueCount<=3'b0;
                    RedirectLookupPending<=1'b1;
                    FetchPC<=DecodeEarlyTarget;
                end
                else
                begin
                    if(RedirectLookupPending)
                        RedirectLookupPending<=1'b0;
                    FetchHead<=FetchHead+IssueCount;
                    FetchQueueCount<=QueueRemaining+
                                     (FetchFillValid ? 3'd2 : 3'd0);
                    if(FetchFillValid)
                    begin
                        FetchQueuePC[FetchTail]<=FetchPC;
                        FetchQueuePC[FetchTail+2'd1]<=FetchPC+32'd4;
                        FetchQueueInstruction[FetchTail]<=FetchFillFirst;
                        FetchQueueInstruction[FetchTail+2'd1]<=
                                                FetchFillSecond;
                        FetchQueueError[FetchTail]<=FetchFillErrorFirst;
                        FetchQueueError[FetchTail+2'd1]<=FetchFillErrorSecond;
                        FetchTail<=FetchTail+2'd2;
                        FetchPC<=FetchPCPlus8;
                    end
                end
            end
        end
    end


    // ---------------------------------------------------------------------
    // Experimental event contract v1. Valid entries held by any wait are
    // not issued repeatedly. Retirement is already qualified by exceptions.
    // ---------------------------------------------------------------------
    wire ProfileIssue0=IFIDValid && !reset && !MemoryWait && !ExecuteWait &&
         !DecodeIssueBubble && !ExecuteFlush && !RetireTrapRequest && !TrapValid;
    wire ProfileIssue1=ProfileIssue0 && PairIssue;
    wire ProfileControlPending=IFIDValid && DecodeInstructionValid &&
         !DecodeExceptionValid &&
         ((IDEXValid && IDEXRegisterWriteEnable && IDEXDestinationRegister!=0 &&
           ((DecodeControlUsesSource1 && DecodeSourceRegister1==IDEXDestinationRegister) ||
            (DecodeControlUsesSource2 && DecodeSourceRegister2==IDEXDestinationRegister))) ||
          (IDEXSecondValid && IDEXSecondRegisterWriteEnable && IDEXSecondDestinationRegister!=0 &&
           ((DecodeControlUsesSource1 && DecodeSourceRegister1==IDEXSecondDestinationRegister) ||
            (DecodeControlUsesSource2 && DecodeSourceRegister2==IDEXSecondDestinationRegister))));
    wire ProfileDependency=ProfileControlPending || (!EarlyLoadForward && LoadUseHazard);
    wire ProfileFrontend=!IFIDValid || ControlRedirect || RedirectLookupPending;
    wire ProfilePairOpportunity=(PhysicalLanes==2) && ProfileIssue0 && EnableSecondIssue &&
         IFIDSecondAvailable && !DecodeExceptionValid && !PairIssue;
    wire ProfileSecondClass=PairSecondALU ||
         (BranchInSecondLane && DecodeSecondIsBranch && !IFIDInstructionSecond[8] &&
          DecodeRegisterWriteEnable && !DecodeMemoryReadRequest && !DecodeMemoryWriteRequest);
    wire ProfilePairClass=!DecodeSecondInstructionValid || IFIDInstructionErrorSecond ||
         DecodeNextPCOperation!=0 || !ProfileSecondClass ||
         DecodeSecondMemoryReadRequest || DecodeSecondMemoryWriteRequest ||
         DecodeSecondEnvironmentCall || DecodeSecondBreakpoint;
    wire ProfilePairM=DecodeIsMulDiv || DecodeSecondIsMulDiv;
    wire ProfilePairOperand=PairSecondLoadUse || PairSecondControlDependency;
    wire ProfileRetiredM=EnableM && CommitValid &&
         EXMEMInstruction[6:0]==7'b0110011 && EXMEMInstruction[31:25]==7'b0000001;

    assign ProfileEvents[`ROS_PROFILE_CYCLES]=1'b1;
    assign ProfileEvents[`ROS_PROFILE_RETIRED0]=CommitValid;
    assign ProfileEvents[`ROS_PROFILE_RETIRED1]=CommitValidSecond;
    assign ProfileEvents[`ROS_PROFILE_DUAL_RETIRE]=CommitValid && CommitValidSecond;
    assign ProfileEvents[`ROS_PROFILE_SINGLE_RETIRE]=CommitValid^CommitValidSecond;
    assign ProfileEvents[`ROS_PROFILE_ZERO_RETIRE]=!CommitValid && !CommitValidSecond;
    assign ProfileEvents[`ROS_PROFILE_ISSUED0]=ProfileIssue0;
    assign ProfileEvents[`ROS_PROFILE_ISSUED1]=ProfileIssue1;
    assign ProfileEvents[`ROS_PROFILE_DUAL_ISSUE]=ProfileIssue1;
    assign ProfileEvents[`ROS_PROFILE_RETIRED_MUL]=ProfileRetiredM && !EXMEMInstruction[14];
    assign ProfileEvents[`ROS_PROFILE_RETIRED_DIV]=ProfileRetiredM && EXMEMInstruction[14];
    assign ProfileEvents[`ROS_PROFILE_M_BUSY]=MulDivBusy;
    assign ProfileEvents[`ROS_PROFILE_BLOCK_MEMORY]=!ProfileIssue0 && MemoryWait;
    assign ProfileEvents[`ROS_PROFILE_BLOCK_M]=!ProfileIssue0 && !MemoryWait && ExecuteWait;
    assign ProfileEvents[`ROS_PROFILE_BLOCK_DEP]=!ProfileIssue0 && !MemoryWait &&
         !ExecuteWait && ProfileDependency;
    assign ProfileEvents[`ROS_PROFILE_BLOCK_FETCH]=!ProfileIssue0 && !MemoryWait &&
         !ExecuteWait && !ProfileDependency && ProfileFrontend;
    assign ProfileEvents[`ROS_PROFILE_BLOCK_OTHER]=!ProfileIssue0 && !MemoryWait &&
         !ExecuteWait && !ProfileDependency && !ProfileFrontend;

    // Pair priority is M -> class -> RAW -> WAW -> operand -> other.
    // Raw masks retain coincidences that this exclusive summary suppresses.
    assign ProfileEvents[`ROS_PROFILE_PAIR_M]=ProfilePairOpportunity && ProfilePairM;
    assign ProfileEvents[`ROS_PROFILE_PAIR_CLASS]=ProfilePairOpportunity &&
         !ProfilePairM && ProfilePairClass;
    assign ProfileEvents[`ROS_PROFILE_PAIR_RAW]=ProfilePairOpportunity &&
         !ProfilePairM && !ProfilePairClass && PairReadAfterWrite;
    assign ProfileEvents[`ROS_PROFILE_PAIR_WAW]=ProfilePairOpportunity &&
         !ProfilePairM && !ProfilePairClass && !PairReadAfterWrite && PairWriteAfterWrite;
    assign ProfileEvents[`ROS_PROFILE_PAIR_OPERAND]=ProfilePairOpportunity &&
         !ProfilePairM && !ProfilePairClass && !PairReadAfterWrite &&
         !PairWriteAfterWrite && ProfilePairOperand;
    assign ProfileEvents[`ROS_PROFILE_PAIR_OTHER]=ProfilePairOpportunity &&
         !ProfilePairM && !ProfilePairClass && !PairReadAfterWrite &&
         !PairWriteAfterWrite && !ProfilePairOperand;
    assign ProfileEvents[`ROS_PROFILE_RAW_MEMORY]=MemoryWait;
    assign ProfileEvents[`ROS_PROFILE_RAW_M]=ExecuteWait;
    assign ProfileEvents[`ROS_PROFILE_RAW_DEP]=ProfileDependency;
    assign ProfileEvents[`ROS_PROFILE_RAW_FETCH]=ProfileFrontend;

    assign ProfileRawMask[3:0]={ProfileFrontend,ProfileDependency,ExecuteWait,MemoryWait};
    assign ProfileRawMask[4]=RetireTrapRequest || TrapValid || (ExecuteFlush && !ControlRedirect);
    assign ProfileRawMask[7:5]=3'b0;
    assign ProfileRawMask[8]=ProfilePairOpportunity && ProfilePairClass;
    assign ProfileRawMask[9]=ProfilePairOpportunity && PairReadAfterWrite;
    assign ProfileRawMask[10]=ProfilePairOpportunity && PairWriteAfterWrite;
    assign ProfileRawMask[11]=ProfilePairOpportunity && ProfilePairOperand;
    assign ProfileRawMask[12]=ProfilePairOpportunity && ProfilePairM;
    assign ProfileRawMask[15:13]=3'b0;
    wire [15:0] ProfileMaskLessOne=ProfileRawMask-16'd1;
    assign ProfileEvents[`ROS_PROFILE_RAW_OVERLAP]=(|ProfileRawMask) &&
         (|(ProfileRawMask&ProfileMaskLessOne));

    wire _unusedLSUStatus=&{1'b0,MemoryAddressMisaligned,DataAccessFault};

endmodule
