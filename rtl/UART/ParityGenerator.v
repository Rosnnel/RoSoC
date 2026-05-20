`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: RosnnelMoncada
// 
// Create Date: 03.06.2025 16:45:00
// Design Name: Parity Generator
// Module Name: ParityGenerator
// Project Name: ConsoleAccessProject
// Target Devices: XC7S50-1CSGA324C
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module ParityGenerator(DataIn,ParitySelect,Parity);

    input[1:0]ParitySelect;
    input[7:0]DataIn;
    output reg Parity;

    always@(*)
    begin
        case(ParitySelect)
            2'b00: Parity = 1'b0;
            2'b01: Parity = ~^DataIn; //even
            2'b10: Parity = ^DataIn;  //odd
            default: Parity =1'b0;
        endcase
    end

endmodule
