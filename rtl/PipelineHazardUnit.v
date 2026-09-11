`timescale 1ns / 1ps
`default_nettype none

// Hazard handling for the in-order IF/ID/EX/MEM-WB pipeline. Forwarding is
// selected in EX. A load-use dependency inserts one bubble because the load
// value is not available until the memory response reaches MEM/WB.
module PipelineHazardUnit(
    DecodeOpCode,
    DecodeSourceRegister1,
    DecodeSourceRegister2,
    DecodeValid,
    ExecuteValid,
    ExecuteMemoryRead,
    ExecuteDestinationRegister,
    MemoryValid,
    MemoryRegisterWriteEnable,
    MemoryDestinationRegister,
    MemoryForwardDataValid,
    ExecuteSourceRegister1,
    ExecuteSourceRegister2,
    LoadUseHazard,
    ForwardSource1,
    ForwardSource2
);

    input [6:0] DecodeOpCode;
    input [4:0] DecodeSourceRegister1,DecodeSourceRegister2;
    input DecodeValid,ExecuteValid,ExecuteMemoryRead;
    input [4:0] ExecuteDestinationRegister;
    input MemoryValid,MemoryRegisterWriteEnable,MemoryForwardDataValid;
    input [4:0] MemoryDestinationRegister;
    input [4:0] ExecuteSourceRegister1,ExecuteSourceRegister2;

    output LoadUseHazard;
    output ForwardSource1,ForwardSource2;

    reg DecodeUsesSource1,DecodeUsesSource2;

    always@(*)
    begin
        DecodeUsesSource1=1'b0;
        DecodeUsesSource2=1'b0;
        case(DecodeOpCode)
            7'b0110011: // Register-register arithmetic
            begin
                DecodeUsesSource1=1'b1;
                DecodeUsesSource2=1'b1;
            end
            7'b0010011, // Immediate arithmetic
            7'b0000011, // Load
            7'b1100111: // JALR
                DecodeUsesSource1=1'b1;
            7'b0100011, // Store
            7'b1100011: // Conditional branch
            begin
                DecodeUsesSource1=1'b1;
                DecodeUsesSource2=1'b1;
            end
            default:
            begin
                DecodeUsesSource1=1'b0;
                DecodeUsesSource2=1'b0;
            end
        endcase
    end

    assign LoadUseHazard=DecodeValid && ExecuteValid && ExecuteMemoryRead &&
                         (ExecuteDestinationRegister!=0) &&
                         ((DecodeUsesSource1 &&
                           (DecodeSourceRegister1==ExecuteDestinationRegister)) ||
                          (DecodeUsesSource2 &&
                           (DecodeSourceRegister2==ExecuteDestinationRegister)));

    assign ForwardSource1=MemoryValid && MemoryRegisterWriteEnable &&
                          MemoryForwardDataValid &&
                          (MemoryDestinationRegister!=0) &&
                          (MemoryDestinationRegister==ExecuteSourceRegister1);
    assign ForwardSource2=MemoryValid && MemoryRegisterWriteEnable &&
                          MemoryForwardDataValid &&
                          (MemoryDestinationRegister!=0) &&
                          (MemoryDestinationRegister==ExecuteSourceRegister2);

endmodule

`default_nettype wire
