`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada
// 
// Create Date: 03.06.2025 17:00:19
// Design Name: aAccumulator counter
// Module Name: AccCount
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


module AccCount#(parameter MaxCnt=8)(clk,EnAccCount,BaudFlg,AccFlg);
    
    input clk,EnAccCount,BaudFlg;
    output reg AccFlg;
    
    reg [3:0]Count;
        
    always@(posedge clk)
    begin
        if(EnAccCount&&BaudFlg)
        begin
            if(Count>=MaxCnt-1)
            begin
               Count<=4'b0;
               AccFlg<=1'b1; 
            end
            else
            begin
                Count<=Count+1;
                AccFlg<=1'b0;
            end
        end
        else if(~EnAccCount)
        begin
            Count<=4'b0;
            AccFlg<=1'b0;
        end
    end
endmodule
