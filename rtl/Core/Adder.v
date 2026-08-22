`timescale 1ns / 1ps

module Adder #(parameter Width = 32)(OperandA, OperandB, Result);

    input [Width-1:0] OperandA, OperandB;
    output [Width-1:0] Result;

    assign Result = OperandA + OperandB;

endmodule
