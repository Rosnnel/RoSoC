`timescale 1ns / 1ps
`default_nettype none
`include "ROSSoCMemoryMap.vh"

module NativeToAPBBridge(
    PCLK,
    reset,
    Request,
    Write,
    Address,
    WriteData,
    ByteEnable,
    PeripheralSelect,
    ReadData,
    Ready,
    Error,
    PSEL,
    PENABLE,
    PWRITE,
    PADDR,
    PWDATA,
    PSTRB,
    PRDATA,
    PREADY,
    PSLVERR
);

    input PCLK, reset, Request, Write;
    input [31:0] Address, WriteData;
    input [3:0] ByteEnable;
    input [`ROSSOC_PERIPHERAL_COUNT-1:0] PeripheralSelect;
    output [31:0] ReadData;
    output Ready, Error;

    output reg [`ROSSOC_PERIPHERAL_COUNT-1:0] PSEL;
    output reg PENABLE, PWRITE;
    output reg [31:0] PADDR, PWDATA;
    output reg [3:0] PSTRB;
    input [31:0] PRDATA;
    input PREADY, PSLVERR;

    localparam [1:0] Idle = 2'b00;
    localparam [1:0] Setup = 2'b01;
    localparam [1:0] Access = 2'b10;

    reg [1:0] State;
    reg [31:0] ReadDataReg;

    assign ReadData = (State == Access && PREADY) ? PRDATA : ReadDataReg;
    assign Ready = (State == Access) && PREADY;
    assign Error = Ready && PSLVERR;

    always@(posedge PCLK or posedge reset)
    begin
        if(reset)
        begin
            State <= Idle;
            PSEL <= {`ROSSOC_PERIPHERAL_COUNT{1'b0}};
            PENABLE <= 1'b0;
            PWRITE <= 1'b0;
            PADDR <= 32'b0;
            PWDATA <= 32'b0;
            PSTRB <= 4'b0;
            ReadDataReg <= 32'b0;
        end
        else
        begin
            case(State)
                Idle:
                begin
                    PENABLE <= 1'b0;
                    if(Request)
                    begin
                        PSEL <= PeripheralSelect;
                        PWRITE <= Write;
                        PADDR <= Address;
                        PWDATA <= WriteData;
                        PSTRB <= ByteEnable;
                        State <= Setup;
                    end
                    else
                    begin
                        PSEL <= {`ROSSOC_PERIPHERAL_COUNT{1'b0}};
                    end
                end
                Setup:
                begin
                    PENABLE <= 1'b1;
                    State <= Access;
                end
                Access:
                begin
                    if(PREADY)
                    begin
                        ReadDataReg <= PRDATA;
                        PSEL <= {`ROSSOC_PERIPHERAL_COUNT{1'b0}};
                        PENABLE <= 1'b0;
                        State <= Idle;
                    end
                end
                default: State <= Idle;
            endcase
        end
    end

endmodule

`default_nettype wire
