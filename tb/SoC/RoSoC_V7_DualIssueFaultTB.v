//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

// A lane-0 fault must suppress its younger lane-1 ALU result and commit.
module RoSoC_V7_DualIssueFaultTB;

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
    reg YoungerCommitted;
    reg FaultPairIssued;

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

    always@(posedge clk)
    begin
        if(reset)
        begin
            YoungerCommitted<=1'b0;
            FaultPairIssued<=1'b0;
        end
        else
        begin
            if(DUT.CORE.IDEXValid && DUT.CORE.IDEXPC==32'd8 &&
               DUT.CORE.IDEXSecondValid)
                FaultPairIssued<=1'b1;
            if((CommitValid && CommitPC==32'd12) ||
               (CommitValidSecond && CommitPCSecond==32'd12))
                YoungerCommitted<=1'b1;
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
        YoungerCommitted=1'b0;
        FaultPairIssued=1'b0;

        for(Index=0;Index<64;Index=Index+1)
            WriteInstruction(Index,32'h0000_0013);
        WriteInstruction(0,EncodeI(12'd1,5'd0,3'b000,5'd1,7'b0010011));
        WriteInstruction(1,EncodeI(12'd7,5'd0,3'b000,5'd4,7'b0010011));
        WriteInstruction(2,EncodeI(12'd0,5'd1,3'b010,5'd2,7'b0000011));
        WriteInstruction(3,EncodeI(12'd99,5'd0,3'b000,5'd3,7'b0010011));

        repeat(5) @(posedge clk);
        @(negedge clk);
        reset=1'b0;

        begin: WaitForTrap
            for(Cycle=0;Cycle<80;Cycle=Cycle+1)
            begin
                @(negedge clk);
                if(TrapValid)
                    disable WaitForTrap;
            end
        end

        if(!TrapValid || TrapCause!=32'd4 || TrapPC!=32'd8 ||
           TrapValue!=32'd1)
            $fatal(1,"FAIL: wrong precise trap cause=%0d pc=%08x value=%08x",
                   TrapCause,TrapPC,TrapValue);
        if(!FaultPairIssued)
            $fatal(1,"FAIL: faulting older instruction did not pair");
        if(YoungerCommitted)
            $fatal(1,"FAIL: younger lane retired after older fault");

        $display("PASS: RoSoC_V7_DualIssueFaultTB precise trap on full SoC");
        $finish;
    end

endmodule
