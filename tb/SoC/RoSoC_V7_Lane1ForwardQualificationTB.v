//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

// Full-SoC regression: a lane-1 branch is valid but not a register writer.
// Its B-immediate bits [11:7] must not act as a forwarding destination.
module RoSoC_V7_Lane1ForwardQualificationTB;

    reg clk,reset,UART0RX,UART1RX,DOUT,SPIMISO;
    reg [15:0] GPIOInput;
    wire TrapValid,CommitValidSecond;
    wire [31:0] TrapCause,TrapPC,CommitPCSecond;
    integer Scenario,Index,Cycle;
    reg BranchPairSeen,ConsumerPairSeen,AliasCandidateSeen,WriterForwardSeen;

    RoSoC_V7 #(.SysClk(50000000),.InstructionDepth(64),
    .DataDepth(1024)) DUT
    (.clk(clk),.reset(reset),.GPIOInput(GPIOInput),
    .UART0RX(UART0RX),.UART1RX(UART1RX),.DOUT(DOUT),
    .SPIMISO(SPIMISO),.TrapValid(TrapValid),.TrapCause(TrapCause),
    .TrapPC(TrapPC),.CommitValidSecond(CommitValidSecond),
    .CommitPCSecond(CommitPCSecond));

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

    function [31:0] EncodeR;
        input [4:0] RS1,RS2,RD;
        begin
            EncodeR={7'b0,RS2,RS1,3'b000,RD,7'b0110011};
        end
    endfunction

    function [31:0] EncodeB;
        input [12:0] Immediate;
        input [4:0] RS1,RS2;
        begin
            EncodeB={Immediate[12],Immediate[10:5],RS2,RS1,
                     3'b001,Immediate[4:1],Immediate[11],7'b1100011};
        end
    endfunction

    always #10 clk=~clk;

    always@(negedge clk)
    begin
        if(!reset)
        begin
            if(CommitValidSecond && CommitPCSecond==32'd20 && Scenario<4)
                BranchPairSeen=1'b1;
            if(CommitValidSecond && CommitPCSecond==32'd28 &&
               (Scenario==2 || Scenario==3 || Scenario==5))
                ConsumerPairSeen=1'b1;

            if(DUT.CORE.EXMEMSecondValid &&
               DUT.CORE.EXMEMSecondPC==32'd20 &&
               DUT.CORE.EXMEMSecondDestinationRegister==5'd8 &&
               ((DUT.CORE.IDEXValid && DUT.CORE.IDEXPC==32'd24) ||
                (DUT.CORE.IDEXSecondValid &&
                 DUT.CORE.IDEXSecondPC==32'd28)))
            begin
                if(Scenario<4)
                begin
                    if(DUT.CORE.EXMEMSecondRegisterWriteEnable)
                        $fatal(1,"FAIL: branch incorrectly writes a register");
                    AliasCandidateSeen=1'b1;
                    if(DUT.CORE.ForwardSecondToFirst ||
                       DUT.CORE.ForwardSecondToSecond ||
                       DUT.CORE.ForwardSecondToThird ||
                       DUT.CORE.ForwardSecondToFourth)
                        $fatal(1,"FAIL: nonwriter branch selected as bypass source, case=%0d",Scenario);
                end
                else
                begin
                    if(!DUT.CORE.EXMEMSecondRegisterWriteEnable)
                        $fatal(1,"FAIL: ALU producer lost register-write metadata");
                    if((Scenario==4 && DUT.CORE.ForwardSecondToFirst) ||
                       (Scenario==5 && DUT.CORE.ForwardSecondToThird))
                        WriterForwardSeen=1'b1;
                end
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
        BranchPairSeen=1'b0;
        ConsumerPairSeen=1'b0;
        AliasCandidateSeen=1'b0;
        WriterForwardSeen=1'b0;

        for(Scenario=0;Scenario<6;Scenario=Scenario+1)
        begin
            reset=1'b1;
            BranchPairSeen=1'b0;
            ConsumerPairSeen=1'b0;
            AliasCandidateSeen=1'b0;
            WriterForwardSeen=1'b0;
            for(Index=0;Index<64;Index=Index+1)
                WriteInstruction(Index,32'h0000_0013);
            WriteInstruction(0,EncodeI(Scenario<4 ? 12'd42 : 12'd7,
                                       5'd0,5'd8));
            WriteInstruction(4,EncodeI(12'd1,5'd0,5'd1));
            if(Scenario<4)
                WriteInstruction(5,EncodeB(13'd8,5'd0,5'd0));
            else
                WriteInstruction(5,EncodeI(12'd42,5'd0,5'd8));

            if(Scenario==0 || Scenario==4)
                WriteInstruction(6,EncodeI(12'd1,5'd8,5'd9));
            else if(Scenario==1)
                WriteInstruction(6,EncodeR(5'd0,5'd8,5'd9));
            else
            begin
                WriteInstruction(6,EncodeI(12'd2,5'd0,5'd2));
                if(Scenario==3)
                    WriteInstruction(7,EncodeR(5'd0,5'd8,5'd9));
                else
                    WriteInstruction(7,EncodeI(12'd1,5'd8,5'd9));
            end
            if(Scenario==0 || Scenario==1 || Scenario==4)
                WriteInstruction(7,32'h0010_0073);
            else
                WriteInstruction(8,32'h0010_0073);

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

            if(!TrapValid || TrapCause!=32'd3 ||
               TrapPC!=((Scenario==0 || Scenario==1 ||
                         Scenario==4) ? 32'd28 : 32'd32))
                $fatal(1,"FAIL: unexpected termination, case=%0d",Scenario);
            if(DUT.CORE.RegisterFile.Registers[9] !=
               ((Scenario==1 || Scenario==3) ? 32'd42 : 32'd43))
                $fatal(1,"FAIL: wrong x9, case=%0d value=%0d",
                       Scenario,DUT.CORE.RegisterFile.Registers[9]);
            if(Scenario<4 && (!BranchPairSeen || !AliasCandidateSeen))
                $fatal(1,"FAIL: missing branch alias coverage, case=%0d",Scenario);
            if((Scenario==2 || Scenario==3 || Scenario==5) &&
               !ConsumerPairSeen)
                $fatal(1,"FAIL: consumer did not issue in lane 1, case=%0d",Scenario);
            if(Scenario>=4 && !WriterForwardSeen)
                $fatal(1,"FAIL: genuine lane-1 producer did not forward, case=%0d",Scenario);
            $display("PASS lane-1 forwarding case=%0d x9=%0d",Scenario,
                     DUT.CORE.RegisterFile.Registers[9]);
        end
        $display("PASS: RoSoC_V7_Lane1ForwardQualificationTB");
        $finish;
    end

endmodule
