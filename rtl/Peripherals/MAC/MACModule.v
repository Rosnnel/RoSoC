//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`default_nettype none

module MACModule #(
    parameter CTRLADDR       = 16'h0480,
    parameter STATUSADDR     = 16'h0481,
    parameter AADDR          = 16'h0482,
    parameter BADDR          = 16'h0483,
    parameter RESULTLOWADDR  = 16'h0484,
    parameter RESULTHIGHADDR = 16'h0485,
    parameter COUNTADDR      = 16'h0486
)
(clk,reset,RespReady,Address,ReceivedData,WriteStrobes,ResponseData,Busy,RdWr);

    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;
    input [3:0] WriteStrobes;
    output reg [31:0] ResponseData;
    output reg RespReady;

    reg [31:0] MACControl,OperandA,OperandB,OperationCount;
    reg [63:0] MACResult;
    reg MACBusy,MACDone;

    function [31:0] MergeWrite;
        input [31:0] CurrentValue,NewValue;
        input [3:0] Strobes;
        begin
            MergeWrite = CurrentValue;
            if(Strobes[0]) MergeWrite[7:0] = NewValue[7:0];
            if(Strobes[1]) MergeWrite[15:8] = NewValue[15:8];
            if(Strobes[2]) MergeWrite[23:16] = NewValue[23:16];
            if(Strobes[3]) MergeWrite[31:24] = NewValue[31:24];
        end
    endfunction

    wire [31:0] MergedControl =
        MergeWrite(MACControl,ReceivedData,WriteStrobes);
    wire [31:0] MergedOperandA =
        MergeWrite(OperandA,ReceivedData,WriteStrobes);
    wire [31:0] MergedOperandB =
        MergeWrite(OperandB,ReceivedData,WriteStrobes);
    wire [31:0] MergedResultLow =
        MergeWrite(MACResult[31:0],ReceivedData,WriteStrobes);
    wire [31:0] MergedResultHigh =
        MergeWrite(MACResult[63:32],ReceivedData,WriteStrobes);

    wire [63:0] UnsignedProduct = $unsigned(OperandA)*$unsigned(OperandB);
    wire signed [63:0] SignedProduct = $signed(OperandA)*$signed(OperandB);
    wire [63:0] StartProduct = MergedControl[3] ?
                                SignedProduct : UnsignedProduct;
    wire [31:0] MACStatus = {30'b0,MACDone,MACBusy};

    localparam Idle         = 5'b00000,
               WrControl    = 5'b00001,
               RdControl    = 5'b00010,
               RdStatus     = 5'b00011,
               WrA          = 5'b00100,
               RdA          = 5'b00101,
               WrB          = 5'b00110,
               RdB          = 5'b00111,
               WrResultLow  = 5'b01000,
               RdResultLow  = 5'b01001,
               WrResultHigh = 5'b01010,
               RdResultHigh = 5'b01011,
               RdCount      = 5'b01100,
               Return0      = 5'b01101,
               Return1      = 5'b01110,
               Return2      = 5'b01111;

    reg [4:0] CS,NS;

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
                if(Busy && !RdWr && Address == CTRLADDR) NS=RdControl;
                else if(Busy && RdWr && Address == CTRLADDR) NS=WrControl;
                else if(Busy && !RdWr && Address == STATUSADDR) NS=RdStatus;
                else if(Busy && !RdWr && Address == AADDR) NS=RdA;
                else if(Busy && RdWr && Address == AADDR) NS=WrA;
                else if(Busy && !RdWr && Address == BADDR) NS=RdB;
                else if(Busy && RdWr && Address == BADDR) NS=WrB;
                else if(Busy && !RdWr && Address == RESULTLOWADDR) NS=RdResultLow;
                else if(Busy && RdWr && Address == RESULTLOWADDR) NS=WrResultLow;
                else if(Busy && !RdWr && Address == RESULTHIGHADDR) NS=RdResultHigh;
                else if(Busy && RdWr && Address == RESULTHIGHADDR) NS=WrResultHigh;
                else if(Busy && !RdWr && Address == COUNTADDR) NS=RdCount;
                else NS=Idle;
            end
            WrControl,RdControl,RdStatus,WrA,RdA,WrB,RdB,WrResultLow,
            RdResultLow,WrResultHigh,RdResultHigh,RdCount:
                NS=Return0;
            Return0:
            begin
                if(MACBusy)
                    NS=Return0;
                else
                    NS=Return1;
            end
            Return1:
                NS=Return2;
            Return2:
                NS=Idle;
            default:
                NS=Idle;
        endcase
    end

    always@(*)
    begin
        if(CS == Return2)
            RespReady = 1'b1;
        else
            RespReady = 1'b0;
    end

    always@(*)
    begin
        case(Address)
            CTRLADDR:       ResponseData=MACControl;
            STATUSADDR:     ResponseData=MACStatus;
            AADDR:          ResponseData=OperandA;
            BADDR:          ResponseData=OperandB;
            RESULTLOWADDR:  ResponseData=MACResult[31:0];
            RESULTHIGHADDR: ResponseData=MACResult[63:32];
            COUNTADDR:      ResponseData=OperationCount;
            default:      ResponseData=32'b0;
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            MACControl <= 32'b0;
            OperandA <= 32'b0;
            OperandB <= 32'b0;
            MACResult <= 64'b0;
            OperationCount <= 32'b0;
            MACBusy <= 1'b0;
            MACDone <= 1'b0;
        end
        else
        begin
            if(CS == WrA)
                OperandA <= MergedOperandA;
            else if(CS == WrB)
                OperandB <= MergedOperandB;
            else if(CS == WrResultLow)
                MACResult[31:0] <= MergedResultLow;
            else if(CS == WrResultHigh)
                MACResult[63:32] <= MergedResultHigh;

            if(CS == WrControl)
            begin
                MACControl <= MergedControl & 32'hFFFF_FFFC;
                if(MergedControl[1])
                begin
                    MACResult <= 64'b0;
                    MACDone <= 1'b0;
                    MACBusy <= 1'b0;
                end
                else if(MergedControl[0] && !MACBusy)
                begin
                    MACBusy <= 1'b1;
                    MACDone <= 1'b0;
                    OperationCount <= OperationCount+1'b1;
                    if(MergedControl[2])
                        MACResult <= MACResult+StartProduct;
                    else
                        MACResult <= StartProduct;
                end
            end
            else if(MACBusy)
            begin
                MACBusy <= 1'b0;
                MACDone <= 1'b1;
            end
        end
    end

endmodule

`default_nettype wire
