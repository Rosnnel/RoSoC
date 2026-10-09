//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

module RAMStoreQueueBypassTB;

    reg clk,reset,CoreRequest,CoreWrite,BusReady,BusError;
    reg [31:0] CoreAddress,CoreWriteData,BusReadData;
    reg [3:0] CoreByteEnable;
    wire [31:0] CoreReadData,BusAddress,BusWriteData;
    wire [3:0] BusByteEnable;
    wire CoreReady,CoreError,BusRequest,BusWrite,Empty,Full,DrainError;
    wire [2:0] Count;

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
            if(!CoreReady) $fatal(1,"FAIL: store was not accepted");
            @(posedge clk);
            #1 CoreRequest=1'b0;
        end
    endtask

    task ResetCase;
        begin
            @(negedge clk) reset=1'b1;
            CoreRequest=1'b0;
            BusReady=1'b0;
            repeat(2) @(posedge clk);
            @(negedge clk) reset=1'b0;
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
        BusReadData=32'hAABB_CCDD;
        BusReady=1'b0;
        BusError=1'b0;
        repeat(3) @(posedge clk);
        @(negedge clk) reset=1'b0;

        // Timing probe: a fully covered read now waits for the registered
        // overlay and RAM response, even though every byte comes from stores.
        SendStore(32'd0,32'h1122_3344,4'b1111);
        @(negedge clk);
        CoreRequest=1'b1;
        CoreWrite=1'b0;
        CoreAddress=32'd0;
        CoreByteEnable=4'b1111;
        #1;
        if(CoreReady || !BusRequest || BusWrite || BusAddress!==32'd0)
            $fatal(1,"FAIL: covered load did not launch RAM read");
        @(posedge clk);
        #1;
        @(negedge clk);
        BusReady=1'b1;
        #1;
        if(!CoreReady || CoreError || CoreReadData!==32'h1122_3344)
            $fatal(1,"FAIL: full store-to-load forwarding");
        @(posedge clk);
        #1 CoreRequest=1'b0;
        BusReady=1'b0;

        // A younger byte store must override the older full-word store.
        ResetCase();
        SendStore(32'd4,32'h0102_0304,4'b1111);
        SendStore(32'd0,32'h1122_3344,4'b1111);
        SendStore(32'd0,32'h0000_AA00,4'b0010);
        @(negedge clk);
        CoreRequest=1'b1;
        CoreWrite=1'b0;
        CoreAddress=32'd0;
        CoreByteEnable=4'b1111;
        BusReady=1'b1;
        #1;
        if(CoreReady || !BusRequest || !BusWrite || BusAddress!==32'd4)
            $fatal(1,"FAIL: oldest store did not drain before covered load");
        @(posedge clk);
        #1 BusReady=1'b0;
        @(negedge clk);
        #1;
        if(CoreReady || !BusRequest || BusWrite || BusAddress!==32'd0)
            $fatal(1,"FAIL: covered load did not bypass queued stores");
        @(posedge clk);
        #1;
        @(negedge clk);
        BusReady=1'b1;
        #1;
        if(!CoreReady || CoreError || CoreReadData!==32'h1122_AA44)
            $fatal(1,"FAIL: youngest queued store did not win per byte");
        @(posedge clk);
        #1 CoreRequest=1'b0;
        BusReady=1'b0;

        // A partial match must read RAM ahead of the queued store and merge.
        ResetCase();
        SendStore(32'd4,32'h0102_0304,4'b1111);
        SendStore(32'd0,32'h0000_0066,4'b0001);
        @(negedge clk);
        CoreRequest=1'b1;
        CoreWrite=1'b0;
        CoreAddress=32'd0;
        CoreByteEnable=4'b1111;
        BusReady=1'b1;
        #1;
        if(CoreReady || !BusWrite || BusAddress!==32'd4)
            $fatal(1,"FAIL: active older store was not respected");
        @(posedge clk);
        #1 BusReady=1'b0;
        @(negedge clk);
        #1;
        if(Count!=3'd1 || !BusRequest || BusWrite || BusAddress!==32'd0)
            $fatal(1,"FAIL: load did not bypass queued byte store");
        @(posedge clk);
        #1;
        BusReadData=32'hAABB_CCDD;
        BusReady=1'b1;
        #1;
        if(!CoreReady || CoreError || CoreReadData!==32'hAABB_CC66 ||
           Count!=3'd1)
            $fatal(1,"FAIL: partial store-to-load merge");
        @(posedge clk);
        #1 CoreRequest=1'b0;

        // A disjoint load also goes first; no store bytes replace RAM data.
        ResetCase();
        SendStore(32'd4,32'h1234_5678,4'b1111);
        SendStore(32'd0,32'hDEAD_BEEF,4'b1111);
        @(negedge clk);
        CoreRequest=1'b1;
        CoreWrite=1'b0;
        CoreAddress=32'd8;
        CoreByteEnable=4'b1111;
        BusReady=1'b1;
        @(posedge clk);
        #1 BusReady=1'b0;
        @(negedge clk);
        #1;
        if(Count!=3'd1 || !BusRequest || BusWrite || BusAddress!==32'd8)
            $fatal(1,"FAIL: disjoint load could not bypass store queue");
        @(posedge clk);
        #1 BusReadData=32'hCAFE_BABE;
        BusReady=1'b1;
        #1;
        if(!CoreReady || CoreReadData!==32'hCAFE_BABE || Count!=3'd1)
            $fatal(1,"FAIL: disjoint load response");

        // Force head/tail to wrap. Every byte must still come from the
        // youngest matching store, irrespective of its physical FIFO slot.
        ResetCase();
        SendStore(32'd0,32'h1122_3344,4'b1111);
        SendStore(32'd4,32'h0102_0304,4'b1111);
        SendStore(32'd0,32'h0000_AA00,4'b0010);
        @(negedge clk) BusReady=1'b1;
        @(posedge clk);
        #1 BusReady=1'b0;
        SendStore(32'd0,32'h00BB_0000,4'b0100);
        SendStore(32'd0,32'h0000_00CC,4'b0001);
        @(negedge clk);
        CoreRequest=1'b1;
        CoreWrite=1'b0;
        CoreAddress=32'd0;
        CoreByteEnable=4'b1111;
        BusReady=1'b1;
        @(posedge clk);
        #1 BusReady=1'b0;
        @(negedge clk);
        #1;
        if(Count!=3'd3 || !BusRequest || BusWrite)
            $fatal(1,"FAIL: wrapped load did not bypass older store");
        @(posedge clk);
        #1 BusReadData=32'hFFEE_DDCC;
        BusReady=1'b1;
        #1;
        if(!CoreReady || CoreError || CoreReadData!==32'hFFBB_AACC)
            $fatal(1,"FAIL: wrapped youngest-store byte priority");

        $display("PASS: RAMStoreQueueBypassTB full/partial/disjoint loads; wrapped priority");
        $finish;
    end

endmodule
