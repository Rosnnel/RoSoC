`timescale 1ns / 1ps
`default_nettype none

module SPIPeripheral
(PCLK,PRESET,PSEL,PENABLE,PWRITE,PADDR,PWDATA,PSTRB,PRDATA,PREADY,
 PSLVERR,MISO,MOSI,SCLK,CSN,IRQ);

    input PCLK,PRESET,PSEL,PENABLE,PWRITE,MISO;
    input [31:0] PADDR,PWDATA;
    input [3:0] PSTRB;
    output [31:0] PRDATA;
    output PREADY,PSLVERR,MOSI,SCLK,CSN,IRQ;

    wire Aligned,ValidAddress,WritableAddress,InternalSelect,TXCollision;
    wire InternalReady,Busy,RdWr,RespReady,SPIBusy;
    wire [15:0] Address;
    wire [31:0] ReceivedData,ResponseData;

    assign Aligned = (PADDR[1:0] == 2'b00);
    assign ValidAddress = (PADDR[7:0] == 8'h00) ||
                          (PADDR[7:0] == 8'h04) ||
                          (PADDR[7:0] == 8'h08) ||
                          (PADDR[7:0] == 8'h0C) ||
                          (PADDR[7:0] == 8'h10);
    assign WritableAddress = (PADDR[7:0] == 8'h00) ||
                             (PADDR[7:0] == 8'h04) ||
                             (PADDR[7:0] == 8'h08) ||
                             (PADDR[7:0] == 8'h10);
    assign TXCollision = PWRITE && (PADDR[7:0] == 8'h08) &&
                         SPIBusy && !Busy;
    assign InternalSelect = PSEL && Aligned && ValidAddress &&
                            (!PWRITE || WritableAddress) && !TXCollision;
    assign PREADY = InternalSelect ? InternalReady : (PSEL && PENABLE);
    assign PSLVERR = PSEL && PENABLE &&
        (!Aligned || !ValidAddress || (PWRITE && !WritableAddress) ||
         TXCollision);

    APBCompleter #(.AddrWidth(16)) APBInterface
    (.PCLK(PCLK),.reset(PRESET),.PSEL(InternalSelect),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR[15:0]),.PRDATA(PRDATA),
    .PREADY(InternalReady),.Address(Address),.ReceivedData(ReceivedData),
    .ResponseData(ResponseData),.Busy(Busy),.RdWr(RdWr));

    SPIModule SPIController
    (.clk(PCLK),.reset(PRESET),.RespReady(RespReady),.Address(Address),
    .ReceivedData(ReceivedData),.ResponseData(ResponseData),.Busy(Busy),
    .RdWr(RdWr),.MISO(MISO),.MOSI(MOSI),.SCLK(SCLK),.CSN(CSN),
    .IRQ(IRQ),.SPIBusy(SPIBusy));

endmodule

`default_nettype wire
