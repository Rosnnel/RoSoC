//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`default_nettype none

module APBRequester #(parameter DataWidth = 32, AddrWidth = 16, Slaves = 2)
(PCLK,reset,Start,RD,WR,Addr,Sel,SendData,Strb,PREADY,PSLVERR,PRDATA,
 PSELx,PENABLE,PWRITE,PADDR,PWDATA,PSTRB,DataReceived,Busy,Done,Error);

    localparam StrbWidth = DataWidth/8;
    localparam DecoSlaves = (Slaves>1) ? $clog2(Slaves) : 1;

    input PCLK,reset,Start,RD,WR,PREADY,PSLVERR;
    input [AddrWidth-1:0] Addr;
    input [DataWidth-1:0] SendData,PRDATA;
    input [StrbWidth-1:0] Strb;
    input [DecoSlaves-1:0] Sel;
    output reg [Slaves-1:0] PSELx;
    output reg PENABLE,PWRITE,Busy,Done,Error;
    output reg [AddrWidth-1:0] PADDR;
    output reg [DataWidth-1:0] PWDATA,DataReceived;
    output reg [StrbWidth-1:0] PSTRB;

    localparam Idle     = 3'b000,
               RSetUp   = 3'b001,
               RAccess  = 3'b010,
               WSetUp   = 3'b011,
               WAccess  = 3'b100,
               Complete = 3'b101;

    reg [2:0] CS,NS;
    reg [DecoSlaves-1:0] SelReg;
    reg ErrorReg;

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
                if(Start && RD && !WR)
                    NS = RSetUp;
                else if(Start && WR && !RD)
                    NS = WSetUp;
                else
                    NS = Idle;
            end
            RSetUp:
                NS = RAccess;
            RAccess:
            begin
                if(PREADY)
                    NS = Complete;
                else
                    NS = RAccess;
            end
            WSetUp:
                NS = WAccess;
            WAccess:
            begin
                if(PREADY)
                    NS = Complete;
                else
                    NS = WAccess;
            end
            Complete:
                NS = Idle;
            default:
                NS = Idle;
        endcase
    end

    always@(*)
    begin
        PSELx = {Slaves{1'b0}};
        PENABLE = 1'b0;
        PWRITE = 1'b0;
        Busy = 1'b0;
        Done = 1'b0;
        Error = 1'b0;

        case(CS)
            RSetUp:
            begin
                PSELx[SelReg] = 1'b1;
                Busy = 1'b1;
            end
            RAccess:
            begin
                PSELx[SelReg] = 1'b1;
                PENABLE = 1'b1;
                Busy = 1'b1;
            end
            WSetUp:
            begin
                PSELx[SelReg] = 1'b1;
                PWRITE = 1'b1;
                Busy = 1'b1;
            end
            WAccess:
            begin
                PSELx[SelReg] = 1'b1;
                PENABLE = 1'b1;
                PWRITE = 1'b1;
                Busy = 1'b1;
            end
            Complete:
            begin
                Done = 1'b1;
                Error = ErrorReg;
            end
            default:
            begin
                Busy = 1'b0;
                Done = 1'b0;
                Error = 1'b0;
            end
        endcase
    end

    always@(posedge PCLK or posedge reset)
    begin
        if(reset)
        begin
            PADDR <= {AddrWidth{1'b0}};
            PWDATA <= {DataWidth{1'b0}};
            PSTRB <= {StrbWidth{1'b0}};
            DataReceived <= {DataWidth{1'b0}};
            SelReg <= {DecoSlaves{1'b0}};
            ErrorReg <= 1'b0;
        end
        else
        begin
            if(CS == Idle && Start && (RD ^ WR))
            begin
                PADDR <= Addr;
                PWDATA <= SendData;
                PSTRB <= Strb;
                SelReg <= Sel;
                ErrorReg <= 1'b0;
            end

            if((CS == RAccess || CS == WAccess) && PREADY)
            begin
                DataReceived <= PRDATA;
                ErrorReg <= PSLVERR;
            end
        end
    end

endmodule

`default_nettype wire
