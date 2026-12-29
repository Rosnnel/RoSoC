//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

module RoSoC_V7_LoadForwardTB;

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
    reg PartialMergeSeen;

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
        input [2:0] Funct3;
        input [6:0] OpCode;
        begin
            EncodeI={Immediate,RS1,Funct3,RD,OpCode};
        end
    endfunction

    function [31:0] EncodeS;
        input [11:0] Immediate;
        input [4:0] RS2,RS1;
        input [2:0] Funct3;
        begin
            EncodeS={Immediate[11:5],RS2,RS1,Funct3,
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
        if(reset) PartialMergeSeen<=1'b0;
        else if(DUT.RAMStoreQueue.LaunchRAMLoad &&
                !DUT.StoreQueueEmpty &&
                DUT.RAMStoreQueue.PendingMask!=4'b0000)
            PartialMergeSeen<=1'b1;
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
        PartialMergeSeen=1'b0;

        DUT.RAMmem.ByteBanks[0].DataMemoryByte.DataMemoryData[0]=8'h44;
        DUT.RAMmem.ByteBanks[1].DataMemoryByte.DataMemoryData[0]=8'h33;
        DUT.RAMmem.ByteBanks[2].DataMemoryByte.DataMemoryData[0]=8'h22;
        DUT.RAMmem.ByteBanks[3].DataMemoryByte.DataMemoryData[0]=8'h11;

        for(Index=0;Index<128;Index=Index+1)
            WriteInstruction(Index,32'h0000_0013);
        WriteInstruction(0,EncodeI(12'd170,5'd0,5'd1,3'b000,7'b0010011));
        WriteInstruction(1,EncodeI(12'hFFE,5'd0,5'd2,3'b000,7'b0010011));
        WriteInstruction(2,EncodeS(12'd4,5'd0,5'd0,3'b010));
        WriteInstruction(3,EncodeS(12'd1,5'd1,5'd0,3'b000));
        WriteInstruction(4,EncodeS(12'd2,5'd2,5'd0,3'b001));
        WriteInstruction(5,EncodeI(12'd0,5'd0,5'd3,3'b010,7'b0000011));
        WriteInstruction(6,EncodeI(12'd1,5'd0,5'd4,3'b000,7'b0000011));
        WriteInstruction(7,EncodeI(12'd1,5'd0,5'd5,3'b100,7'b0000011));
        WriteInstruction(8,EncodeI(12'd2,5'd0,5'd6,3'b001,7'b0000011));
        WriteInstruction(9,EncodeI(12'd2,5'd0,5'd7,3'b101,7'b0000011));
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

        if(!TrapValid || TrapCause!==32'd2 || TrapPC!==32'd40 ||
           !PartialMergeSeen || !DUT.StoreQueueEmpty)
            $fatal(1,"FAIL: partial merge was not exercised in full SoC");
        if(DUT.CORE.RegisterFile.Registers[3]!==32'hFFFE_AA44 ||
           DUT.CORE.RegisterFile.Registers[4]!==32'hFFFF_FFAA ||
           DUT.CORE.RegisterFile.Registers[5]!==32'h0000_00AA ||
           DUT.CORE.RegisterFile.Registers[6]!==32'hFFFF_FFFE ||
           DUT.CORE.RegisterFile.Registers[7]!==32'h0000_FFFE ||
           RAMWord(0)!==32'hFFFE_AA44)
            $fatal(1,"FAIL: wrong signed/unsigned load or merged RAM word");
        $display("PASS: RoSoC_V7_LoadForwardTB partial merge and signed loads");
        $finish;
    end

endmodule
