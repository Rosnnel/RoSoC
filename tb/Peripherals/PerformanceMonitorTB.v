//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`timescale 1ns / 1ps
`include "RoSCore_Profile.vh"

module PerformanceMonitorTB;
    reg clk=0,reset=1,CommandValid=0,TrapValid=0,Mode=1;
    reg [27:0] Events=0;
    reg [15:0] RawMask=0;
    reg [31:0] CommandData=0;
    reg [3:0] Strobes=0;
    reg [5:0] ReadOffset=0;
    wire [31:0] ReadData;
    reg [63:0] Model [0:27];
    reg [63:0] Saved [0:27];
    reg ModelActive,Valid,Abort,Error,Changed,InitialMode;
    reg [31:0] Generation,SavedGeneration,Rng;
    reg [15:0] Last,OrMask,Overlap,SavedLast,SavedOr,SavedOverlap;
    reg [27:0] NextEvents;
    reg [15:0] NextMask;
    reg [63:0] Got;
    reg [31:0] Low,Value,ExpectedStatus;
    integer Counter,Cycle,Window,Checks;

    PerformanceMonitor DUT
    (.clk(clk),.reset(reset),.Events(Events),.RawMask(RawMask),
    .CommandValid(CommandValid),.CommandData(CommandData),
    .CommandStrobes(Strobes),.TrapValid(TrapValid),
    .SecondIssueEnabled(Mode),.ReadOffset(ReadOffset),.ReadData(ReadData));
    always #10 clk=~clk;

    task ModelReset;
        begin
            ModelActive=0; Valid=0; Abort=0; Error=0; Changed=0; InitialMode=0;
            Generation=0; SavedGeneration=0;
            Last=0; OrMask=0; Overlap=0; SavedLast=0; SavedOr=0; SavedOverlap=0;
            for(Counter=0;Counter<28;Counter=Counter+1) begin Model[Counter]=0; Saved[Counter]=0; end
        end
    endtask

    task Tick;
        input [27:0] E;
        input [15:0] R;
        input Command;
        input [31:0] Data;
        input [3:0] Bytes;
        input Trap,SecondMode;
        begin
            @(negedge clk);
            Events=E; RawMask=R; CommandValid=Command; CommandData=Data;
            Strobes=Bytes; TrapValid=Trap; Mode=SecondMode;
            @(posedge clk); #1;
            // Reference uses the original input sequence, never EventStage.
            if(Command && Bytes[0] && (Data==1 || Data==4))
            begin
                ModelActive=(Data==1); Valid=0; Abort=0; Error=0; Changed=0;
                InitialMode=(Data==1) && SecondMode;
                if(Data==1) Generation=Generation+1;
                Last=0; OrMask=0; Overlap=0;
                for(Counter=0;Counter<28;Counter=Counter+1) Model[Counter]=0;
            end
            else
            begin
                if(Command && Bytes[0] && Data!=1 && Data!=2 && Data!=4) Error=1;
                if(ModelActive)
                begin
                    if((Command && Bytes[0] && Data==2) || Trap)
                    begin
                        ModelActive=0; Valid=1; Abort=Trap;
                        SavedGeneration=Generation;
                        SavedLast=Last; SavedOr=OrMask; SavedOverlap=Overlap;
                        for(Counter=0;Counter<28;Counter=Counter+1) Saved[Counter]=Model[Counter];
                    end
                    else
                    begin
                        Model[0]=Model[0]+1;
                        for(Counter=1;Counter<28;Counter=Counter+1)
                            if(E[Counter]) Model[Counter]=Model[Counter]+1;
                        if(SecondMode!=InitialMode) Changed=1;
                        Last=R; OrMask=OrMask|R;
                        if(E[27]) Overlap=R;
                    end
                end
            end
        end
    endtask

    task Idle;
        begin Tick(28'h3ffffff,16'hffff,0,0,0,0,1); end
    endtask

    task CheckSnapshot;
        begin
            // STOP has reached the architectural interface; flush only the
            // observer's common two-cycle staging. Further input activity
            // must not alter the captured bank.
            Idle; Idle;
            ExpectedStatus={26'b0,InitialMode,Changed,Error,Abort,Valid,ModelActive};
            ReadOffset=0; #1;
            if(ReadData!==ExpectedStatus) $fatal(1,"FAIL: monitor status %h expected %h",ReadData,ExpectedStatus);
            ReadOffset=1; #1;
            if(ReadData!==32'h205) $fatal(1,"FAIL: physical configuration");
            ReadOffset=2; #1;
            if(ReadData!==Generation) $fatal(1,"FAIL: window generation");
            ReadOffset=3; #1;
            if(ReadData!==(Valid ? SavedGeneration : 0)) $fatal(1,"FAIL: snapshot generation");
            ReadOffset=4; #1;
            if(ReadData!==(Valid ? {16'b0,SavedLast} : 0)) $fatal(1,"FAIL: last raw mask");
            ReadOffset=5; #1;
            if(ReadData!==(Valid ? {16'b0,SavedOr} : 0)) $fatal(1,"FAIL: raw OR mask");
            ReadOffset=6; #1;
            if(ReadData!==(Valid ? {16'b0,SavedOverlap} : 0)) $fatal(1,"FAIL: actual overlap mask");
            ReadOffset=7; #1;
            if(ReadData!==`ROS_PROFILE_VERSION) $fatal(1,"FAIL: layout version");
            for(Counter=0;Counter<28;Counter=Counter+1)
            begin
                ReadOffset=8+Counter*2; #1; Low=ReadData;
                ReadOffset=9+Counter*2; #1; Got={ReadData,Low};
                if(Got!==(Valid ? Saved[Counter] : 64'b0))
                    $fatal(1,"FAIL: monitor counter %0d got=%h expected=%h",Counter,Got,Saved[Counter]);
                Checks=Checks+1;
            end
        end
    endtask

    task RandomEvents;
        reg C0,C1,I0,I1,Pair;
        reg [3:0] Raw;
        reg [4:0] PairRaw;
        begin
            Rng=Rng^(Rng<<13); Rng=Rng^(Rng>>17); Rng=Rng^(Rng<<5);
            C0=Rng[0]; C1=C0 && Rng[1]; I0=Rng[2]; I1=I0 && Rng[3];
            Raw=Rng[7:4]; Pair=I0 && !I1 && Rng[8]; PairRaw=Rng[13:9]&{5{Pair}};
            NextEvents=0;
            NextEvents[0]=1; NextEvents[1]=C0; NextEvents[2]=C1;
            NextEvents[3]=C0 && C1; NextEvents[4]=C0^C1; NextEvents[5]=!C0 && !C1;
            NextEvents[6]=I0; NextEvents[7]=I1; NextEvents[8]=I1;
            NextEvents[9]=C0 && Rng[14]; NextEvents[10]=C0 && !Rng[14] && Rng[15];
            NextEvents[11]=Rng[16];
            if(!I0)
            begin
                if(Raw[0]) NextEvents[12]=1;
                else if(Raw[1]) NextEvents[13]=1;
                else if(Raw[2]) NextEvents[14]=1;
                else if(Raw[3]) NextEvents[15]=1;
                else NextEvents[16]=1;
            end
            if(Pair)
            begin
                if(PairRaw[4]) NextEvents[21]=1;
                else if(PairRaw[0]) NextEvents[17]=1;
                else if(PairRaw[1]) NextEvents[18]=1;
                else if(PairRaw[2]) NextEvents[19]=1;
                else if(PairRaw[3]) NextEvents[20]=1;
                else NextEvents[22]=1;
            end
            NextEvents[26:23]=Raw;
            NextMask={3'b0,PairRaw,4'b0,Raw};
            NextEvents[27]=(NextMask!=0) && ((NextMask&(NextMask-16'd1))!=0);
        end
    endtask

    initial
    begin
        Checks=0; Rng=32'h1234abcd; ModelReset;
        repeat(3) @(negedge clk);
        reset=0;
        CheckSnapshot;
        for(Window=0;Window<4;Window=Window+1)
        begin
            Tick(28'hfffffff,16'hffff,1,1,1,0,1);
            for(Cycle=0;Cycle<1000;Cycle=Cycle+1)
            begin
                RandomEvents;
                Tick(NextEvents,NextMask,Cycle==10,Window==1 ? 3 : 1,
                     Cycle==10 ? 4'b0010 : 4'b0,0,Window==2 && Cycle>50 ? 0 : 1);
                if(Cycle==20)
                begin
                    ReadOffset=8; #1;
                    if(ReadData!==0 || !DUT.Active || DUT.SnapshotValid)
                        $fatal(1,"FAIL: active window exposed a nonfrozen counter");
                end
            end
            if(Window==1) Tick(28'h10021,0,1,3,1,0,1); // zero retire, blocked-other
            Tick(28'hfffffff,16'hffff,Window!=3,2,1,Window==3,1);
            CheckSnapshot;
            Idle; Idle; CheckSnapshot; // frozen snapshots survive later activity
            if(Saved[0]!=(Window==1 ? 1001 : 1000))
                $fatal(1,"FAIL: window included a START/STOP boundary");
            if(Saved[1]+Saved[2]!==Saved[4]+(Saved[3]<<1) ||
               Saved[0]!==Saved[3]+Saved[4]+Saved[5] ||
               Saved[2]!==Saved[3] ||
               Saved[0]-Saved[6]!==Saved[12]+Saved[13]+Saved[14]+Saved[15]+Saved[16])
                $fatal(1,"FAIL: counter conservation identities");
        end
        Tick(0,0,1,4,1,0,1); CheckSnapshot; // CLEAR invalidates previous snapshot

        // Wait until START has applied. Two events remain in the monitor
        // pipeline; the reference has already counted both.
        Tick(1,0,1,1,1,0,1);
        Tick(1,0,0,0,0,0,1);
        Tick(1,0,0,0,0,0,1);
        DUT.Counters[0]=64'h00000000fffffffd;
        Model[0]=64'h00000000ffffffff;
        Tick(1,0,0,0,0,0,1);
        Tick(1,0,1,2,1,0,1);
        CheckSnapshot;
        if(Saved[0]!==64'h100000000) $fatal(1,"FAIL: 64-bit carry control");

        @(negedge clk); reset=1; CommandValid=0; ModelReset;
        repeat(2) @(negedge clk);
        reset=0; CheckSnapshot;
        $display("PASS: PerformanceMonitorTB %0d snapshot word-pairs, 4000 random cycles, boundaries/reset/carry",Checks);
        $finish;
    end
endmodule
