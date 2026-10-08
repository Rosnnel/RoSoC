//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

// Full-SoC proof: taken/not-taken branch in lane 1, wrong-path kill and
// a misaligned branch serialized to lane 0 for its precise exception.
module RoSoC_V7_SecondBranchTB;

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
    integer Index,Cycle;
    reg TakenPairSeen,UntakenPairSeen,MisalignedSerialized;

    RoSoC_V7 #(.SysClk(50000000),.InstructionDepth(64),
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

    function [31:0] EncodeI;
        input [11:0] Immediate;
        input [4:0] RS1,RD;
        begin
            EncodeI={Immediate,RS1,3'b000,RD,7'b0010011};
        end
    endfunction

    function [31:0] EncodeB;
        input [12:0] Immediate;
        input [4:0] RS1,RS2;
        input [2:0] Funct3;
        begin
            EncodeB={Immediate[12],Immediate[10:5],RS2,RS1,
                     Funct3,Immediate[4:1],Immediate[11],7'b1100011};
        end
    endfunction

    always #10 clk=~clk;

    always@(posedge clk)
    begin
        if(reset)
        begin
            TakenPairSeen<=1'b0;
            UntakenPairSeen<=1'b0;
            MisalignedSerialized<=1'b0;
        end
        else
        begin
            if(CommitValidSecond && !CommitValid)
                $fatal(1,"FAIL: lane 1 retired without lane 0");
            if(CommitValid && CommitValidSecond &&
               CommitPC==32'd0 && CommitPCSecond==32'd4)
                TakenPairSeen<=1'b1;
            if(CommitValid && CommitValidSecond &&
               CommitPC==32'd16 && CommitPCSecond==32'd20)
                UntakenPairSeen<=1'b1;
            if(DUT.CORE.IFIDValid && DUT.CORE.IFIDPC==32'd24 &&
               DUT.CORE.IFIDSecondAvailable && !DUT.CORE.PairIssue)
                MisalignedSerialized<=1'b1;
            if(CommitValid && (CommitPC==32'd8 || CommitPC==32'd12))
                $fatal(1,"FAIL: wrong-path instruction retired");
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
        TakenPairSeen=1'b0;
        UntakenPairSeen=1'b0;
        MisalignedSerialized=1'b0;

        for(Index=0;Index<64;Index=Index+1)
            WriteInstruction(Index,32'h0000_0013);
        WriteInstruction(0,EncodeI(12'd1,5'd0,5'd1));
        WriteInstruction(1,EncodeB(13'd12,5'd0,5'd0,3'b000));
        WriteInstruction(2,EncodeI(12'd99,5'd0,5'd4));
        WriteInstruction(3,EncodeI(12'd98,5'd0,5'd4));
        WriteInstruction(4,EncodeI(12'd3,5'd0,5'd2));
        WriteInstruction(5,EncodeB(13'd8,5'd0,5'd0,3'b001));
        WriteInstruction(6,EncodeI(12'd5,5'd0,5'd3));
        WriteInstruction(7,EncodeB(13'd2,5'd0,5'd0,3'b000));

        repeat(5) @(posedge clk);
        @(negedge clk);
        reset=1'b0;
        begin: WaitForTrap
            for(Cycle=0;Cycle<300;Cycle=Cycle+1)
            begin
                @(negedge clk);
                if(TrapValid)
                    disable WaitForTrap;
            end
        end

        if(!TrapValid || TrapCause!=32'd0 ||
           TrapPC!=32'd28 || TrapValue!=32'd30)
            $fatal(1,"FAIL: precise misaligned branch trap");
        if(!TakenPairSeen || !UntakenPairSeen || !MisalignedSerialized)
            $fatal(1,"FAIL: lane 1 branch coverage taken=%b untaken=%b serial=%b",
                   TakenPairSeen,UntakenPairSeen,MisalignedSerialized);
        if(DUT.CORE.RegisterFile.Registers[1]!=32'd1 ||
           DUT.CORE.RegisterFile.Registers[2]!=32'd3 ||
           DUT.CORE.RegisterFile.Registers[3]!=32'd5 ||
           DUT.CORE.RegisterFile.Registers[4]!=32'd0)
            $fatal(1,"FAIL: wrong architectural state after branch pair");
        $display("PASS: RoSoC_V7_SecondBranchTB taken/not-taken pair and precise trap");
        $finish;
    end

endmodule
