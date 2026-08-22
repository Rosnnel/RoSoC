`timescale 1ns / 1ps
`default_nettype none

module MACPeripheral
(PCLK,PRESET,PSEL,PENABLE,PWRITE,PADDR,PWDATA,PSTRB,PRDATA,PREADY,
 PSLVERR,IRQ);

    input PCLK,PRESET,PSEL,PENABLE,PWRITE;
    input [31:0] PADDR,PWDATA;
    input [3:0] PSTRB;
    output [31:0] PRDATA;
    output PREADY,PSLVERR,IRQ;

    wire Aligned,ValidAddress,InternalSelect,InternalReady;
    wire Busy,RdWr,RespReady;
    wire [15:0] Address;
    wire [31:0] ReceivedData,ResponseData;

    assign Aligned = (PADDR[1:0] == 2'b00);
    assign ValidAddress = (PADDR[7:0] == 8'h00) ||
                          (PADDR[7:0] == 8'h04) ||
                          (PADDR[7:0] == 8'h08) ||
                          (PADDR[7:0] == 8'h0C) ||
                          (PADDR[7:0] == 8'h10) ||
                          (PADDR[7:0] == 8'h14);
    assign InternalSelect = PSEL && Aligned && ValidAddress;
    assign PREADY = InternalSelect ? InternalReady : (PSEL && PENABLE);
    assign PSLVERR = PSEL && PENABLE && (!Aligned || !ValidAddress);

    APBCompleter #(.AddrWidth(16)) APBInterface
    (.PCLK(PCLK),.reset(PRESET),.PSEL(InternalSelect),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR[15:0]),.PRDATA(PRDATA),
    .PREADY(InternalReady),.Address(Address),.ReceivedData(ReceivedData),
    .ResponseData(ResponseData),.Busy(Busy),.RdWr(RdWr));

    MACModule MACController
    (.clk(PCLK),.reset(PRESET),.RespReady(RespReady),.Address(Address),
    .ReceivedData(ReceivedData),.ResponseData(ResponseData),.Busy(Busy),
    .RdWr(RdWr),.IRQ(IRQ));

endmodule

`default_nettype wire
