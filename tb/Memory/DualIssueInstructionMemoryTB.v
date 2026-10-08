//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

module DualIssueInstructionMemoryTB;

    reg clk,reset,Request;
    reg [31:0] ByteAddress;
    wire [31:0] Instruction,InstructionSecond;
    wire Ready,Error,ErrorSecond;
    integer Index;

    DualIssueInstructionMemory #(.Depth(16)) DUT
    (.clk(clk),.reset(reset),.Request(Request),
    .ByteAddress(ByteAddress),.Instruction(Instruction),
    .InstructionSecond(InstructionSecond),.Ready(Ready),
    .Error(Error),.ErrorSecond(ErrorSecond));

    always #5 clk=~clk;

    task CheckResponse;
        input [31:0] ExpectedFirst,ExpectedSecond;
        input ExpectedReady,ExpectedError,ExpectedSecondError;
        begin
            #1;
            if(Instruction!==ExpectedFirst ||
               InstructionSecond!==ExpectedSecond ||
               Ready!==ExpectedReady || Error!==ExpectedError ||
               ErrorSecond!==ExpectedSecondError)
            begin
                $display("FAIL: ROM first=%h second=%h ready=%b err=%b/%b",
                         Instruction,InstructionSecond,Ready,Error,ErrorSecond);
                $fatal(1);
            end
        end
    endtask

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        Request=1'b0;
        ByteAddress=32'b0;
        for(Index=0;Index<8;Index=Index+1)
        begin
            DUT.MemoryEven[Index]=32'h1000_0000+2*Index;
            DUT.MemoryOdd[Index]=32'h1000_0001+2*Index;
        end

        repeat(2) @(negedge clk);
        reset=1'b0;
        Request=1'b1;
        ByteAddress=32'd0;
        @(posedge clk);
        CheckResponse(32'h1000_0000,32'h1000_0001,1'b1,1'b0,1'b0);

        // A live stream prefetches two words beyond the current PC.
        @(posedge clk);
        CheckResponse(32'h1000_0002,32'h1000_0003,1'b1,1'b0,1'b0);

        @(negedge clk);
        Request=1'b0;
        @(posedge clk);
        #1;
        if(Ready!==1'b0) $fatal(1,"FAIL: cancelled ROM response");

        // Restart after an odd-word redirect: slot 1 is in the next pair.
        @(negedge clk);
        ByteAddress=32'd4;
        Request=1'b1;
        @(posedge clk);
        CheckResponse(32'h1000_0001,32'h1000_0002,1'b1,1'b0,1'b0);

        @(negedge clk);
        Request=1'b0;
        @(posedge clk);
        @(negedge clk);
        ByteAddress=32'd60;
        Request=1'b1;
        @(posedge clk);
        CheckResponse(32'h1000_000f,32'h0000_0013,1'b1,1'b0,1'b1);

        @(negedge clk);
        Request=1'b0;
        @(posedge clk);
        @(negedge clk);
        ByteAddress=32'd64;
        Request=1'b1;
        @(posedge clk);
        CheckResponse(32'h0000_0013,32'h0000_0013,1'b1,1'b1,1'b1);

        $display("PASS: DualIssueInstructionMemoryTB paired, odd redirect and bounds");
        $finish;
    end

endmodule
