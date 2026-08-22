`timescale 1ns / 1ps
`default_nettype none

// APB front end used by the native peripherals.  The setup phase is latched
// and the access phase remains active until the peripheral raises RespReady.
module APBCompleter #(parameter DataWidth = 32,
                      parameter AddrWidth = 16)
(PCLK,reset,PSEL,PWRITE,PENABLE,RespReady,PSTRB,PWDATA,PADDR,PRDATA,
 PREADY,Address,ReceivedData,ResponseData,Busy,RdWr);

    localparam StrbWidth = DataWidth/8;

    input PCLK,reset,PSEL,PWRITE,PENABLE,RespReady;
    input [StrbWidth-1:0] PSTRB;
    input [DataWidth-1:0] PWDATA,ResponseData;
    input [AddrWidth-1:0] PADDR;
    output reg PREADY,Busy,RdWr;
    output reg [AddrWidth-1:0] Address;
    output reg [DataWidth-1:0] ReceivedData,PRDATA;

    localparam Idle    = 2'b00,
               RAccess = 2'b01,
               WAccess = 2'b10;

    reg [1:0] CS,NS;
    reg CaptureRead,CaptureWrite,CaptureAddress;
    integer ByteIndex;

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
        CaptureRead = 1'b0;
        CaptureWrite = 1'b0;
        CaptureAddress = 1'b0;

        case(CS)
            Idle:
            begin
                CaptureRead = PSEL && !PENABLE && !PWRITE;
                CaptureWrite = PSEL && !PENABLE && PWRITE;
                CaptureAddress = PSEL && !PENABLE;
            end
            RAccess:
            begin
                PREADY = RespReady && PENABLE;
                Busy = 1'b1;
                RdWr = 1'b0;
                CaptureRead = 1'b1;
            end
            WAccess:
            begin
                PREADY = RespReady && PENABLE;
                Busy = 1'b1;
                RdWr = 1'b1;
                CaptureWrite = 1'b1;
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
            PRDATA <= {DataWidth{1'b0}};
        end
        else
        begin
            if(CaptureAddress)
                Address <= PADDR;
            if(CaptureRead)
                PRDATA <= ResponseData;
        end
    end

    always@(posedge PCLK or posedge reset)
    begin
        if(reset)
            ReceivedData <= {DataWidth{1'b0}};
        else if(CaptureWrite)
        begin
            for(ByteIndex=0; ByteIndex<StrbWidth; ByteIndex=ByteIndex+1)
            begin
                if(PSTRB[ByteIndex])
                    ReceivedData[ByteIndex*8 +: 8] <=
                        PWDATA[ByteIndex*8 +: 8];
                else
                    ReceivedData[ByteIndex*8 +: 8] <=
                        ResponseData[ByteIndex*8 +: 8];
            end
        end
    end

endmodule

`default_nettype wire
