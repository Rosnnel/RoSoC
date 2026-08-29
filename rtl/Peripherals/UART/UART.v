`timescale 1ns / 100ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada
// 
// Create Date: 13.06.2025 19:21:38
// Design Name: Universal Asynchornous Receiver Transceiver
// Module Name: UART
// Project Name: ConsoleAccessProject
// Target Devices: xcs7csga324-1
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


module UART #(parameter FreqClk=1000000000)
(clk,reset,RX,ParitySelect,BaudSelect,StartTX,DataIn,RXBusy,ReceivedData,Valid,TX,TXBusy);

    input clk,reset,RX,StartTX;
    input[7:0]DataIn;
    input[2:0]BaudSelect;
    input[1:0]ParitySelect;
    output RXBusy,Valid,TX,TXBusy;
    output [7:0]ReceivedData;
    
    RX #(FreqClk)Receiver(clk,reset,RX,ParitySelect,BaudSelect,RXBusy,ReceivedData,Valid);
    TX #(FreqClk)Transmitter(reset,clk,StartTX,DataIn,ParitySelect,BaudSelect,TX,TXBusy);
    
endmodule
