`timescale 1ns / 1ps

module ImmediateGenerator(Instruction, ImmediateI, ImmediateS, ImmediateB,
ImmediateU, ImmediateJ);

    input [31:7] Instruction;
    output [31:0] ImmediateI, ImmediateS, ImmediateB, ImmediateU, ImmediateJ;

    assign ImmediateI = {{20{Instruction[31]}}, Instruction[31:20]};
    assign ImmediateS = {{20{Instruction[31]}}, Instruction[31:25],
                         Instruction[11:7]};
    assign ImmediateB = {{19{Instruction[31]}}, Instruction[31], Instruction[7],
                         Instruction[30:25], Instruction[11:8], 1'b0};
    assign ImmediateU = {Instruction[31:12], 12'b0};
    assign ImmediateJ = {{11{Instruction[31]}}, Instruction[31], Instruction[19:12],
                         Instruction[20], Instruction[30:21], 1'b0};

endmodule
