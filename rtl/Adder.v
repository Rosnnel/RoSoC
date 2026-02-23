`timescale 1ns / 1ps

module Adder #(parameter width=32)(IN1, IN2, OUT);

    input [width-1:0] IN1, IN2;
    output [width-1:0] OUT;
    assign OUT = IN1 + IN2;

endmodule

