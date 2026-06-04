`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada 
// 
// Create Date: 04.06.2025 14:44:52
// Design Name: Transmitter Finite State Machine
// Module Name: TXFSM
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


module TXFSM(clk,reset,StartTX,ParitySelect,BaudFlg,AccFlg,TXBusy,EnReg,EnPISOReg,Load,MUXSel,EnBaudCount,EnAccCount);

    input clk,reset,StartTX,BaudFlg,AccFlg;
    input[1:0]ParitySelect;
    output reg TXBusy,EnReg,EnPISOReg,EnBaudCount,EnAccCount,Load;
    output reg [1:0]MUXSel;

    parameter Idle=3'b000,
              Start=3'b001,
              Data=3'b010,
              Parity=3'b011,
              Stop=3'b100;
              
    reg[2:0]CS,NS;
    
    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            CS<=Idle;
        end
        else
        begin
            CS<=NS;
        end
    end
              
    always@(*)
    begin
        case(CS)
            Idle:
            begin
                if(StartTX)
                    NS=Start;
                else
                    NS=Idle;
            end
            Start:
            begin
                if(BaudFlg)
                    NS=Data;
                else
                    NS=Start;
            end
            Data:
            begin
                if(AccFlg&&(ParitySelect>2'b0))
                    NS=Parity;
                else if(AccFlg&&(ParitySelect==2'b0))
                    NS=Stop;
                else
                    NS=Data;
            end
            Parity:
            begin
                if(BaudFlg)
                    NS=Stop;
                else
                    NS=Parity;
            end
            Stop:
            begin
                if(BaudFlg)
                    NS=Idle;
                else
                    NS=Stop;
            end
            default:
                NS=Idle;
        endcase
    end              

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                EnReg=1'b0; EnPISOReg=1'b0; MUXSel=2'b11; 
                EnBaudCount=1'b0; EnAccCount=1'b0; Load=1'b0;
                TXBusy=1'b0;
            end
            Start:
            begin
                EnReg=1'b1; EnPISOReg=1'b0; MUXSel=2'b10; 
                EnBaudCount=1'b1; EnAccCount=1'b0; Load=1'b1;
                TXBusy=1'b1;
            end
            Data:
            begin
                EnReg=1'b1; EnPISOReg=1'b1; MUXSel=2'b00; 
                EnBaudCount=1'b1; EnAccCount=1'b1; Load=1'b0;
                TXBusy=1'b1;
            end
            Parity:
            begin
                EnReg=1'b1; EnPISOReg=1'b0; MUXSel=2'b01; 
                EnBaudCount=1'b1; EnAccCount=1'b0; Load=1'b0;
                TXBusy=1'b1;
            end
            Stop:
            begin
                EnReg=1'b1; EnPISOReg=1'b0; MUXSel=2'b11; 
                EnBaudCount=1'b1; EnAccCount=1'b0; Load=1'b0;
                TXBusy=1'b1;
            end
            default:
            begin
                EnReg=1'b0; EnPISOReg=1'b0; MUXSel=2'b11; 
                EnBaudCount=1'b0; EnAccCount=1'b0; Load=1'b0;
                TXBusy=1'b0;
            end
        endcase
    end

endmodule
