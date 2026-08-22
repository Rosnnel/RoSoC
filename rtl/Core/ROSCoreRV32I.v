`timescale 1ns / 1ps
`default_nettype none

// Bus-facing RV32I core used by ROSSoC. Instruction and data memories are
// external so that the SoC can route data accesses to SRAM or MMIO.
module ROSCoreRV32I(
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

    input clk, reset;
    output InstructionRequest;
    output [31:0] InstructionAddress;
    input [31:0] InstructionData;
    input InstructionReady, InstructionError;

    output DataRequest, DataWrite;
    output [31:0] DataAddress, DataWriteData;
    output [3:0] DataByteEnable;
    input [31:0] DataReadData;
    input DataReady, DataError;

    output TrapValid;
    output [31:0] TrapCause, TrapPC, TrapValue;
    output CommitValid;
    output [31:0] CommitPC, CommitInstruction;

    wire [31:0] CurrentPC, NextPC, PCPlus4;
    wire ProcessorStall;
    wire [31:0] Instruction = InstructionData;

    assign InstructionRequest = !TrapValid;
    assign InstructionAddress = CurrentPC;

    ProgramCounter #(.Width(32)) ProgramCounter
    (.clk(clk), .reset(reset), .Stall(ProcessorStall), .NextPC(NextPC),
    .CurrentPC(CurrentPC));

    wire [2:0] Funct3 = Instruction[14:12];
    wire [6:0] Funct7 = Instruction[31:25];
    wire [4:0] SourceRegister1 = Instruction[19:15];
    wire [4:0] SourceRegister2 = Instruction[24:20];
    wire [4:0] DestinationRegister = Instruction[11:7];
    wire [31:0] ImmediateI, ImmediateS, ImmediateB, ImmediateU, ImmediateJ;

    ImmediateGenerator ImmediateGenerator
    (.Instruction(Instruction[31:7]), .ImmediateI(ImmediateI),
    .ImmediateS(ImmediateS), .ImmediateB(ImmediateB),
    .ImmediateU(ImmediateU), .ImmediateJ(ImmediateJ));

    wire RegisterWriteEnable, WriteBackSourceSelect;
    wire MemoryReadRequest, MemoryWriteRequest, LoadUnsigned;
    wire InstructionValid, EnvironmentCall, Breakpoint;
    wire [2:0] ALUDecodeMode;
    wire [1:0] ALUOperandASelect, ALUOperandBSelect, MemoryAccessSize;
    wire [3:0] NextPCOperation;

    ControlUnit ControlUnit
    (.Instruction(Instruction), .RegisterWriteEnable(RegisterWriteEnable),
    .ALUDecodeMode(ALUDecodeMode), .ALUOperandASelect(ALUOperandASelect),
    .ALUOperandBSelect(ALUOperandBSelect),
    .WriteBackSourceSelect(WriteBackSourceSelect),
    .MemoryReadRequest(MemoryReadRequest),
    .MemoryWriteRequest(MemoryWriteRequest),
    .MemoryAccessSize(MemoryAccessSize), .LoadUnsigned(LoadUnsigned),
    .NextPCOperation(NextPCOperation), .InstructionValid(InstructionValid),
    .EnvironmentCall(EnvironmentCall), .Breakpoint(Breakpoint));

    wire [31:0] SourceData1, SourceData2, RegisterWriteData;
    wire RegisterFileWriteEnable;

    RegisterFile #(.Width(32), .NREGS(32)) RegisterFile
    (.clk(clk), .WriteEnable(RegisterFileWriteEnable),
    .SourceRegister1(SourceRegister1), .SourceRegister2(SourceRegister2),
    .DestinationRegister(DestinationRegister), .WriteData(RegisterWriteData),
    .SourceData1(SourceData1), .SourceData2(SourceData2));

    wire TakeControlTransfer, TargetBaseIsRegister;
    wire [1:0] TargetImmediateSelect;
    wire [31:0] ControlTransferBase, ControlTransferTargetRaw;
    wire [31:0] ControlTransferTarget;
    reg [31:0] ControlTransferOffset;

    NextPCController NextPCController
    (.NextPCOperation(NextPCOperation), .SourceData1(SourceData1),
    .SourceData2(SourceData2), .TakeControlTransfer(TakeControlTransfer),
    .TargetBaseIsRegister(TargetBaseIsRegister),
    .TargetImmediateSelect(TargetImmediateSelect));

    assign ControlTransferBase = TargetBaseIsRegister ? SourceData1 : CurrentPC;

    always@(*)
    begin
        case(TargetImmediateSelect)
            2'b00: ControlTransferOffset = ImmediateI;
            2'b01: ControlTransferOffset = ImmediateB;
            2'b10: ControlTransferOffset = ImmediateJ;
            default: ControlTransferOffset = ImmediateB;
        endcase
    end

    Adder #(.Width(32)) ControlTransferTargetAdder
    (.OperandA(ControlTransferBase), .OperandB(ControlTransferOffset),
    .Result(ControlTransferTargetRaw));

    Adder #(.Width(32)) SequentialPCAdder
    (.OperandA(CurrentPC), .OperandB(32'd4), .Result(PCPlus4));

    assign ControlTransferTarget = (NextPCOperation == 4'b1000) ?
                                   {ControlTransferTargetRaw[31:1], 1'b0} :
                                   ControlTransferTargetRaw;
    assign NextPC = TakeControlTransfer ? ControlTransferTarget : PCPlus4;

    reg [31:0] ALUOperandA, ALUOperandB;

    always@(*)
    begin
        case(ALUOperandASelect)
            2'b00: ALUOperandA = SourceData1;
            2'b01: ALUOperandA = CurrentPC;
            2'b10: ALUOperandA = PCPlus4;
            2'b11: ALUOperandA = 32'b0;
            default: ALUOperandA = SourceData1;
        endcase
    end

    always@(*)
    begin
        case(ALUOperandBSelect)
            2'b00: ALUOperandB = SourceData2;
            2'b01: ALUOperandB = ImmediateI;
            2'b10: ALUOperandB = ImmediateS;
            2'b11: ALUOperandB = ImmediateU;
            default: ALUOperandB = SourceData2;
        endcase
    end

    wire [3:0] ALUOperation;
    wire [31:0] ALUResult;

    ALUDecoder ALUDecoder
    (.DecodeMode(ALUDecodeMode), .Funct3(Funct3), .Funct7(Funct7),
    .ALUOperation(ALUOperation));

    ALU #(.Width(32)) ALU
    (.OperandA(ALUOperandA), .OperandB(ALUOperandB),
    .Operation(ALUOperation), .Result(ALUResult));

    wire RawDataRequest, RawDataWrite;
    wire [31:0] RawDataAddress, RawDataWriteData;
    wire [3:0] RawDataByteEnable;
    wire DataAddressMisaligned, LoadDataValid, DataAccessFault;
    wire [31:0] LoadData;

    LoadStoreUnit LoadStoreUnit
    (.MemoryReadRequest(MemoryReadRequest),
    .MemoryWriteRequest(MemoryWriteRequest), .EffectiveAddress(ALUResult),
    .StoreData(SourceData2), .AccessSize(MemoryAccessSize),
    .LoadUnsigned(LoadUnsigned), .DataReadData(DataReadData),
    .DataReady(DataReady), .DataError(DataError),
    .BusRequest(RawDataRequest), .BusWrite(RawDataWrite),
    .BusAddress(RawDataAddress), .BusWriteData(RawDataWriteData),
    .BusByteEnable(RawDataByteEnable),
    .AddressMisaligned(DataAddressMisaligned), .LoadData(LoadData),
    .LoadDataValid(LoadDataValid), .AccessFault(DataAccessFault));

    wire TrapRequest;

    ExceptionController ExceptionController
    (.clk(clk), .reset(reset), .InstructionReady(InstructionReady),
    .CurrentPC(CurrentPC), .Instruction(Instruction),
    .InstructionValid(InstructionValid), .EnvironmentCall(EnvironmentCall),
    .Breakpoint(Breakpoint), .TakeControlTransfer(TakeControlTransfer),
    .ControlTransferTarget(ControlTransferTarget),
    .MemoryReadRequest(MemoryReadRequest),
    .MemoryWriteRequest(MemoryWriteRequest), .EffectiveAddress(ALUResult),
    .DataAddressMisaligned(DataAddressMisaligned),
    .InstructionAccessFault(InstructionError),
    .DataAccessFault(DataAccessFault), .TrapRequest(TrapRequest),
    .TrapValid(TrapValid), .TrapCause(TrapCause), .TrapPC(TrapPC),
    .TrapValue(TrapValue));

    // A response error may assert TrapRequest while the bus request is still
    // active. DataRequest therefore remains independent of TrapRequest and is
    // removed on the following cycle when TrapValid is captured.
    assign DataRequest = RawDataRequest && !TrapValid && InstructionReady;
    assign DataWrite = RawDataWrite;
    assign DataAddress = RawDataAddress;
    assign DataWriteData = RawDataWriteData;
    assign DataByteEnable = RawDataByteEnable;

    assign RegisterWriteData = WriteBackSourceSelect ? ALUResult : LoadData;
    assign RegisterFileWriteEnable = RegisterWriteEnable && InstructionReady &&
                                     !TrapRequest && !TrapValid &&
                                     (!MemoryReadRequest || LoadDataValid);

    wire DataOperation = MemoryReadRequest || MemoryWriteRequest;
    wire DataWait = DataRequest && !DataReady;
    assign ProcessorStall = !InstructionReady || DataWait || TrapRequest || TrapValid;

    assign CommitValid = InstructionReady && !TrapRequest && !TrapValid &&
                         (!DataOperation || DataReady);
    assign CommitPC = CurrentPC;
    assign CommitInstruction = Instruction;

endmodule

`default_nettype wire
