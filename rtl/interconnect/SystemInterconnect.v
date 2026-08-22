`timescale 1ns / 1ps
`default_nettype none
`include "ROSSoCMemoryMap.vh"

module SystemInterconnect #(
    parameter DataMemoryDepth = 4096,
    parameter DataMemoryFile = ""
)(
    clk,
    reset,
    Request,
    Write,
    Address,
    WriteData,
    ByteEnable,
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

    input clk, reset, Request, Write;
    input [31:0] Address, WriteData;
    input [3:0] ByteEnable;
    output reg [31:0] ReadData;
    output reg Ready, Error;

    output [`ROSSOC_PERIPHERAL_COUNT-1:0] PSEL;
    output PENABLE, PWRITE;
    output [31:0] PADDR, PWDATA;
    output [3:0] PSTRB;
    input [31:0] PRDATA;
    input PREADY, PSLVERR;

    wire SelectDataMemory, AddressMapped;
    wire [`ROSSOC_PERIPHERAL_COUNT-1:0] PeripheralSelect;

    AddressDecoder #(.DataMemoryDepth(DataMemoryDepth)) AddressDecoder
    (.Address(Address), .SelectDataMemory(SelectDataMemory),
    .PeripheralSelect(PeripheralSelect), .AddressMapped(AddressMapped));

    wire [31:0] MemoryReadData;
    wire MemoryReady, MemoryError;

    DataMemory #(.Depth(DataMemoryDepth), .BaseAddress(`ROSSOC_DATA_BASE),
                 .DataFile(DataMemoryFile)) DataMemory
    (.clk(clk), .reset(reset), .Request(Request && SelectDataMemory),
    .Write(Write), .ByteAddress(Address), .WriteData(WriteData),
    .ByteEnable(ByteEnable), .ReadData(MemoryReadData),
    .Ready(MemoryReady), .Error(MemoryError));

    wire [31:0] APBReadData;
    wire APBReady, APBError;

    NativeToAPBBridge NativeToAPBBridge
    (.PCLK(clk), .reset(reset),
    .Request(Request && (|PeripheralSelect)), .Write(Write),
    .Address(Address), .WriteData(WriteData), .ByteEnable(ByteEnable),
    .PeripheralSelect(PeripheralSelect), .ReadData(APBReadData),
    .Ready(APBReady), .Error(APBError), .PSEL(PSEL), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR));

    always@(*)
    begin
        ReadData = 32'b0;
        Ready = 1'b0;
        Error = 1'b0;

        if(SelectDataMemory)
        begin
            ReadData = MemoryReadData;
            Ready = MemoryReady;
            Error = MemoryError;
        end
        else if(|PeripheralSelect)
        begin
            ReadData = APBReadData;
            Ready = APBReady;
            Error = APBError;
        end
        else if(Request && !AddressMapped)
        begin
            Ready = 1'b1;
            Error = 1'b1;
        end
    end

endmodule

`default_nettype wire
