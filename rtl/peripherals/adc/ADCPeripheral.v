`timescale 1ns / 1ps
`default_nettype none

module ADCPeripheral
(PCLK,PRESET,PSEL,PENABLE,PWRITE,PADDR,PWDATA,PSTRB,PRDATA,PREADY,
 PSLVERR,ADCDOUT,ADCDIN,ADCSCLK,ADCCSN,IRQ);

    input PCLK,PRESET,PSEL,PENABLE,PWRITE,ADCDOUT;
    input [31:0] PADDR,PWDATA;
    input [3:0] PSTRB;
    output [31:0] PRDATA;
    output PREADY,PSLVERR,ADCDIN,ADCSCLK,ADCCSN,IRQ;

    wire Aligned,ValidAddress,WritableAddress,InternalSelect,StartCollision;
    wire InternalReady,Busy,RdWr,RespReady,ADCBusy;
    wire [15:0] Address;
    wire [31:0] ReceivedData,ResponseData;

    assign Aligned = (PADDR[1:0] == 2'b00);
    assign ValidAddress = (PADDR[7:0] == 8'h00) ||
                          (PADDR[7:0] == 8'h04) ||
                          (PADDR[7:0] == 8'h08) ||
                          (PADDR[7:0] == 8'h0C);
    assign WritableAddress = (PADDR[7:0] == 8'h00) ||
                             (PADDR[7:0] == 8'h04) ||
                             (PADDR[7:0] == 8'h0C);
    assign StartCollision = PWRITE && (PADDR[7:0] == 8'h00) &&
                            PWDATA[0] && ADCBusy && !Busy;
    assign InternalSelect = PSEL && Aligned && ValidAddress &&
        (!PWRITE || WritableAddress) && !StartCollision;
    assign PREADY = InternalSelect ? InternalReady : (PSEL && PENABLE);
    assign PSLVERR = PSEL && PENABLE &&
        (!Aligned || !ValidAddress || (PWRITE && !WritableAddress) ||
         StartCollision);

    APBCompleter #(.AddrWidth(16)) APBInterface
    (.PCLK(PCLK),.reset(PRESET),.PSEL(InternalSelect),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR[15:0]),.PRDATA(PRDATA),
    .PREADY(InternalReady),.Address(Address),.ReceivedData(ReceivedData),
    .ResponseData(ResponseData),.Busy(Busy),.RdWr(RdWr));

    ADCModule ADCPeripheralController
    (.clk(PCLK),.reset(PRESET),.RespReady(RespReady),.Address(Address),
    .ReceivedData(ReceivedData),.ResponseData(ResponseData),.Busy(Busy),
    .RdWr(RdWr),.DOUT(ADCDOUT),.DIN(ADCDIN),.SCLK(ADCSCLK),.CS_n(ADCCSN),
    .IRQ(IRQ),.ADCBusy(ADCBusy));

endmodule

`default_nettype wire
