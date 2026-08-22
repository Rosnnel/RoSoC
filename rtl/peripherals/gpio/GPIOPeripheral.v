`timescale 1ns / 1ps
`default_nettype none

// APB adapter for the native GPIO FSM.
module GPIOPeripheral #(parameter Width = 16)
(PCLK,PRESET,PSEL,PENABLE,PWRITE,PADDR,PWDATA,PSTRB,PRDATA,PREADY,
 PSLVERR,GPIO);

    inout [Width-1:0] GPIO;
    input PCLK,PRESET,PSEL,PENABLE,PWRITE;
    input [31:0] PADDR,PWDATA;
    input [3:0] PSTRB;
    output [31:0] PRDATA;
    output PREADY,PSLVERR;

    wire Aligned,ValidAddress,WritableAddress,InternalSelect;
    wire InternalReady,Busy,RdWr,RespReady;
    wire [15:0] Address;
    wire [31:0] ReceivedData,ResponseData;

    assign Aligned = (PADDR[1:0] == 2'b00);
    assign ValidAddress = (PADDR[7:0] == 8'h00) ||
                          (PADDR[7:0] == 8'h04) ||
                          (PADDR[7:0] == 8'h08);
    assign WritableAddress = (PADDR[7:0] == 8'h00) ||
                             (PADDR[7:0] == 8'h04);
    assign InternalSelect = PSEL && Aligned && ValidAddress &&
                            (!PWRITE || WritableAddress);
    assign PREADY = InternalSelect ? InternalReady : (PSEL && PENABLE);
    assign PSLVERR = PSEL && PENABLE &&
                     (!Aligned || !ValidAddress ||
                     (PWRITE && !WritableAddress));

    APBCompleter #(.AddrWidth(16)) APBInterface
    (.PCLK(PCLK),.reset(PRESET),.PSEL(InternalSelect),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR[15:0]),.PRDATA(PRDATA),
    .PREADY(InternalReady),.Address(Address),.ReceivedData(ReceivedData),
    .ResponseData(ResponseData),.Busy(Busy),.RdWr(RdWr));

    GPIOModule #(.Width(Width),.DIRADDR(16'h0100),
                 .DATADDR(16'h0104),.INADDR(16'h0108)) GPIOController
    (.clk(PCLK),.reset(PRESET),.RespReady(RespReady),.Address(Address),
    .ReceivedData(ReceivedData),.ResponseData(ResponseData),.Busy(Busy),
    .RdWr(RdWr),.GPIOINOUT(GPIO));

endmodule

`default_nettype wire
