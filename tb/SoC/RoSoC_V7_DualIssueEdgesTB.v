//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

// Full-SoC coverage of WAR, forwarding from a preceding younger lane,
// load-to-younger serialization and an illegal instruction in slot 1.
module RoSoC_V7_DualIssueEdgesTB;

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
    reg WARPaired,ForwardPair,LoadPairBlocked,IllegalSecondSeen;
    reg IllegalCommitted;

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
        input [4:0] RS1;
        input [2:0] Funct3;
        input [4:0] RD;
        input [6:0] OpCode;
        begin
            EncodeI={Immediate,RS1,Funct3,RD,OpCode};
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

    always #10 clk=~clk;

    always@(posedge clk)
    begin
        if(reset)
        begin
            WARPaired<=1'b0;
            ForwardPair<=1'b0;
            LoadPairBlocked<=1'b0;
            IllegalSecondSeen<=1'b0;
            IllegalCommitted<=1'b0;
        end
        else
        begin
            if(CommitValidSecond && !CommitValid)
                $fatal(1,"FAIL: younger lane retired without older lane");
            if(CommitValid && CommitPC==32'd8 &&
               CommitValidSecond && CommitPCSecond==32'd12)
                WARPaired<=1'b1;
            if(CommitValid && CommitPC==32'd16 &&
               CommitValidSecond && CommitPCSecond==32'd20)
                ForwardPair<=1'b1;
            if(DUT.CORE.IFIDValid && DUT.CORE.IFIDPC==32'd24 &&
               DUT.CORE.IFIDSecondAvailable &&
               DUT.CORE.IFIDInstructionSecond==
               EncodeI(12'd1,5'd8,3'b000,5'd9,7'b0010011) &&
               !DUT.CORE.PairIssue)
                LoadPairBlocked<=1'b1;
            if(DUT.CORE.IFIDValid && DUT.CORE.IFIDPC==32'd72 &&
               DUT.CORE.IFIDSecondAvailable &&
               DUT.CORE.IFIDInstructionSecond==32'hFFFF_FFFF &&
               !DUT.CORE.PairIssue)
                IllegalSecondSeen<=1'b1;
            if((CommitValid && CommitPC==32'd76) ||
               (CommitValidSecond && CommitPCSecond==32'd76))
                IllegalCommitted<=1'b1;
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
        WARPaired=1'b0;
        ForwardPair=1'b0;
        LoadPairBlocked=1'b0;
        IllegalSecondSeen=1'b0;
        IllegalCommitted=1'b0;

        DUT.RAMmem.ByteBanks[0].DataMemoryByte.DataMemoryData[0]=8'h34;
        DUT.RAMmem.ByteBanks[1].DataMemoryByte.DataMemoryData[0]=8'h12;
        DUT.RAMmem.ByteBanks[2].DataMemoryByte.DataMemoryData[0]=8'h00;
        DUT.RAMmem.ByteBanks[3].DataMemoryByte.DataMemoryData[0]=8'h00;

        for(Index=0;Index<64;Index=Index+1)
            WriteInstruction(Index,32'h0000_0013);
        WriteInstruction(0,EncodeI(12'd3,5'd0,3'b000,5'd1,7'b0010011));
        WriteInstruction(1,EncodeI(12'd10,5'd0,3'b000,5'd2,7'b0010011));
        WriteInstruction(2,EncodeI(12'd1,5'd1,3'b000,5'd5,7'b0010011));
        WriteInstruction(3,EncodeI(12'd7,5'd0,3'b000,5'd1,7'b0010011));
        WriteInstruction(4,EncodeI(12'd2,5'd1,3'b000,5'd6,7'b0010011));
        WriteInstruction(5,EncodeI(12'd4,5'd1,3'b000,5'd7,7'b0010011));
        WriteInstruction(6,EncodeI(12'd0,5'd0,3'b010,5'd8,7'b0000011));
        WriteInstruction(7,EncodeI(12'd1,5'd8,3'b000,5'd9,7'b0010011));
        WriteInstruction(8,EncodeS(12'd4,5'd9,5'd0));
        WriteInstruction(9,EncodeI(12'd55,5'd0,3'b000,5'd10,7'b0010011));
        WriteInstruction(19,32'hFFFF_FFFF);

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

        if(!TrapValid || TrapCause!=32'd2 || TrapPC!=32'd76 ||
           TrapValue!=32'hFFFF_FFFF)
            $fatal(1,"FAIL: incorrect illegal-instruction trap");
        if(!WARPaired || !ForwardPair || !LoadPairBlocked ||
           !IllegalSecondSeen || IllegalCommitted)
            $fatal(1,"FAIL: pair/serialization coverage WAR=%b FWD=%b LOAD=%b ILLEGAL=%b COMMIT=%b",
                   WARPaired,ForwardPair,LoadPairBlocked,
                   IllegalSecondSeen,IllegalCommitted);
        if(DUT.CORE.RegisterFile.Registers[1]!=32'd7 ||
           DUT.CORE.RegisterFile.Registers[5]!=32'd4 ||
           DUT.CORE.RegisterFile.Registers[6]!=32'd9 ||
           DUT.CORE.RegisterFile.Registers[7]!=32'd11 ||
           DUT.CORE.RegisterFile.Registers[8]!=32'h0000_1234 ||
           DUT.CORE.RegisterFile.Registers[9]!=32'h0000_1235 ||
           DUT.CORE.RegisterFile.Registers[10]!=32'd55 ||
           RAMWord(1)!=32'h0000_1235)
            $fatal(1,"FAIL: architectural result after edge sequences");

        $display("PASS: RoSoC_V7_DualIssueEdgesTB WAR forwarding load-use illegal slot1");
        $finish;
    end

endmodule
