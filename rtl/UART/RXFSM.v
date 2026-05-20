`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Rosnnel Moncada
// 
// Create Date: 07.06.2025 17:46:28
// Design Name: Receiver Finite State Machine
// Module Name: RXFSM
// Project Name: 
// Target Devices: xc7s5csga-1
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


module RXFSM
(clk,reset,BaudFlg,AccFlg,RX,ParitySelect,EnSIPOReg,EnBaudCount,
EnAccCount,EnParityCheck,EnDataReg,EnReg,RXBusy,EnValidReg);

    input clk,reset,BaudFlg,AccFlg,RX;
    input[1:0]ParitySelect;
    output reg RXBusy,EnBaudCount,EnSIPOReg,EnAccCount,EnParityCheck,EnDataReg,EnReg,EnValidReg;

    parameter Idle=3'b000,
              Start=3'b001,
              Data=3'b010,
              Parity=3'b011,
              Stop=3'b100;

    reg [2:0]CS,NS;
    
    always@(posedge clk or posedge reset)
    begin
        if(reset)
            CS<=Idle;
        else
            CS<=NS;
    end
                  
    always@(*)
    begin
        case(CS)
            Idle:
            begin
                if(RX)
                    NS=Idle;
                else    
                    NS=Start;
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
                if(AccFlg&&(ParitySelect>0))
                    NS=Parity;
                else if(AccFlg&&(ParitySelect==0))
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
            begin
                NS=Idle;
            end
        endcase
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                EnReg=1'b0;EnSIPOReg=1'b0;EnParityCheck=1'b0;EnDataReg=1'b1;
                EnAccCount=1'b0;EnValidReg=1'b1;
                if(RX)
                begin
                    EnBaudCount=1'b0;
                    RXBusy=1'b0;
                end
                else    
                begin
                    EnBaudCount=1'b1;
                    RXBusy=1'b1;
                end
            end
            Start:
            begin
                EnReg=1'b1;EnParityCheck=1'b0;EnDataReg=1'b1;
                EnBaudCount=1'b1;RXBusy=1'b1;EnValidReg=1'b1;
                if(BaudFlg)
                begin
                    EnAccCount=1'b1;
                    EnSIPOReg=1'b1;
                end
                else    
                begin
                    EnAccCount=1'b0;
                    EnSIPOReg=1'b0;
                end
            end
            Data:
            begin
                EnReg=1'b1;EnSIPOReg=1'b1;EnDataReg=1'b1;
                EnBaudCount=1'b1;EnAccCount=1'b1;RXBusy=1'b1;EnValidReg=1'b1;
                if(AccFlg)
                begin
                    EnParityCheck=1'b1;
                end
                else
                begin
                    EnParityCheck=1'b0;
                end
            end
            Parity:
            begin
                EnReg=1'b1;EnSIPOReg=1'b0;EnParityCheck=1'b1;EnDataReg=1'b1;
                EnBaudCount=1'b1;EnAccCount=1'b0;RXBusy=1'b1;
                if(BaudFlg)
                    EnValidReg=1'b0;
                else    
                    EnValidReg=1'b1;
            end
            Stop:
            begin
                EnReg=1'b1;EnSIPOReg=1'b0;EnParityCheck=1'b0;EnDataReg=1'b0;
                EnBaudCount=1'b1;EnAccCount=1'b0;RXBusy=1'b1;EnValidReg=1'b1;
            end
            default:
            begin
                EnReg=1'b0;EnSIPOReg=1'b0;EnParityCheck=1'b0;EnDataReg=1'b0;
                EnBaudCount=1'b0;EnAccCount=1'b0;RXBusy=1'b0;EnValidReg=1'b1;
            end
        endcase
    end

endmodule
