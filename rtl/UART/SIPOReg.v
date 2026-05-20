`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada
// 
// Create Date: 06.06.2025 09:23:28
// Design Name: Setian Input - Parallel output register
// Module Name: SIPOReg
// Project Name: ConsoleAccessProject 
// Target Devices: xc7s50csga324-1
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


module SIPOReg(clk,EnSIPOReg,BaudFlg,AccFlg,IN,Out);

    input clk,EnSIPOReg,BaudFlg,IN,AccFlg;
    output reg [7:0]Out;
    
    always@(posedge clk)
    begin
        if(EnSIPOReg&&BaudFlg&&(~AccFlg))
            Out <= {IN,Out[7:1]};        
    end

endmodule
