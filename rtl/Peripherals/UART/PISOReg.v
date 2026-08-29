`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada
// 
// Create Date: 03.06.2025 16:05:12
// Design Name: Piso Register
// Module Name: PISOReg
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


module PISOReg(clk,EnPISOReg,BaudFlg,Load,DataIn,ShiftedData);

    input clk,EnPISOReg,BaudFlg,Load;
    input[7:0]DataIn;
    output ShiftedData;       
    
    reg [7:0]tmp;
    
    always@(posedge clk)
    begin
        if(Load)
            tmp <= DataIn;
        else if(EnPISOReg&&BaudFlg)
            tmp <= {1'b0,tmp[7:1]};
    end    

    assign ShiftedData = tmp[0];

endmodule
