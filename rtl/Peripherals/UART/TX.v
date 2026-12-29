`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada 
// 
// Create Date: 04.06.2025 16:15:39
// Design Name: Transmitter
// Module Name: TX
// Project Name: ConsoleAccessProject
// Target Devices: XC7S50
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


module TX #(parameter FreqClk= 100000000)
(reset,clk,StartTX,DataIn,ParitySelect,BaudSelect,TX,TXBusy);

  input clk,reset,StartTX;
  input [1:0]ParitySelect;
  input [2:0]BaudSelect; 
  input [7:0]DataIn;
  output reg TX;
  output TXBusy; 

  wire EnReg,EnAccCount,BaudFlg,AccFlg,EnBaudCount,EnPISOReg,Load,
       PISORegtoMUX,ParityGentoMUX;
  wire [1:0]ParityRegtoParityGen,MUXSel;
  wire [2:0]BaudRegtoBaudCounter;
  wire [7:0]DataRegtoPISOReg;
  
  EnReg #(.Width(3))BaudReg
  (
      .clk(clk),.En(EnReg),.IN(BaudSelect),.OUT(BaudRegtoBaudCounter)
  );
  EnReg #(.Width(8))DataReg
  (
      .clk(clk),.En(EnReg),.IN(DataIn),.OUT(DataRegtoPISOReg)
  );
  EnReg #(.Width(2))ParityReg
  (
      .clk(clk),.En(EnReg),.IN(ParitySelect),.OUT(ParityRegtoParityGen)
  );
  
  AccCount #(.MaxCnt(8))AccCount
  (
    .clk(clk),.EnAccCount(EnAccCount),.BaudFlg(BaudFlg),.AccFlg(AccFlg)
  );
  
  BaudGenerator#(.FreqClk(FreqClk))BaudGenerator
  (
    .clk(clk),.EnBaudCount(EnBaudCount),.BaudSelect(BaudRegtoBaudCounter),.BaudFlag(BaudFlg)
  );
  
  PISOReg PISOReg
  (
    .clk(clk),.EnPISOReg(EnPISOReg),.BaudFlg(BaudFlg),.Load(Load),.DataIn(DataRegtoPISOReg),
    .ShiftedData(PISORegtoMUX)
  );

  ParityGenerator ParityGenerator
  (
    .DataIn(DataRegtoPISOReg),.ParitySelect(ParityRegtoParityGen),.Parity(ParityGentoMUX)
  );
  
  TXFSM TXFSM
  (
    .clk(clk),.reset(reset),.StartTX(StartTX),.ParitySelect(ParityRegtoParityGen),
    .BaudFlg(BaudFlg),.AccFlg(AccFlg),.TXBusy(TXBusy),.EnReg(EnReg),
    .EnPISOReg(EnPISOReg),.Load(Load),.MUXSel(MUXSel),.EnBaudCount(EnBaudCount),
    .EnAccCount(EnAccCount)
  );
  
  always@(*)
  begin
    case(MUXSel)
        2'b00: TX = PISORegtoMUX|AccFlg;
        2'b01: TX = ParityGentoMUX;
        2'b10: TX=1'b0;
        2'b11: TX=1'b1;
    endcase
  end

endmodule
