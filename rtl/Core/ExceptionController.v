`timescale 1ns / 1ps
`default_nettype none

// Precise synchronous exception capture. Traps are fatal in the first SoC
// milestone and remain asserted until reset. The interface is intentionally
// compatible with future mcause/mepc/mtval registers.
module ExceptionController(
    clk,
    reset,
    InstructionReady,
    CurrentPC,
    Instruction,
    InstructionValid,
    EnvironmentCall,
    Breakpoint,
    TakeControlTransfer,
    ControlTransferTarget,
    MemoryReadRequest,
    MemoryWriteRequest,
    EffectiveAddress,
    DataAddressMisaligned,
    InstructionAccessFault,
    DataAccessFault,
    TrapRequest,
    TrapValid,
    TrapCause,
    TrapPC,
    TrapValue
);

    input clk, reset, InstructionReady;
    input InstructionValid, EnvironmentCall, Breakpoint, TakeControlTransfer;
    input MemoryReadRequest, MemoryWriteRequest;
    input DataAddressMisaligned, InstructionAccessFault, DataAccessFault;
    input [31:0] CurrentPC, Instruction, ControlTransferTarget, EffectiveAddress;
    output reg TrapRequest, TrapValid;
    output reg [31:0] TrapCause, TrapPC, TrapValue;

    localparam [31:0] InstructionAddressMisalignedCause = 32'd0;
    localparam [31:0] InstructionAccessFaultCause = 32'd1;
    localparam [31:0] IllegalInstructionCause = 32'd2;
    localparam [31:0] BreakpointCause = 32'd3;
    localparam [31:0] LoadAddressMisalignedCause = 32'd4;
    localparam [31:0] LoadAccessFaultCause = 32'd5;
    localparam [31:0] StoreAddressMisalignedCause = 32'd6;
    localparam [31:0] StoreAccessFaultCause = 32'd7;
    // Preserve the course core's cause-8 ECALL convention. A future
    // privileged machine-mode implementation will select cause 8 or 11 from
    // the active privilege level.
    localparam [31:0] EnvironmentCallCause = 32'd8;

    wire CurrentPCMisaligned = (CurrentPC[1:0] != 2'b00);
    wire ControlTransferMisaligned = TakeControlTransfer &&
                                     (ControlTransferTarget[1:0] != 2'b00);

    reg [31:0] PendingTrapCause, PendingTrapValue;

    always@(*)
    begin
        TrapRequest = 1'b0;
        PendingTrapCause = 32'b0;
        PendingTrapValue = 32'b0;

        if(!reset && !TrapValid && InstructionReady)
        begin
            if(CurrentPCMisaligned)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = InstructionAddressMisalignedCause;
                PendingTrapValue = CurrentPC;
            end
            else if(InstructionAccessFault)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = InstructionAccessFaultCause;
                PendingTrapValue = CurrentPC;
            end
            else if(!InstructionValid)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = IllegalInstructionCause;
                PendingTrapValue = Instruction;
            end
            else if(Breakpoint)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = BreakpointCause;
            end
            else if(ControlTransferMisaligned)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = InstructionAddressMisalignedCause;
                PendingTrapValue = ControlTransferTarget;
            end
            else if(DataAddressMisaligned && MemoryReadRequest)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = LoadAddressMisalignedCause;
                PendingTrapValue = EffectiveAddress;
            end
            else if(DataAddressMisaligned && MemoryWriteRequest)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = StoreAddressMisalignedCause;
                PendingTrapValue = EffectiveAddress;
            end
            else if(DataAccessFault && MemoryReadRequest)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = LoadAccessFaultCause;
                PendingTrapValue = EffectiveAddress;
            end
            else if(DataAccessFault && MemoryWriteRequest)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = StoreAccessFaultCause;
                PendingTrapValue = EffectiveAddress;
            end
            else if(EnvironmentCall)
            begin
                TrapRequest = 1'b1;
                PendingTrapCause = EnvironmentCallCause;
            end
        end
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            TrapValid <= 1'b0;
            TrapCause <= 32'b0;
            TrapPC <= 32'b0;
            TrapValue <= 32'b0;
        end
        else if(!TrapValid && TrapRequest)
        begin
            TrapValid <= 1'b1;
            TrapCause <= PendingTrapCause;
            TrapPC <= CurrentPC;
            TrapValue <= PendingTrapValue;
        end
    end

endmodule

`default_nettype wire
