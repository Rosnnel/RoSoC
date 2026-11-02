`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07.06.2025 17:49:06
// Design Name: Parity Checker
// Module Name: ParityChecker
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


module ParityChecker(EnParityChecker,ParitySelect,RX,SIPOData,Valid);

    input EnParityChecker,RX;
    input [1:0]ParitySelect;
    input[7:0]SIPOData;
    output Valid;
    
    reg ParityCal;
    
    always@(*)
    begin
        case(ParitySelect)
            2'b00: ParityCal = 1'b0;
            2'b01: ParityCal = ^SIPOData;
            2'b10: ParityCal = ~^SIPOData;
            default: ParityCal = 1'b0;
        endcase
    end

    assign Valid = (ParitySelect==2'b00) ? 1'b1 :
                   (ParityCal==RX && EnParityChecker);

endmodule
