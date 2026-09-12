`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada
// 
// Create Date: 03.06.2025 15:34:44
// Design Name: Baud Generator
// Module Name: BaudGenerator
// Project Name: ConsoleAccessProject
// Target Devices: 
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


module BaudGenerator#(parameter FreqClk=100000000)(clk,EnBaudCount,BaudSelect,BaudFlag);
    
    input clk,EnBaudCount;
    input[2:0]BaudSelect;
    output reg BaudFlag;    
    
    localparam [31:0] Div9600=FreqClk/9600,
                      Div19200=FreqClk/19200,
                      Div38400=FreqClk/38400,
                      Div57600=FreqClk/57600,
                      Div115200=FreqClk/115200;
    
    
    reg [31:0] Div;
    reg [31:0] Count;
    wire [31:0] EffectiveDiv = (Div == 0) ? 32'd1 : Div;
    
    always@(*)
    begin
        case(BaudSelect)
            3'b000: Div = Div9600;
            3'b001: Div = Div19200;
            3'b010: Div = Div38400;
            3'b011: Div = Div57600;
            3'b100: Div = Div115200;
            default: Div= Div115200;
        endcase
    end
    
    always@(posedge clk)
    begin
        if(EnBaudCount)
        begin
            if(Count>=EffectiveDiv-1'b1)
            begin
                BaudFlag <= 1'b1;
                Count<=32'b0;
            end
            else
            begin
                BaudFlag <= 1'b0;
                Count <= Count+1;
            end
        end
        else
        begin
            BaudFlag <= 1'b0;
            Count <= 32'b0;
        end
    end
    
endmodule
