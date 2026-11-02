//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

module SystemModule #(
    parameter PhysicalLanes = 2,
    parameter IDADDR        = 16'h4000,
    parameter VERSIONADDR   = 16'h4001,
    parameter FEATURESADDR  = 16'h4002,
    parameter CYCLELOWADDR  = 16'h4003,
    parameter CYCLEHIGHADDR = 16'h4004,
    parameter INSTRETLOWADDR  = 16'h4005,
    parameter INSTRETHIGHADDR = 16'h4006,
    parameter TRAPCAUSEADDR = 16'h4007,
    parameter TRAPPCADDR    = 16'h4008,
    parameter TRAPVALUEADDR = 16'h4009,
    parameter ISSUECONTROLADDR = 16'h400A,
    parameter SystemVersion = 32'h0007_0000,
    parameter SystemFeatures = 32'h0000_07FF
)
(clk,reset,TrapValid,TrapCause,TrapPC,TrapValue,CommitValid,
 CommitValidSecond,EnableSecondIssue,RespReady,Address,
 ReceivedData,WriteStrobes,ResponseData,Busy,RdWr);

    input clk,reset,TrapValid,CommitValid,CommitValidSecond,Busy,RdWr;
    input [31:0] TrapCause,TrapPC,TrapValue,ReceivedData;
    input [15:0] Address;
    input [3:0] WriteStrobes;
    output reg RespReady;
    output reg [31:0] ResponseData;
    output reg EnableSecondIssue;

    reg [63:0] CycleCounter,InstructionRetiredCounter;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            CycleCounter <= 64'b0;
            InstructionRetiredCounter <= 64'b0;
        end
        else
        begin
            CycleCounter <= CycleCounter+1'b1;
            if(CommitValid && CommitValidSecond)
                InstructionRetiredCounter <= InstructionRetiredCounter+64'd2;
            else if(CommitValid || CommitValidSecond)
                InstructionRetiredCounter <= InstructionRetiredCounter+64'd1;
        end
    end

    localparam Idle   = 2'b00,
               Read   = 2'b01,
               Return = 2'b10;

    reg [1:0] CS,NS;

    // Benchmark control inherited from the physically tested 00B package.
    // Reset keeps the original dual-issue behavior.
    always@(posedge clk or posedge reset)
    begin
        if(reset)
            EnableSecondIssue<=PhysicalLanes==2;
        else if(CS==Idle && Busy && RdWr &&
                Address==ISSUECONTROLADDR && WriteStrobes[0])
            EnableSecondIssue<=(PhysicalLanes==2) && ReceivedData[0];
    end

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
            IDADDR:        ResponseData=32'h5253_5637;
            VERSIONADDR:   ResponseData=SystemVersion;
            FEATURESADDR:  ResponseData=SystemFeatures;
            CYCLELOWADDR:  ResponseData=CycleCounter[31:0];
            CYCLEHIGHADDR: ResponseData=CycleCounter[63:32];
            INSTRETLOWADDR:  ResponseData=InstructionRetiredCounter[31:0];
            INSTRETHIGHADDR: ResponseData=InstructionRetiredCounter[63:32];
            TRAPCAUSEADDR: ResponseData=TrapValid ? TrapCause : 32'b0;
            TRAPPCADDR:    ResponseData=TrapValid ? TrapPC : 32'b0;
            TRAPVALUEADDR: ResponseData=TrapValid ? TrapValue : 32'b0;
            ISSUECONTROLADDR: ResponseData={31'b0,EnableSecondIssue};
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
