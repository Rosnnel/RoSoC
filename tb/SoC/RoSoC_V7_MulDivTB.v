//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`timescale 1ns / 1ps

// Architectural scoreboard over the real SoC, synchronous ROM/RAM, store
// queue and APB. The oracle uses arithmetic operators, not the restoring
// divider implementation. Each retired instruction advances the reference.
module RoSoC_V7_MulDivTB;
    parameter EarlyHint=1,ForwardLoads=1,MEnabled=1,Lanes=2;
    reg clk=1'b0,reset=1'b1;
    wire TrapValid,CommitValid,CommitValidSecond;
    wire [31:0] TrapCause,TrapPC,TrapValue;
    wire [31:0] CommitPC,CommitInstruction,CommitPCSecond,CommitInstructionSecond;
    reg [31:0] Program [0:4095];
    reg [31:0] ModelRegisters [0:31];
    reg [31:0] ModelMemory [0:255];
    reg [31:0] ModelPC,RandomState,ValueA,ValueB;
    integer Index,Length,Cycle,Group,Scenario,Op,Destination;
    integer Retired,MRetired,SecondRetired,Stores,MemoryWaitCycles;
    integer OpCount [0:7];
    integer MStarts,Forward0Starts,Forward1Starts,ResetCase,ResetDelay;
    reg Checking,MActive,WasExecuteWait;
    reg [31:0] ActiveMPC,HeldPC,HeldInstruction;

    RoSoC_V7 #(.InstructionDepth(4096),.DataDepth(1024),
    .EnableM(MEnabled),
    .PhysicalLanes(Lanes),
    .EarlyBranchResolution(EarlyHint),.EarlyLoadForward(ForwardLoads)) DUT
    (.clk(clk),.reset(reset),.GPIOInput(16'b0),.UART0RX(1'b1),
    .UART1RX(1'b1),.DOUT(1'b0),.SPIMISO(1'b0),
    .TrapValid(TrapValid),.TrapCause(TrapCause),.TrapPC(TrapPC),
    .TrapValue(TrapValue),.CommitValid(CommitValid),.CommitPC(CommitPC),
    .CommitInstruction(CommitInstruction),.CommitValidSecond(CommitValidSecond),
    .CommitPCSecond(CommitPCSecond),.CommitInstructionSecond(CommitInstructionSecond));

    always #10 clk=~clk;

    function [31:0] EncodeI;
        input [11:0] Immediate;
        input [4:0] RS1;
        input [2:0] Funct3;
        input [4:0] RD;
        input [6:0] Opcode;
        begin EncodeI={Immediate,RS1,Funct3,RD,Opcode}; end
    endfunction

    function [31:0] EncodeM;
        input [2:0] Operation;
        input [4:0] RD,RS1,RS2;
        begin EncodeM={7'b0000001,RS2,RS1,Operation,RD,7'b0110011}; end
    endfunction

    function [31:0] EncodeStore;
        input [4:0] Source;
        begin EncodeStore={7'b0,Source,5'd20,3'b010,5'b0,7'b0100011}; end
    endfunction

    function [31:0] ReferenceM;
        input [2:0] Operation;
        input [31:0] A,B;
        reg signed [63:0] SignedA,SignedB,SignedProduct;
        reg [63:0] UnsignedProduct;
        begin
            SignedA={{32{A[31]}},A};
            SignedB={{32{B[31]}},B};
            UnsignedProduct={32'b0,A}*{32'b0,B};
            SignedProduct=SignedA*SignedB;
            case(Operation)
                0: ReferenceM=UnsignedProduct[31:0];
                1: ReferenceM=SignedProduct[63:32];
                2: begin
                    SignedB={32'b0,B};
                    SignedProduct=SignedA*SignedB;
                    ReferenceM=SignedProduct[63:32];
                end
                3: ReferenceM=UnsignedProduct[63:32];
                4: begin
                    if(B==0) ReferenceM=32'hffff_ffff;
                    else if(A==32'h8000_0000 && B==32'hffff_ffff) ReferenceM=A;
                    else begin
                        SignedProduct=SignedA/SignedB;
                        ReferenceM=SignedProduct[31:0];
                    end
                end
                5: ReferenceM=(B==0) ? 32'hffff_ffff : {32'b0,A}/{32'b0,B};
                6: begin
                    if(B==0) ReferenceM=A;
                    else if(A==32'h8000_0000 && B==32'hffff_ffff) ReferenceM=0;
                    else begin
                        SignedProduct=SignedA%SignedB;
                        ReferenceM=SignedProduct[31:0];
                    end
                end
                7: ReferenceM=(B==0) ? A : {32'b0,A}%{32'b0,B};
            endcase
        end
    endfunction

    task Emit;
        input [31:0] Instruction;
        begin
            if(Length>=4096) $fatal(1,"FAIL: test program exceeds ROM");
            Program[Length]=Instruction;
            if(Length[0]) DUT.InstructionMemory.MemoryOdd[Length/2]=Instruction;
            else DUT.InstructionMemory.MemoryEven[Length/2]=Instruction;
            Length=Length+1;
        end
    endtask

    task LoadConstant;
        input [4:0] RD;
        input [31:0] Value;
        reg [31:0] Rounded;
        begin
            Rounded=Value+32'h800;
            Emit({Rounded[31:12],RD,7'b0110111});
            Emit(EncodeI(Value[11:0],RD,3'b000,RD,7'b0010011));
        end
    endtask

    task NextRandom;
        begin
            RandomState=RandomState^(RandomState<<13);
            RandomState=RandomState^(RandomState>>17);
            RandomState=RandomState^(RandomState<<5);
        end
    endtask

    task Initialize;
        begin
            @(negedge clk);
            reset=1'b1;
            Checking=1'b0;
            repeat(3) @(negedge clk);
            for(Index=0;Index<4096;Index=Index+1)
            begin
                Program[Index]=32'h0000_0013;
                if(Index[0]) DUT.InstructionMemory.MemoryOdd[Index/2]=32'h0000_0013;
                else DUT.InstructionMemory.MemoryEven[Index/2]=32'h0000_0013;
            end
            // The architectural register bank has no reset. Test setup seeds
            // equal known states; reset-cancellation tests do not reseed it.
            for(Index=0;Index<32;Index=Index+1)
            begin
                ModelRegisters[Index]=32'b0;
                DUT.CORE.RegisterFile.Registers[Index]=32'b0;
            end
            for(Index=0;Index<256;Index=Index+1) ModelMemory[Index]=32'b0;
            for(Index=0;Index<8;Index=Index+1) OpCount[Index]=0;
            Length=0; ModelPC=0; Retired=0; MRetired=0;
            SecondRetired=0; Stores=0; MemoryWaitCycles=0;
            MStarts=0; Forward0Starts=0; Forward1Starts=0;
        end
    endtask

    task ReferenceRetire;
        input [31:0] PC,Instruction,WriteData;
        input WriteEnable,Second;
        reg [31:0] A,B,Result,Immediate,Address,NextPC;
        reg [4:0] RD;
        reg Writes;
        begin
            if(PC!==ModelPC || Instruction!==Program[ModelPC>>2])
                $fatal(1,"FAIL: order scenario=%0d actual PC=%h ref=%h insn=%h",Scenario,PC,ModelPC,Instruction);
            A=ModelRegisters[Instruction[19:15]];
            B=ModelRegisters[Instruction[24:20]];
            Immediate={{20{Instruction[31]}},Instruction[31:20]};
            RD=Instruction[11:7]; Result=0; Writes=1'b0; NextPC=PC+4;
            case(Instruction[6:0])
                7'b0110111: begin Writes=1'b1; Result={Instruction[31:12],12'b0}; end
                7'b0010011: begin Writes=1'b1; Result=A+Immediate; end
                7'b0110011:
                begin
                    Writes=1'b1;
                    if(Instruction[31:25]==7'b0000001)
                    begin
                        if(Second) $fatal(1,"FAIL: M accepted/retired through lane1");
                        Result=ReferenceM(Instruction[14:12],A,B);
                        MRetired=MRetired+1;
                        if(!MActive || ActiveMPC!==PC)
                            $fatal(1,"FAIL: M retirement without unique acceptance PC=%h",PC);
                        MActive=1'b0;
                        OpCount[Instruction[14:12]]=OpCount[Instruction[14:12]]+1;
                    end
                    else Result=A+B;
                end
                7'b0100011:
                begin
                    Address=A+{{20{Instruction[31]}},Instruction[31:25],Instruction[11:7]};
                    if(Address<1024) ModelMemory[Address>>2]=B;
                    // The only non-RAM write in this test selects ISSUE_CONTROL.
                    else if(Address!=32'h10028) $fatal(1,"FAIL: unexpected MMIO store %h",Address);
                    Stores=Stores+1;
                end
                7'b0000011:
                begin
                    Writes=1'b1; Address=A+Immediate;
                    Result=ModelMemory[Address>>2];
                end
                7'b1100011:
                begin
                    Immediate={{19{Instruction[31]}},Instruction[31],Instruction[7],
                        Instruction[30:25],Instruction[11:8],1'b0};
                    if(A==B) NextPC=PC+Immediate;
                end
                7'b0001111: Writes=1'b0;
                default: $fatal(1,"FAIL: unmodeled retired instruction %h",Instruction);
            endcase
            if(WriteEnable !== Writes)
                $fatal(1,"FAIL: write metadata PC=%h actual=%b expected=%b",PC,WriteEnable,Writes);
            if(Writes && RD!=0)
            begin
                if(WriteData!==Result)
                    $fatal(1,"FAIL: data PC=%h insn=%h got=%h expected=%h A=%h B=%h",PC,Instruction,WriteData,Result,A,B);
                ModelRegisters[RD]=Result;
            end
            ModelRegisters[0]=0;
            ModelPC=NextPC;
            Retired=Retired+1;
            if(Second) SecondRetired=SecondRetired+1;
        end
    endtask

    always@(posedge clk)
    begin
        if(reset)
        begin
            MActive=1'b0;
            WasExecuteWait=1'b0;
        end
        if(!reset && Checking)
        begin
            if(DUT.CORE.FetchQueueCount>4)
                $fatal(1,"FAIL: queue overflow during execution wait");
            if(WasExecuteWait && (DUT.CORE.IDEXPC!==HeldPC ||
               DUT.CORE.IDEXInstruction!==HeldInstruction))
                $fatal(1,"FAIL: M instruction changed before completion");
            if(DUT.CORE.ExecuteWait && (DUT.CORE.EarlyControlRedirect ||
               DUT.CORE.IDEXSecondValid))
                $fatal(1,"FAIL: younger control/pair active during M wait");
            WasExecuteWait=DUT.CORE.ExecuteWait && !DUT.CORE.RetireTrapRequest;
            HeldPC=DUT.CORE.IDEXPC; HeldInstruction=DUT.CORE.IDEXInstruction;
            if(CommitValid)
                ReferenceRetire(CommitPC,CommitInstruction,DUT.CORE.RegisterWriteData,
                                DUT.CORE.RegisterFileWriteEnable,1'b0);
            if(CommitValidSecond)
            begin
                if(!CommitValid) $fatal(1,"FAIL: younger retired alone");
                if(Scenario==3 && MRetired!=0)
                    $fatal(1,"FAIL: lane1 retired after single-mode M began");
                ReferenceRetire(CommitPCSecond,CommitInstructionSecond,DUT.CORE.EXMEMSecondALUResult,
                                DUT.CORE.RegisterFileWriteEnableSecond,1'b1);
            end
            // The previous M may retire on the same edge that the next M
            // is accepted, so retire its scoreboard token before allocating.
            if(DUT.CORE.MulDivRequest)
            begin
                if(MActive) $fatal(1,"FAIL: duplicate M launch");
                MActive=1'b1; ActiveMPC=DUT.CORE.IDEXPC; MStarts=MStarts+1;
                if(DUT.CORE.ForwardSource1 || DUT.CORE.ForwardSource2)
                    Forward0Starts=Forward0Starts+1;
                if(DUT.CORE.ForwardSecondToFirst || DUT.CORE.ForwardSecondToSecond)
                    Forward1Starts=Forward1Starts+1;
            end
            if(DUT.CORE.MemoryWait) MemoryWaitCycles=MemoryWaitCycles+1;
            #1;
            for(Index=1;Index<32;Index=Index+1)
                if(DUT.CORE.RegisterFile.Registers[Index]!==ModelRegisters[Index])
                    $fatal(1,"FAIL: register x%0d mismatch scenario=%0d",Index,Scenario);
        end
    end

    task Run;
        input [31:0] Cause,FaultPC,FaultValue;
        begin
            @(negedge clk); Checking=1'b1; reset=1'b0;
            begin: AwaitTrap
                for(Cycle=0;Cycle<30000;Cycle=Cycle+1)
                begin
                    @(negedge clk);
                    if(TrapValid) disable AwaitTrap;
                end
            end
            if(!TrapValid || TrapCause!==Cause || TrapPC!==FaultPC || TrapValue!==FaultValue || ModelPC!==FaultPC)
                $fatal(1,"FAIL: trap scenario=%0d valid=%b cause=%h PC=%h value=%h modelPC=%h",Scenario,TrapValid,TrapCause,TrapPC,TrapValue,ModelPC);
            repeat(5) @(negedge clk);
            Checking=1'b0;
            $display("M_SOC_CASE scenario=%0d retired=%0d M=%0d lane1=%0d waits=%0d",Scenario,Retired,MRetired,SecondRetired,MemoryWaitCycles);
        end
    endtask

    initial
    begin
        Checking=1'b0; Scenario=0; RandomState=32'h1bad_f00d;
        if(!MEnabled)
        begin
            for(Op=0;Op<8;Op=Op+1)
            begin
                Scenario=10+Op; Initialize;
                Emit(EncodeM(Op,3,1,2));
                Run(2,0,EncodeM(Op,3,1,2));
                if(MRetired!=0 || MStarts!=0)
                    $fatal(1,"FAIL: disabled M executed");
            end
            $display("PASS: RoSoC_V7_MulDivTB disabled M traps all eight encodings");
            $finish;
        end
        Initialize;
        Emit(EncodeI(12'h200,0,0,20,7'b0010011));
        Emit(32'h0000_0013);
        Emit(EncodeI(6,0,0,1,7'b0010011));
        Emit(EncodeI(7,0,0,2,7'b0010011));
        Emit(EncodeM(0,3,1,2)); // both older lanes produce M operands
        for(Group=0;Group<128;Group=Group+1)
        begin
            Op=Group%8;
            NextRandom; ValueA=RandomState;
            NextRandom; ValueB=RandomState;
            case(Group/8)
                0: begin ValueA=32'h8000_0000; ValueB=32'hffff_ffff; end
                1: begin ValueA=32'hffff_ffff; ValueB=0; end
                2: begin ValueA=32'h8000_0000; ValueB=1; end
                3: begin ValueA=0; ValueB=32'h8000_0000; end
            endcase
            LoadConstant(1,ValueA); LoadConstant(2,ValueB);
            // Independent primary before an M candidate exercises rejection
            // of M in slot1 and retry as the next primary.
            Emit(EncodeI(12'd17,0,0,7,7'b0010011));
            Destination=(Group%4==0) ? 0 : (Group%4==1) ? 1 : (Group%4==2) ? 2 : 3;
            Emit(EncodeM(Op,Destination,1,2));
            Emit(EncodeI(12'd5,0,0,8,7'b0010011));
            Emit(EncodeI(12'd7,Destination,0,5,7'b0010011));
            Emit(EncodeStore(5));
            Emit(EncodeI(0,20,3'b010,1,7'b0000011));
            Emit(EncodeM(Op,4,1,1)); // load -> M and consecutive M
            Emit(EncodeM(Op,6,4,2));
            // Dependent branch must capture the finished M result, not stale
            // ID/EX data. BEQ x6,x6,+8 skips a wrong-path store.
            Emit({7'b0,5'd6,5'd6,3'b000,5'b01000,7'b1100011});
            Emit(EncodeStore(2));
        end
        Emit(32'h0000_000f); // FENCE drains all older stores.
        Emit(32'h0010_0073);
        Run(3,(Length-1)*4,0);
        if(MRetired!=385 || MStarts!=MRetired ||
           (Lanes==2 ? (SecondRetired==0 || Forward1Starts==0) : SecondRetired!=0) ||
           Stores!=128 || MemoryWaitCycles==0 || Forward0Starts==0)
            $fatal(1,"FAIL: missing mixed-program coverage");
        for(Op=0;Op<8;Op=Op+1)
            if(OpCount[Op]!=(Op==0 ? 49 : 48)) $fatal(1,"FAIL: missing M op %0d",Op);
        $display("M_SOC_COVERAGE starts=%0d forward0=%0d forward1=%0d",MStarts,Forward0Starts,Forward1Starts);

        // Old memory/access fault cancels a younger M before it can retire.
        Scenario=1; Initialize;
        LoadConstant(1,32'h00020000);
        Emit(EncodeI(0,1,3'b010,2,7'b0000011));
        Emit(EncodeM(4,3,1,2));
        Emit(EncodeStore(3));
        Run(5,8,32'h00020000);
        if(MRetired!=0) $fatal(1,"FAIL: younger M survived older fault");

        Scenario=2; Initialize;
        Emit(32'hffff_ffff);
        Emit(EncodeM(0,3,1,2));
        Run(2,0,32'hffff_ffff);

        Scenario=3; Initialize;
        // Single-mode APB write followed by M: APB remains blocking.
        LoadConstant(21,32'h10028);
        Emit(EncodeI(0,0,0,22,7'b0010011));
        Emit({7'b0,5'd22,5'd21,3'b010,5'b0,7'b0100011});
        LoadConstant(1,32'h87654321); LoadConstant(2,32'd31);
        for(Op=0;Op<8;Op=Op+1)
            Emit(EncodeM(Op,3,1,2));
        Emit(32'h0010_0073);
        Run(3,(Length-1)*4,0);
        if(MRetired!=8 || DUT.EnableSecondIssue || MemoryWaitCycles<2)
            $fatal(1,"FAIL: single-mode/APB coverage");

        // Cancel in Multiply, early/mid Divide, Normalize and Respond. Keep
        // the physical RF unchanged by reset, then run beyond the old M
        // operation's maximum latency to expose any stale destination write.
        for(ResetCase=0;ResetCase<5;ResetCase=ResetCase+1)
        begin
            Scenario=4+ResetCase; Initialize;
            LoadConstant(1,32'h87654321); LoadConstant(2,32'd37);
            Emit(EncodeM(ResetCase==0 ? 0 : 4,3,1,2));
            Emit(32'h0010_0073);
            @(negedge clk); Checking=1'b1; reset=1'b0;
            begin: AwaitBusy
                for(Cycle=0;Cycle<200;Cycle=Cycle+1)
                begin
                    @(negedge clk);
                    if(DUT.CORE.MulDivBusy) disable AwaitBusy;
                end
            end
            if(!DUT.CORE.MulDivBusy) $fatal(1,"FAIL: no active M before reset");
            ResetDelay=(ResetCase<2) ? 0 : (ResetCase==2) ? 9 : (ResetCase==3) ? 32 : 33;
            repeat(ResetDelay) @(negedge clk);
            if(!DUT.CORE.MulDivBusy || MRetired!=0)
                $fatal(1,"FAIL: cancellation missed active operation");
            Checking=1'b0; reset=1'b1;
            repeat(3) @(negedge clk);
            if(DUT.CORE.MulDivBusy || DUT.CORE.MulDivDone)
                $fatal(1,"FAIL: MDU active after reset");
            ModelPC=0; Length=0;
            Emit(EncodeI(99,0,0,3,7'b0010011));
            repeat(45) Emit(32'h0000_0013);
            Emit(32'h0010_0073);
            Run(3,(Length-1)*4,0);
            if(MRetired!=0 || ModelRegisters[3]!=99)
                $fatal(1,"FAIL: canceled result affected restarted program");
        end

        $display("PASS: RoSoC_V7_MulDivTB ordered RV32IM retirement on full SoC");
        $finish;
    end
endmodule
