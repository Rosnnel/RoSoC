//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

// This is a full-SoC acceptance test, not a core-only microbenchmark.
module RoSoC_V7_DualIssueTB;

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

    integer Index,Cycle,PairCount,RetiredCount,ObservedIndex;
    reg ForbiddenCommit;

    RoSoC_V7 #(.SysClk(50000000),.InstructionDepth(256),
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

    task WriteInstruction;
        input integer WordIndex;
        input [31:0] Value;
        begin
            if(WordIndex[0])
                DUT.InstructionMemory.MemoryOdd[WordIndex/2]=Value;
            else
                DUT.InstructionMemory.MemoryEven[WordIndex/2]=Value;
        end
    endtask

    always #10 clk=~clk;

    function [31:0] EncodeI;
        input [11:0] Immediate;
        input [4:0] RS1;
        input [2:0] Funct3;
        input [4:0] RD;
        input [6:0] OpCode;
        begin
            EncodeI={Immediate,RS1,Funct3,RD,OpCode};
        end
    endfunction

    function [31:0] EncodeR;
        input [6:0] Funct7;
        input [4:0] RS2,RS1;
        input [2:0] Funct3;
        input [4:0] RD;
        begin
            EncodeR={Funct7,RS2,RS1,Funct3,RD,7'b0110011};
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

    function [31:0] EncodeB;
        input [12:0] Offset;
        input [4:0] RS2,RS1;
        begin
            EncodeB={Offset[12],Offset[10:5],RS2,RS1,3'b001,
                     Offset[4:1],Offset[11],7'b1100011};
        end
    endfunction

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

    function [31:0] ExpectedPC;
        input integer Position;
        begin
            case(Position)
                0: ExpectedPC=32'd0;
                1: ExpectedPC=32'd4;
                2: ExpectedPC=32'd8;
                3: ExpectedPC=32'd12;
                4: ExpectedPC=32'd16;
                5: ExpectedPC=32'd20;
                6: ExpectedPC=32'd24;
                7: ExpectedPC=32'd28;
                8: ExpectedPC=32'd32;
                9: ExpectedPC=32'd36;
                10: ExpectedPC=32'd40;
                11: ExpectedPC=32'd44;
                12: ExpectedPC=32'd48;
                13: ExpectedPC=32'd52;
                14: ExpectedPC=32'd60;
                default: ExpectedPC=32'hFFFF_FFFF;
            endcase
        end
    endfunction

    always@(posedge clk)
    begin
        if(reset)
        begin
            PairCount<=0;
            RetiredCount<=0;
            ObservedIndex=0;
            ForbiddenCommit<=1'b0;
        end
        else
        begin
            if(CommitValidSecond && !CommitValid)
                $fatal(1,"FAIL: slot 1 retired without older slot 0");
            if(CommitValid)
            begin
                RetiredCount<=RetiredCount+1+CommitValidSecond;
                if(ObservedIndex<15 && CommitPC!==ExpectedPC(ObservedIndex))
                    $fatal(1,"FAIL: commit PC[%0d]=%08x expected=%08x",
                           ObservedIndex,CommitPC,ExpectedPC(ObservedIndex));
                ObservedIndex=ObservedIndex+1;
                if(CommitPC==32'd56)
                    ForbiddenCommit<=1'b1;
            end
            if(CommitValidSecond)
            begin
                PairCount<=PairCount+1;
                if(CommitPCSecond!=CommitPC+32'd4)
                    $fatal(1,"FAIL: pair PCs are not ordered");
                if(ObservedIndex<15 &&
                   CommitPCSecond!==ExpectedPC(ObservedIndex))
                    $fatal(1,"FAIL: second commit PC[%0d]=%08x expected=%08x",
                           ObservedIndex,CommitPCSecond,ExpectedPC(ObservedIndex));
                ObservedIndex=ObservedIndex+1;
                if(CommitPCSecond==32'd56)
                    ForbiddenCommit<=1'b1;
            end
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
        PairCount=0;
        RetiredCount=0;
        ObservedIndex=0;
        ForbiddenCommit=1'b0;

        for(Index=0;Index<256;Index=Index+1)
            WriteInstruction(Index,32'h0000_0013);

        WriteInstruction(0,EncodeI(12'd3,5'd0,3'b000,5'd1,7'b0010011));
        WriteInstruction(1,EncodeI(12'd5,5'd0,3'b000,5'd2,7'b0010011));
        WriteInstruction(2,EncodeR(7'b0,5'd2,5'd1,3'b000,5'd3));
        WriteInstruction(3,EncodeI(12'd7,5'd0,3'b000,5'd4,7'b0010011));
        WriteInstruction(4,EncodeR(7'b0,5'd4,5'd3,3'b000,5'd5));
        WriteInstruction(5,EncodeI(12'd1,5'd5,3'b000,5'd6,7'b0010011));
        WriteInstruction(6,EncodeS(12'd0,5'd6,5'd0));
        WriteInstruction(7,EncodeI(12'd0,5'd0,3'b010,5'd7,7'b0000011));
        WriteInstruction(8,EncodeI(12'd1,5'd7,3'b000,5'd8,7'b0010011));
        WriteInstruction(9,EncodeI(12'd2,5'd0,3'b000,5'd9,7'b0010011));
        WriteInstruction(10,EncodeI(12'd11,5'd0,3'b000,5'd11,7'b0010011));
        WriteInstruction(11,EncodeI(12'd22,5'd0,3'b000,5'd11,7'b0010011));
        WriteInstruction(12,EncodeI(12'd1,5'd11,3'b000,5'd12,7'b0010011));
        WriteInstruction(13,EncodeB(13'd8,5'd0,5'd8));
        WriteInstruction(14,EncodeI(12'd99,5'd0,3'b000,5'd10,7'b0010011));
        WriteInstruction(15,EncodeS(12'd4,5'd8,5'd0));
        WriteInstruction(16,32'h0000_006F);

        repeat(5) @(posedge clk);
        @(negedge clk);
        reset=1'b0;

        begin: WaitForStore
            for(Cycle=0;Cycle<800;Cycle=Cycle+1)
            begin
                @(negedge clk);
                if(RAMWord(1)==32'd17)
                    disable WaitForStore;
            end
        end

        repeat(10) @(negedge clk);
        if(TrapValid)
            $fatal(1,"FAIL: unexpected trap cause=%0d PC=%08x",TrapCause,TrapPC);
        if(RAMWord(0)!=32'd16 || RAMWord(1)!=32'd17)
            $fatal(1,"FAIL: wrong RAM results %08x %08x",RAMWord(0),RAMWord(1));
        if(ForbiddenCommit)
            $fatal(1,"FAIL: wrong-path instruction retired");
        if(DUT.CORE.RegisterFile.Registers[11]!=32'd22 ||
           DUT.CORE.RegisterFile.Registers[12]!=32'd23)
            $fatal(1,"FAIL: WAW serialization or forwarding mismatch");
        if(PairCount<2)
            $fatal(1,"FAIL: no useful dual retirement observed");
        if(RetiredCount<15)
            $fatal(1,"FAIL: missing architectural instructions");

        $display("DUAL_ISSUE_CSV,%0d,%0d",PairCount,RetiredCount);
        $display("PASS: RoSoC_V7_DualIssueTB completed on the full SoC");
        $finish;
    end

endmodule
