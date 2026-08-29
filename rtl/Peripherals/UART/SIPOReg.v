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


module SIPOReg(clk,reset,EnSIPOReg,BaudFlg,AccFlg,IN,Out);

    input clk,reset,EnSIPOReg,BaudFlg,IN,AccFlg;
    output reg [7:0]Out;

    reg BaudFlgD;
    
    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Out <= 8'b0;
            BaudFlgD <= 1'b0;
        end
        else
        begin
            BaudFlgD <= BaudFlg;
            if(EnSIPOReg&&BaudFlgD&&~AccFlg)
                Out <= {IN,Out[7:1]};
        end
    end

endmodule
