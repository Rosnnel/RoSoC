//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`default_nettype none

module APBCompleter #(parameter DataWidth = 32, AddrWidth = 16)
(PCLK,reset,PSEL,PWRITE,PENABLE,RespReady,PSTRB,PWDATA,PADDR,PRDATA,PREADY,
 Address,ReceivedData,WriteStrobes,ResponseData,Busy,RdWr);

    localparam StrbWidth = DataWidth/8;

    input PCLK,reset,PSEL,PWRITE,PENABLE,RespReady;
    input [StrbWidth-1:0] PSTRB;
    input [DataWidth-1:0] PWDATA,ResponseData;
    input [AddrWidth-1:0] PADDR;
    output reg PREADY,Busy,RdWr;
    output reg [AddrWidth-1:0] Address;
    output reg [DataWidth-1:0] ReceivedData,PRDATA;
    output reg [StrbWidth-1:0] WriteStrobes;

    localparam Idle    = 2'b00,
               RAccess = 2'b01,
               WAccess = 2'b10;

    reg [1:0] CS,NS;

    always@(posedge PCLK or posedge reset)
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
                if(PSEL && !PENABLE && !PWRITE)
                    NS = RAccess;
                else if(PSEL && !PENABLE && PWRITE)
                    NS = WAccess;
                else
                    NS = Idle;
            end
            RAccess:
            begin
                if(PENABLE && RespReady)
                    NS = Idle;
                else
                    NS = RAccess;
            end
            WAccess:
            begin
                if(PENABLE && RespReady)
                    NS = Idle;
                else
                    NS = WAccess;
            end
            default:
                NS = Idle;
        endcase
    end

    always@(*)
    begin
        PREADY = 1'b0;
        Busy = 1'b0;
        RdWr = 1'b0;

        case(CS)
            RAccess:
            begin
                PREADY = PENABLE && RespReady;
                Busy = 1'b1;
                RdWr = 1'b0;
            end
            WAccess:
            begin
                PREADY = PENABLE && RespReady;
                Busy = 1'b1;
                RdWr = 1'b1;
            end
            default:
            begin
                PREADY = 1'b0;
                Busy = 1'b0;
                RdWr = 1'b0;
            end
        endcase
    end

    always@(posedge PCLK or posedge reset)
    begin
        if(reset)
        begin
            Address <= {AddrWidth{1'b0}};
            ReceivedData <= {DataWidth{1'b0}};
            WriteStrobes <= {StrbWidth{1'b0}};
            PRDATA <= {DataWidth{1'b0}};
        end
        else
        begin
            if(CS == Idle && PSEL && !PENABLE)
                Address <= PADDR;

            if(CS == Idle && PSEL && !PENABLE && PWRITE)
            begin
                ReceivedData <= PWDATA;
                WriteStrobes <= PSTRB;
            end

            if(CS == RAccess)
                PRDATA <= ResponseData;
        end
    end

endmodule

`default_nettype wire
