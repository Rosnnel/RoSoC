//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`timescale 1ns / 1ps

// Core diagnostic, not a performance harness: real synchronous two-bank
// instruction ROM with variable-latency/faulting data responses.
module MulDivBackpressureTB;
    reg clk=1'b0,reset=1'b1;
    wire Request,Ready,Error,ErrorSecond;
    wire [31:0] Address,Instruction,InstructionSecond;
    wire DataRequest,DataWrite;
    wire [31:0] DataAddress,DataWriteData;
    wire [3:0] DataByteEnable;
    wire DataReady,DataError,TrapValid,CommitValid,CommitValidSecond;
    wire [31:0] TrapCause,TrapPC,TrapValue,CommitInstruction;
    reg Pending,PendingWrite,Fault;
    reg [31:0] PendingAddress,PendingData;
    reg [3:0] PendingStrobes;
    integer Delay,Remaining,Scenario,Cycle,Index,Commits,MCommits,Requests,Starts;
    reg [31:0] WrittenValue;

    ROSCoreRV32IDualIssue #(.EnableM(1)) DUT
    (.clk(clk),.reset(reset),.InstructionRequest(Request),.InstructionAddress(Address),
    .InstructionData(Instruction),.InstructionDataSecond(InstructionSecond),
    .InstructionReady(Ready),.InstructionError(Error),.InstructionErrorSecond(ErrorSecond),
    .DataRequest(DataRequest),.DataWrite(DataWrite),.DataAddress(DataAddress),
    .DataWriteData(DataWriteData),.DataByteEnable(DataByteEnable),
    .DataReadData(32'd84),.DataReady(DataReady),.DataError(DataError),
    .StoreQueueEmpty(1'b1),.EnableSecondIssue(1'b1),.TrapValid(TrapValid),
    .TrapCause(TrapCause),.TrapPC(TrapPC),.TrapValue(TrapValue),
    .CommitValid(CommitValid),.CommitInstruction(CommitInstruction),
    .CommitValidSecond(CommitValidSecond));
    DualIssueInstructionMemory #(.Depth(64)) ROM
    (.clk(clk),.reset(reset),.Request(Request),.ByteAddress(Address),
    .Instruction(Instruction),.InstructionSecond(InstructionSecond),
    .Ready(Ready),.Error(Error),.ErrorSecond(ErrorSecond));
    always #10 clk=~clk;
    assign DataReady=Pending && Remaining==0;
    assign DataError=DataReady && Fault && !PendingWrite;

    always@(posedge clk)
    begin
        if(reset)
        begin
            Pending<=1'b0;
            Remaining<=0;
            Requests<=0; Starts<=0; Commits<=0; MCommits<=0;
            WrittenValue<=0;
        end
        else
        begin
            if(DUT.MulDivRequest)
            begin
                if(DUT.MemoryWait || DataError)
                    $fatal(1,"FAIL: M launched before valid older data completion");
                Starts<=Starts+1;
            end
            if(CommitValid)
            begin
                Commits<=Commits+1;
                if((CommitInstruction & 32'hfe00007f)==32'h02000033)
                    MCommits<=MCommits+1;
            end
            if(CommitValidSecond) $fatal(1,"FAIL: unexpected pair in dependent program");
            if(!Pending && DataRequest)
            begin
                Pending<=1'b1;
                PendingWrite<=DataWrite;
                PendingAddress<=DataAddress;
                PendingData<=DataWriteData;
                PendingStrobes<=DataByteEnable;
                Remaining<=Delay;
                Requests<=Requests+1;
            end
            else if(Pending)
            begin
                if(!DataRequest || DataWrite!==PendingWrite ||
                   DataAddress!==PendingAddress || DataWriteData!==PendingData ||
                   DataByteEnable!==PendingStrobes)
                    $fatal(1,"FAIL: held bus fields changed, scenario=%0d",Scenario);
                if(Remaining==0)
                begin
                    Pending<=1'b0;
                    if(PendingWrite) WrittenValue<=PendingData;
                end
                else Remaining<=Remaining-1;
            end
        end
    end

    task Put;
        input integer Word;
        input [31:0] Value;
        begin
            if(Word[0]) ROM.MemoryOdd[Word/2]=Value;
            else ROM.MemoryEven[Word/2]=Value;
        end
    endtask

    initial
    begin
        for(Scenario=0;Scenario<8;Scenario=Scenario+1)
        begin
            @(negedge clk); reset=1'b1;
            Delay=(Scenario/2)*7;
            Fault=Scenario[0];
            for(Index=0;Index<32;Index=Index+1) DUT.RegisterFile.Registers[Index]=0;
            DUT.RegisterFile.Registers[2]=7;
            DUT.RegisterFile.Registers[3]=32'h11111111;
            for(Index=0;Index<64;Index=Index+1) Put(Index,32'h00000013);
            Put(0,32'h10002083); // lw x1,256(x0)
            Put(1,32'h0220c1b3); // div x3,x1,x2
            Put(2,32'h00118213); // addi x4,x3,1
            Put(3,32'h00402223); // sw x4,4(x0)
            Put(4,32'h024182b3); // mul x5,x3,x4
            Put(5,32'h0000000f); // fence
            Put(6,32'h00100073); // ebreak
            repeat(5) @(negedge clk);
            reset=1'b0;
            begin: AwaitTrap
                for(Cycle=0;Cycle<400;Cycle=Cycle+1)
                begin
                    @(negedge clk);
                    if(TrapValid) disable AwaitTrap;
                end
            end
            if(!TrapValid) $fatal(1,"FAIL: backpressure timeout");
            if(Fault)
            begin
                if(TrapCause!=5 || TrapPC!=0 || TrapValue!=256 ||
                   Starts!=0 || MCommits!=0 || Commits!=0 || Requests!=1 ||
                   DUT.RegisterFile.Registers[3]!=32'h11111111)
                    $fatal(1,"FAIL: older fault failed to suppress M");
            end
            else if(TrapCause!=3 || TrapPC!=24 || Starts!=2 || MCommits!=2 ||
                    Commits!=6 || Requests!=2 || WrittenValue!=13 ||
                    DUT.RegisterFile.Registers[3]!=12 ||
                    DUT.RegisterFile.Registers[4]!=13 ||
                    DUT.RegisterFile.Registers[5]!=156)
                $fatal(1,"FAIL: backpressure result/counts scenario=%0d starts=%0d commits=%0d requests=%0d x3=%h x4=%h x5=%h",
                    Scenario,Starts,Commits,Requests,DUT.RegisterFile.Registers[3],
                    DUT.RegisterFile.Registers[4],DUT.RegisterFile.Registers[5]);
            $display("M_BACKPRESSURE case=%0d delay=%0d fault=%b PASS",Scenario,Delay,Fault);
        end
        $display("PASS: MulDivBackpressureTB delayed load/store and precise old fault");
        $finish;
    end
endmodule
