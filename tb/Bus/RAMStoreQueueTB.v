//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

module RAMStoreQueueTB;

    reg clk,reset,CoreRequest,CoreWrite,BusReady,BusError,AllowDrain;
    reg [31:0] CoreAddress,CoreWriteData,BusReadData;
    reg [3:0] CoreByteEnable;
    wire [31:0] CoreReadData,BusAddress,BusWriteData;
    wire [3:0] BusByteEnable;
    wire CoreReady,CoreError,BusRequest,BusWrite,Empty,Full,DrainError;
    wire [2:0] Count;
    integer Drained,WaitCycles,Index;

    RAMStoreQueue #(.Depth(4),.DataDepth(16)) DUT
    (.clk(clk),.reset(reset),.CoreRequest(CoreRequest),
    .CoreWrite(CoreWrite),.CoreAddress(CoreAddress),
    .CoreWriteData(CoreWriteData),.CoreByteEnable(CoreByteEnable),
    .CoreReadData(CoreReadData),.CoreReady(CoreReady),
    .CoreError(CoreError),.BusRequest(BusRequest),
    .BusWrite(BusWrite),.BusAddress(BusAddress),
    .BusWriteData(BusWriteData),.BusByteEnable(BusByteEnable),
    .BusReadData(BusReadData),.BusReady(BusReady),
    .BusError(BusError),.Empty(Empty),.Full(Full),
    .Count(Count),.DrainError(DrainError));

    always #5 clk=~clk;

    always@(negedge clk)
    begin
        if(reset) BusReady=1'b0;
        else BusReady=AllowDrain && BusRequest;
    end

    always@(posedge clk)
    begin
        if(!reset && DUT.Pop)
        begin
            if(!BusRequest || !BusWrite ||
               BusAddress!==(Drained*4) ||
               BusWriteData!==(Drained+10) ||
               BusByteEnable!==((Drained[0]) ? 4'b0001 : 4'b1111))
                $fatal(1,"FAIL: store physical order/data/strobes at %0d",
                       Drained);
            Drained=Drained+1;
        end
    end

    task SendStore;
        input [31:0] Address,Data;
        input [3:0] Strobes;
        begin
            @(negedge clk);
            CoreRequest=1'b1;
            CoreWrite=1'b1;
            CoreAddress=Address;
            CoreWriteData=Data;
            CoreByteEnable=Strobes;
            #1;
            if(!CoreReady || CoreError)
                $fatal(1,"FAIL: valid store was not accepted");
            @(posedge clk);
            #1 CoreRequest=1'b0;
        end
    endtask

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        CoreRequest=1'b0;
        CoreWrite=1'b0;
        CoreAddress=32'b0;
        CoreWriteData=32'b0;
        CoreByteEnable=4'b0;
        BusReadData=32'hA5A5_1234;
        BusReady=1'b0;
        BusError=1'b0;
        AllowDrain=1'b0;
        Drained=0;

        repeat(3) @(posedge clk);
        @(negedge clk) reset=1'b0;
        for(Index=0;Index<4;Index=Index+1)
            SendStore(Index*4,Index+10,Index[0] ? 4'b0001 : 4'b1111);
        if(!Full || Count!=3'd4 || Drained!=0)
            $fatal(1,"FAIL: FIFO did not hold four stores");

        @(negedge clk);
        CoreRequest=1'b1;
        CoreWrite=1'b1;
        CoreAddress=32'd16;
        CoreWriteData=32'd14;
        CoreByteEnable=4'b1111;
        #1;
        if(CoreReady) $fatal(1,"FAIL: FIFO full did not stall fifth store");
        AllowDrain=1'b1;
        for(WaitCycles=0;WaitCycles<20 && !CoreReady;WaitCycles=WaitCycles+1)
            @(negedge clk);
        if(!CoreReady) $fatal(1,"FAIL: FIFO never accepted fifth store");
        @(posedge clk);
        #1 CoreRequest=1'b0;
        if(Drained==0) $fatal(1,"FAIL: no store drained while core waited");

        @(negedge clk);
        CoreRequest=1'b1;
        CoreWrite=1'b0;
        CoreAddress=32'd28;
        if(CoreReady)
            $fatal(1,"FAIL: disjoint load returned before RAM response");
        for(WaitCycles=0;WaitCycles<40 && !CoreReady;WaitCycles=WaitCycles+1)
            @(negedge clk);
        if(!CoreReady || CoreReadData!==32'hA5A5_1234 ||
           Drained>=5 || Empty)
            $fatal(1,"FAIL: disjoint load did not bypass pending stores");
        @(posedge clk);
        #1 CoreRequest=1'b0;

        @(negedge clk);
        CoreRequest=1'b1;
        CoreWrite=1'b1;
        CoreAddress=32'h0001_0040;
        CoreWriteData=32'h0000_00A5;
        CoreByteEnable=4'b0001;
        for(WaitCycles=0;WaitCycles<10 && !CoreReady;WaitCycles=WaitCycles+1)
            @(negedge clk);
        if(!CoreReady || BusAddress!==32'h0001_0040 || !BusWrite ||
           !Empty || Drained!=5)
            $fatal(1,"FAIL: APB access was buffered or reordered");
        @(posedge clk);
        #1 CoreRequest=1'b0;

        AllowDrain=1'b0;
        SendStore(32'd20,32'd15,4'b0001);
        if(Empty) $fatal(1,"FAIL: reset case did not queue a store");
        @(negedge clk) reset=1'b1;
        #1;
        if(!Empty || BusRequest || DrainError)
            $fatal(1,"FAIL: reset did not cancel pending stores");

        $display("PASS: RAMStoreQueueTB full/ordering/load/APB/reset");
        $finish;
    end

endmodule
