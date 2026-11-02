`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada
// 
// Create Date: 09.06.2025 20:39:11
// Design Name: UART Receiver
// Module Name: RX
// Project Name: ConsoleAccessProject
// Target Devices: XC7S50CSGA-1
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


module RX #(parameter FreqClk=1000000000)(clk,reset,RX,ParitySelect,BaudSelect,RXBusy,ReceivedData,Valid);

    input clk,reset,RX;
    input[2:0]BaudSelect;
    input[1:0]ParitySelect;
    output RXBusy,Valid;
    output [7:0]ReceivedData;

    wire BaudFlg,AccFlg,RX,EnSIPOReg,EnBaudCount,EnAccCount,EnParityCheck,
         EnDataReg,EnReg,EnValidReg,
         ValidtoParityOutR;
    wire[1:0]ParitySelectRegtoPC;
    wire[2:0]SelBaudRegtoBaudCnt;
    wire[7:0]SIPOtoDataReg;
    
    RXFSM RXFSM
    (
        .clk(clk),.reset(reset),.BaudFlg(BaudFlg),.AccFlg(AccFlg),.RX(RX),
        .ParitySelect(ParitySelectRegtoPC),.EnSIPOReg(EnSIPOReg),.EnBaudCount(EnBaudCount),
        .EnAccCount(EnAccCount),.EnParityCheck(EnParityCheck),.EnDataReg(EnDataReg),
        .EnReg(EnReg),.RXBusy(RXBusy),.EnValidReg(EnValidReg)
    );
    
    AccCount #(.MaxCnt(8))AccCount
    (
        .clk(clk),.EnAccCount(EnAccCount),.BaudFlg(BaudFlg),.AccFlg(AccFlg)
    );

    BaudGenerator#(.FreqClk(FreqClk))BaudGenerator
    (
        .clk(clk),.EnBaudCount(EnBaudCount),.BaudSelect(SelBaudRegtoBaudCnt),.BaudFlag(BaudFlg)
    );
    
    EnReg#(.Width(2))ParitySelectReg
    (
        .clk(clk),.En(EnReg),.IN(ParitySelect),.OUT(ParitySelectRegtoPC)
    );
    
    EnReg#(.Width(3))BaudReg
    (
        .clk(clk),.En(EnReg),.IN(BaudSelect),.OUT(SelBaudRegtoBaudCnt)
    );
    
    EnReg#(.Width(1))ValidReg
    (
        .clk(clk),.En(EnValidReg),.IN(ValidtoParityOutR),.OUT(Valid)
    );

    EnReg#(.Width(8))DataOReg
    (
        .clk(clk),.En(EnDataReg),.IN(SIPOtoDataReg),.OUT(ReceivedData)
    );

    ParityChecker ParityChecker
    (
        .EnParityChecker(EnParityCheck),.ParitySelect(ParitySelectRegtoPC),.RX(RX),
        .SIPOData(SIPOtoDataReg),.Valid(ValidtoParityOutR)
    );
    
    SIPOReg SIPOReg
    (
        .clk(clk),.reset(reset),.EnSIPOReg(EnSIPOReg),.BaudFlg(BaudFlg),
        .AccFlg(AccFlg),.IN(RX),.Out(SIPOtoDataReg)
    );

endmodule
