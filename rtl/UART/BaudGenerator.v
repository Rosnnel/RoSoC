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
    
    localparam Div9600=FreqClk/19'd9600,
              Div19200=FreqClk/19'd19200,
              Div38400=FreqClk/19'd38400,
              Div57600=FreqClk/19'd57600,
              Div115200=FreqClk/19'd115200;
    
    
    reg [18:0]BaudRate;
    reg[18:0]Div;
    reg [18:0]Count;
    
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
            if(Count>=((Div-1)))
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
