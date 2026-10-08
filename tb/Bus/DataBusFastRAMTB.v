//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

module DataBusFastRAMTB;

    reg clk,reset,Request,Write;
    reg [31:0] Address,WriteData;
    reg [3:0] ByteEnable;
    wire [31:0] ReadData,RAMAddress,RAMWriteData;
    wire [3:0] RAMByteEnable;
    wire Ready,Error,RAMRequest,RAMWrite;
    wire [31:0] RAMReadData;
    wire RAMReady,RAMError;
    wire APBStart,APBRd,APBWr;
    wire [15:0] APBAddress;
    wire [3:0] APBSel,APBStrb;
    wire [31:0] APBWriteData;
    integer Launches;

    DataBusController DataBusController
    (.clk(clk),.reset(reset),.Request(Request),.Write(Write),
    .Address(Address),.WriteData(WriteData),.ByteEnable(ByteEnable),
    .ReadData(ReadData),.Ready(Ready),.Error(Error),
    .RAMRequest(RAMRequest),.RAMWrite(RAMWrite),.RAMAddress(RAMAddress),
    .RAMWriteData(RAMWriteData),.RAMByteEnable(RAMByteEnable),
    .RAMReadData(RAMReadData),.RAMReady(RAMReady),.RAMError(RAMError),
    .APBStart(APBStart),.APBRd(APBRd),.APBWr(APBWr),
    .APBAddress(APBAddress),.APBSel(APBSel),
    .APBWriteData(APBWriteData),.APBStrb(APBStrb),
    .APBBusy(1'b0),.APBDone(1'b0),.APBError(1'b0),
    .APBDataReceived(32'b0));

    RAMmem #(.Depth(16),.Width(32)) RAMmem
    (.clk(clk),.reset(reset),.Request(RAMRequest),.Write(RAMWrite),
    .Address(RAMAddress),.WriteData(RAMWriteData),
    .ByteEnable(RAMByteEnable),.ReadData(RAMReadData),
    .Ready(RAMReady),.Error(RAMError));

    always #5 clk=~clk;

    always@(posedge clk)
    begin
        if(reset) Launches<=0;
        else if(RAMRequest) Launches<=Launches+1;
    end

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        Request=1'b0;
        Write=1'b0;
        Address=32'b0;
        WriteData=32'b0;
        ByteEnable=4'b1111;
        Launches=0;
        repeat(3) @(posedge clk);
        @(negedge clk) reset=1'b0;

        Request=1'b1;
        Write=1'b1;
        Address=32'd4;
        WriteData=32'h1234_5678;
        #1;
        if(!RAMRequest || !RAMWrite || RAMAddress!==32'd4 ||
           RAMWriteData!==32'h1234_5678 || Ready)
            $fatal(1,"FAIL: RAM was not launched directly from Idle");
        @(posedge clk);
        #1;
        if(!Ready || Error || RAMRequest || Launches!=1)
            $fatal(1,"FAIL: RAM response not ready in next cycle");
        @(negedge clk) Request=1'b0;
        @(posedge clk);
        @(negedge clk);

        Request=1'b1;
        Write=1'b0;
        Address=32'd4;
        #1;
        if(!RAMRequest || Ready)
            $fatal(1,"FAIL: RAM read did not launch directly");
        @(posedge clk);
        #1;
        if(!Ready || Error || ReadData!==32'h1234_5678 ||
           RAMRequest || Launches!=2)
            $fatal(1,"FAIL: RAM read response or single launch");
        $display("PASS: DataBusFastRAMTB one-cycle synchronous RAM response");
        $finish;
    end

endmodule
