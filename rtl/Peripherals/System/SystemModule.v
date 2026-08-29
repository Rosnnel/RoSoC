//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`default_nettype none

module SystemModule #(
    parameter IDADDR        = 16'h0400,
    parameter VERSIONADDR   = 16'h0401,
    parameter FEATURESADDR  = 16'h0402,
    parameter CYCLEADDR     = 16'h0403,
    parameter TRAPCAUSEADDR = 16'h0404,
    parameter TRAPPCADDR    = 16'h0405,
    parameter TRAPVALUEADDR = 16'h0406
)
(clk,reset,TrapValid,TrapCause,TrapPC,TrapValue,RespReady,Address,
 ReceivedData,WriteStrobes,ResponseData,Busy,RdWr);

    input clk,reset,TrapValid,Busy,RdWr;
    input [31:0] TrapCause,TrapPC,TrapValue,ReceivedData;
    input [15:0] Address;
    input [3:0] WriteStrobes;
    output reg RespReady;
    output reg [31:0] ResponseData;

    reg [63:0] CycleCounter;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            CycleCounter <= 64'b0;
        else
            CycleCounter <= CycleCounter+1'b1;
    end

    localparam Idle   = 2'b00,
               Read   = 2'b01,
               Return = 2'b10;

    reg [1:0] CS,NS;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            CS <= Idle;
        else
            CS <= NS;
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                if(Busy && !RdWr)
                    NS=Read;
                else if(Busy && RdWr)
                    NS=Return;
                else
                    NS=Idle;
            end
            Read:
                NS=Return;
            Return:
                NS=Idle;
            default:
                NS=Idle;
        endcase
    end

    always@(*)
    begin
        if(CS == Return)
            RespReady=1'b1;
        else
            RespReady=1'b0;
    end

    always@(*)
    begin
        case(Address)
            IDADDR:        ResponseData=32'h5253_5634;
            VERSIONADDR:   ResponseData=32'h0004_0000;
            FEATURESADDR:  ResponseData=32'h0000_07FF;
            CYCLEADDR:     ResponseData=CycleCounter[31:0];
            TRAPCAUSEADDR: ResponseData=TrapValid ? TrapCause : 32'b0;
            TRAPPCADDR:    ResponseData=TrapValid ? TrapPC : 32'b0;
            TRAPVALUEADDR: ResponseData=TrapValid ? TrapValue : 32'b0;
            default:
            begin
                ResponseData=32'b0;
                if(WriteStrobes[0]) ResponseData[7:0]=ReceivedData[7:0];
                if(WriteStrobes[1]) ResponseData[15:8]=ReceivedData[15:8];
                if(WriteStrobes[2]) ResponseData[23:16]=ReceivedData[23:16];
                if(WriteStrobes[3]) ResponseData[31:24]=ReceivedData[31:24];
            end
        endcase
    end

endmodule

`default_nettype wire
