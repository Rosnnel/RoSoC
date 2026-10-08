//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

module RAMmemByteEnableTB;

    reg clk,reset,Request,Write;
    reg [31:0] Address,WriteData;
    reg [3:0] ByteEnable;
    wire [31:0] ReadData;
    wire Ready,Error;
    integer Checks;

    RAMmem #(.Depth(1024),.Width(32)) DUT
    (.clk(clk),.reset(reset),.Request(Request),.Write(Write),
    .Address(Address),.WriteData(WriteData),.ByteEnable(ByteEnable),
    .ReadData(ReadData),.Ready(Ready),.Error(Error));

    initial clk=1'b0;
    always #5 clk=~clk;

    task MemoryAccess;
        input AccessWrite;
        input [31:0] AccessAddress;
        input [31:0] AccessWriteData;
        input [3:0] AccessByteEnable;
        input [31:0] ExpectedReadData;
        input ExpectedError;
        begin
            @(negedge clk);
            Request=1'b1;
            Write=AccessWrite;
            Address=AccessAddress;
            WriteData=AccessWriteData;
            ByteEnable=AccessByteEnable;

            @(posedge clk);
            #1;
            if(Ready!==1'b1 || Error!==ExpectedError)
            begin
                $display("FAIL: response Ready=%b Error=%b at address %08x",
                         Ready,Error,AccessAddress);
                $fatal(1);
            end
            if(!AccessWrite && !ExpectedError && ReadData!==ExpectedReadData)
            begin
                $display("FAIL: ReadData=%08x expected=%08x at address %08x",
                         ReadData,ExpectedReadData,AccessAddress);
                $fatal(1);
            end
            Checks=Checks+1;

            @(negedge clk);
            Request=1'b0;
            Write=1'b0;
            ByteEnable=4'b0000;
            @(posedge clk);
            #1;
            if(Ready!==1'b0 || Error!==1'b0)
            begin
                $display("FAIL: response did not clear after Request");
                $fatal(1);
            end
        end
    endtask

    initial
    begin
        reset=1'b1;
        Request=1'b0;
        Write=1'b0;
        Address=32'b0;
        WriteData=32'b0;
        ByteEnable=4'b0;
        Checks=0;

        repeat(2) @(posedge clk);
        @(negedge clk);
        reset=1'b0;

        MemoryAccess(1'b1,32'h00000000,32'h11223344,4'b1111,32'b0,1'b0);
        MemoryAccess(1'b0,32'h00000000,32'b0,4'b0000,32'h11223344,1'b0);

        MemoryAccess(1'b1,32'h00000000,32'h000000AA,4'b0001,32'b0,1'b0);
        MemoryAccess(1'b1,32'h00000000,32'h0000BB00,4'b0010,32'b0,1'b0);
        MemoryAccess(1'b1,32'h00000000,32'h00CC0000,4'b0100,32'b0,1'b0);
        MemoryAccess(1'b1,32'h00000000,32'hDD000000,4'b1000,32'b0,1'b0);
        MemoryAccess(1'b0,32'h00000000,32'b0,4'b0000,32'hDDCCBBAA,1'b0);

        MemoryAccess(1'b1,32'h00000000,32'h0000BEEF,4'b0011,32'b0,1'b0);
        MemoryAccess(1'b1,32'h00000000,32'hCAFE0000,4'b1100,32'b0,1'b0);
        MemoryAccess(1'b0,32'h00000000,32'b0,4'b0000,32'hCAFEBEEF,1'b0);

        MemoryAccess(1'b1,32'h00000001,32'hFFFFFFFF,4'b1111,32'b0,1'b1);
        MemoryAccess(1'b0,32'h00000000,32'b0,4'b0000,32'hCAFEBEEF,1'b0);
        MemoryAccess(1'b0,32'h00001000,32'b0,4'b0000,32'b0,1'b1);

        $display("PASS: RAMmemByteEnableTB (%0d checks)",Checks);
        $finish;
    end

endmodule

