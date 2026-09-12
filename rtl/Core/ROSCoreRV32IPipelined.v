`timescale 1ns / 1ps
`default_nettype none

// Four-stage, in-order RV32I core:
//   IF -> ID -> EX -> MEM/WB
// Conditional branches use a dedicated comparator in NextPCController. The
// comparator is placed in EX so that branches share the normal forwarding
// network and do not extend the decode critical path.
module ROSCoreRV32IPipelined(
    clk,
    reset,
    InstructionRequest,
    InstructionAddress,
    InstructionData,
    InstructionReady,
    InstructionError,
    DataRequest,
    DataWrite,
    DataAddress,
    DataWriteData,
    DataByteEnable,
    DataReadData,
    DataReady,
    DataError,
    TrapValid,
    TrapCause,
    TrapPC,
    TrapValue,
    CommitValid,
    CommitPC,
    CommitInstruction
);

    input clk,reset;

    output InstructionRequest;
    output [31:0] InstructionAddress;
    input [31:0] InstructionData;
    input InstructionReady,InstructionError;

    output DataRequest,DataWrite;
    output [31:0] DataAddress,DataWriteData;
    output [3:0] DataByteEnable;
    input [31:0] DataReadData;
    input DataReady,DataError;

    output TrapValid;
    output [31:0] TrapCause,TrapPC,TrapValue;

    output CommitValid;
    output [31:0] CommitPC,CommitInstruction;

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

    reg IFIDValid,IFIDInstructionError;
    reg [31:0] IFIDPC,IFIDInstruction;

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

    // ---------------------------------------------------------------------
    // IF: external instruction interface
    // ---------------------------------------------------------------------

    wire FetchResponseValid=InstructionRequest && InstructionReady;
    wire [31:0] FetchPCPlus4=FetchPC+32'd4;

    assign InstructionAddress=FetchPC;

    // ---------------------------------------------------------------------
    // ID: strict instruction decode and register read
    // ---------------------------------------------------------------------

    wire [2:0] DecodeFunct3=IFIDInstruction[14:12];
    wire [6:0] DecodeFunct7=IFIDInstruction[31:25];
    wire [4:0] DecodeSourceRegister1=IFIDInstruction[19:15];
    wire [4:0] DecodeSourceRegister2=IFIDInstruction[24:20];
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
    wire [2:0] DecodeALUMode;
    wire [1:0] DecodeALUOperandASelect,DecodeALUOperandBSelect;
    wire [1:0] DecodeMemoryAccessSize;
    wire [3:0] DecodeNextPCOperation;

    ControlUnit ControlUnit
    (.Instruction(IFIDInstruction),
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

    wire [3:0] DecodeALUOperation;

    ALUDecoder ALUDecoder
    (.DecodeMode(DecodeALUMode),.Funct3(DecodeFunct3),
    .Funct7(DecodeFunct7),.ALUOperation(DecodeALUOperation));

    wire [31:0] DecodeSourceData1,DecodeSourceData2;
    wire RegisterFileWriteEnable;
    wire [31:0] RegisterWriteData;

    RegisterFile #(.Width(32),.NREGS(32)) RegisterFile
    (.clk(clk),.WriteEnable(RegisterFileWriteEnable),
    .SourceRegister1(DecodeSourceRegister1),
    .SourceRegister2(DecodeSourceRegister2),
    .DestinationRegister(EXMEMDestinationRegister),
    .WriteData(RegisterWriteData),.SourceData1(DecodeSourceData1),
    .SourceData2(DecodeSourceData2));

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

    wire [31:0] ExecuteSourceData1=ForwardSource1 ?
                RegisterWriteData : IDEXSourceData1;
    wire [31:0] ExecuteSourceData2=ForwardSource2 ?
                RegisterWriteData : IDEXSourceData2;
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

    ALU #(.Width(32)) ALU
    (.OperandA(ExecuteALUOperandA),.OperandB(ExecuteALUOperandB),
    .Operation(IDEXALUOperation),.Result(ExecuteALUResult));

    wire ExecuteTakeControlTransfer,ExecuteTargetBaseIsRegister;
    wire [1:0] ExecuteTargetImmediateSelect;

    NextPCController NextPCController
    (.NextPCOperation(IDEXNextPCOperation),
    .SourceData1(ExecuteSourceData1),.SourceData2(ExecuteSourceData2),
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
                ExecuteSourceData1 : IDEXPC;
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
    wire ExecuteDataAddressMisaligned=
                (ExecuteIsHalfword && ExecuteALUResult[0]) ||
                (ExecuteIsWord && (ExecuteALUResult[1:0]!=2'b00));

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
    wire MemoryWait=EXMEMMemoryOperation && !DataReady;
    wire EXMEMComplete=EXMEMValid &&
         (!EXMEMMemoryOperation || DataReady);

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

    wire RetireTrapRequest=EXMEMComplete && MemoryExceptionValid &&
                           !TrapValid;

    PipelineExceptionController ExceptionController
    (.clk(clk),.reset(reset),.Capture(RetireTrapRequest),
    .CaptureCause(MemoryExceptionCause),.CapturePC(EXMEMPC),
    .CaptureValue(MemoryExceptionValue),.TrapValid(TrapValid),
    .TrapCause(TrapCause),.TrapPC(TrapPC),.TrapValue(TrapValue));

    assign CommitValid=EXMEMComplete && !MemoryExceptionValid && !TrapValid;
    assign CommitPC=EXMEMPC;
    assign CommitInstruction=EXMEMInstruction;

    // A taken transfer or an exception discovered in EX invalidates both
    // younger stages. The dedicated branch comparator is therefore outside
    // the ALU while still consuming forwarded EX operands.
    wire ControlRedirect=IDEXValid && !ExecuteExceptionValid &&
                         ExecuteTakeControlTransfer && !MemoryWait &&
                         !RetireTrapRequest && !TrapValid;
    wire ExecuteFlush=IDEXValid &&
                      (ControlRedirect || ExecuteExceptionValid);
    wire LoadUseBubble=LoadUseHazard && !MemoryWait && !ExecuteFlush &&
                       !RetireTrapRequest && !TrapValid;

    // Keep this name stable because the demonstration waveform exports it.
    /* verilator lint_off UNUSEDSIGNAL */
    wire ProcessorStall=MemoryWait || LoadUseBubble || ExecuteFlush ||
                        RetireTrapRequest || TrapValid;
    /* verilator lint_on UNUSEDSIGNAL */

    assign InstructionRequest=!reset && !TrapValid && !MemoryWait &&
                              !LoadUseBubble && !ExecuteFlush &&
                              !RetireTrapRequest;

    // ---------------------------------------------------------------------
    // Pipeline register control
    // ---------------------------------------------------------------------

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            FetchPC<=32'b0;

            IFIDValid<=1'b0;
            IFIDInstructionError<=1'b0;
            IFIDPC<=32'b0;
            IFIDInstruction<=32'h0000_0013;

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
        end
        else if(RetireTrapRequest || TrapValid)
        begin
            IFIDValid<=1'b0;
            IDEXValid<=1'b0;
            EXMEMValid<=1'b0;
        end
        else if(MemoryWait)
        begin
            // The bus owns MEM/WB until it asserts DataReady. Every younger
            // instruction remains stable, including a forwarded store value.
        end
        else
        begin
            EXMEMValid<=IDEXValid;
            EXMEMPC<=IDEXPC;
            EXMEMInstruction<=IDEXInstruction;
            EXMEMALUResult<=ExecuteALUResult;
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

            if(ExecuteFlush)
            begin
                IFIDValid<=1'b0;
                IDEXValid<=1'b0;
                if(ControlRedirect)
                    FetchPC<=ExecuteControlTransferTarget;
            end
            else if(LoadUseBubble)
            begin
                // Advance the load, hold IF/ID and inject one bubble into EX.
                IDEXValid<=1'b0;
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
                IDEXNextPCOperation<=DecodeNextPCOperation;
                IDEXExceptionValid<=DecodeExceptionValid;
                IDEXExceptionCause<=DecodeExceptionCause;
                IDEXExceptionValue<=DecodeExceptionValue;

                IFIDValid<=FetchResponseValid;
                if(FetchResponseValid)
                begin
                    IFIDPC<=FetchPC;
                    IFIDInstruction<=InstructionData;
                    IFIDInstructionError<=InstructionError;
                    FetchPC<=FetchPCPlus4;
                end
            end
        end
    end

    wire _unusedLSUStatus=&{1'b0,MemoryAddressMisaligned,DataAccessFault};

endmodule

`default_nettype wire
