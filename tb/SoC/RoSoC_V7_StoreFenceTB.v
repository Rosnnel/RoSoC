//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

module RoSoC_V7_StoreFenceTB;

    reg clk,reset,UART0RX,UART1RX,DOUT,SPIMISO;
    reg [15:0] GPIOInput;
    wire [15:0] GPIOOutput,GPIODirection;
    wire UART0TX,UART1TX,CS_n,SCLK,DIN;
    wire [5:0] PWMOut;
    tri SPIMOSI;
    wire SPICS,SPISCLK,TrapValid,CommitValid,CommitValidSecond;
    wire [31:0] TrapCause,TrapPC,TrapValue;
    wire [31:0] CommitPC,CommitInstruction;
    wire [31:0] CommitPCSecond,CommitInstructionSecond;
    integer Index,Cycle,StoreCommits;
    reg FenceWaitSeen,FenceCommitted;

    RoSoC_V7 #(.SysClk(50000000),.InstructionDepth(128),
    .DataDepth(1024)) DUT
    (.clk(clk),.reset(reset),.GPIOInput(GPIOInput),
    .GPIOOutput(GPIOOutput),.GPIODirection(GPIODirection),
    .UART0RX(UART0RX),.UART0TX(UART0TX),.UART1RX(UART1RX),
    .UART1TX(UART1TX),.DOUT(DOUT),.CS_n(CS_n),.SCLK(SCLK),.DIN(DIN),
    .PWMOut(PWMOut),.SPIMISO(SPIMISO),.SPIMOSI(SPIMOSI),
    .SPICS(SPICS),.SPISCLK(SPISCLK),.TrapValid(TrapValid),
    .TrapCause(TrapCause),.TrapPC(TrapPC),.TrapValue(TrapValue),
    .CommitValid(CommitValid),.CommitPC(CommitPC),
    .CommitInstruction(CommitInstruction),
    .CommitValidSecond(CommitValidSecond),
    .CommitPCSecond(CommitPCSecond),
    .CommitInstructionSecond(CommitInstructionSecond));

    always #10 clk=~clk;

    function [31:0] EncodeI;
        input [11:0] Immediate;
        input [4:0] RS1,RD;
        begin
            EncodeI={Immediate,RS1,3'b000,RD,7'b0010011};
        end
    endfunction

    function [31:0] EncodeS;
        input [11:0] Immediate;
        input [4:0] RS2,RS1;
        begin
            EncodeS={Immediate[11:5],RS2,RS1,3'b010,
                     Immediate[4:0],7'b0100011};
        end
    endfunction

    task WriteInstruction;
        input integer WordIndex;
        input [31:0] Value;
        begin
            if(WordIndex[0]) DUT.InstructionMemory.MemoryOdd[WordIndex/2]=Value;
            else DUT.InstructionMemory.MemoryEven[WordIndex/2]=Value;
        end
    endtask

    function [31:0] RAMWord;
        input integer WordIndex;
        begin
            RAMWord={
                DUT.RAMmem.ByteBanks[3].DataMemoryByte.DataMemoryData[WordIndex],
                DUT.RAMmem.ByteBanks[2].DataMemoryByte.DataMemoryData[WordIndex],
                DUT.RAMmem.ByteBanks[1].DataMemoryByte.DataMemoryData[WordIndex],
                DUT.RAMmem.ByteBanks[0].DataMemoryByte.DataMemoryData[WordIndex]
            };
        end
    endfunction

    always@(posedge clk)
    begin
        if(reset)
        begin
            StoreCommits<=0;
            FenceWaitSeen<=1'b0;
            FenceCommitted<=1'b0;
        end
        else
        begin
            if(CommitValid && CommitInstruction[6:0]==7'b0100011)
                StoreCommits<=StoreCommits+1;
            if(DUT.CORE.EXMEMFence && !DUT.StoreQueueEmpty)
            begin
                FenceWaitSeen<=1'b1;
                if(CommitValid)
                    $fatal(1,"FAIL: FENCE retired while stores pending");
            end
            if(CommitValid && CommitPC==32'd32)
            begin
                FenceCommitted<=1'b1;
                if(CommitInstruction!==32'h0000_000F ||
                   !DUT.StoreQueueEmpty ||
                   RAMWord(0)!==32'd17 || RAMWord(1)!==32'd18 ||
                   RAMWord(2)!==32'd19 || RAMWord(3)!==32'd20)
                    $fatal(1,"FAIL: FENCE before older stores reached RAM");
            end
            if(CommitValid && CommitPC==32'd36 && !FenceCommitted)
                $fatal(1,"FAIL: younger instruction retired before FENCE");
        end
    end

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        UART0RX=1'b1;
        UART1RX=1'b1;
        DOUT=1'b0;
        SPIMISO=1'b0;
        GPIOInput=16'b0;
        StoreCommits=0;
        FenceWaitSeen=1'b0;
        FenceCommitted=1'b0;

        for(Index=0;Index<128;Index=Index+1)
            WriteInstruction(Index,32'h0000_0013);
        WriteInstruction(0,EncodeI(12'd17,5'd0,5'd2));
        WriteInstruction(1,EncodeS(12'd0,5'd2,5'd0));
        WriteInstruction(2,EncodeI(12'd1,5'd2,5'd2));
        WriteInstruction(3,EncodeS(12'd4,5'd2,5'd0));
        WriteInstruction(4,EncodeI(12'd1,5'd2,5'd2));
        WriteInstruction(5,EncodeS(12'd8,5'd2,5'd0));
        WriteInstruction(6,EncodeI(12'd1,5'd2,5'd2));
        WriteInstruction(7,EncodeS(12'd12,5'd2,5'd0));
        WriteInstruction(8,32'h0000_000F);
        WriteInstruction(9,EncodeI(12'd1,5'd0,5'd3));
        WriteInstruction(10,32'hFFFF_FFFF);

        repeat(5) @(posedge clk);
        @(negedge clk) reset=1'b0;
        begin: WaitForTrap
            for(Cycle=0;Cycle<500;Cycle=Cycle+1)
            begin
                @(negedge clk);
                if(TrapValid) disable WaitForTrap;
            end
        end

        if(!TrapValid || !FenceWaitSeen || !FenceCommitted ||
           !DUT.StoreQueueEmpty || StoreCommits!=4 ||
           TrapCause!==32'd2 || TrapPC!==32'd40)
            $fatal(1,"FAIL: FENCE test did not complete in order");
        $display("PASS: RoSoC_V7_StoreFenceTB FENCE waits for committed stores");
        $finish;
    end

endmodule
