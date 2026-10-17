`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada
// 
// Create Date: 03.06.2025 18:46:24
// Design Name: Enabled Register
// Module Name: EnReg
// Project Name: ConsoleAccessProject
// Target Devices: XC7S50CSGA324C-1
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


module EnReg#(parameter Width=8)(clk,En,IN,OUT);

    input clk,En;
    input[Width-1:0]IN;
    output reg [Width-1:0]OUT;
    
    always@(posedge clk)
    begin
        if(~En)
            OUT <= IN;
    end

endmodule
