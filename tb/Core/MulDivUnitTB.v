//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`timescale 1ns / 1ps

module MulDivUnitTB;
    reg clk,reset,Request;
    reg [2:0] Operation;
    reg [31:0] OperandA,OperandB;
    wire Busy,Done;
    wire [31:0] Result;
    reg [31:0] Corners [0:9];
    reg [31:0] RandomA,RandomB;
    integer Op,Left,Right,CaseIndex,Seed,Cases,Latency,Cycle,ResetDelay;
    integer MinimumLatency [0:7];
    integer MaximumLatency [0:7];
    integer PerOperation [0:7];

    MulDivUnit DUT
    (.clk(clk),.reset(reset),.Request(Request),.Operation(Operation),
     .OperandA(OperandA),.OperandB(OperandB),.Busy(Busy),.Done(Done),.Result(Result));

    always #5 clk=~clk;

    function [31:0] Reference;
        input [2:0] Kind;
        input [31:0] A,B;
        reg signed [63:0] SignedA,SignedB,SignedProduct;
        reg [63:0] UnsignedProduct;
        begin
            SignedA={{32{A[31]}},A};
            SignedB={{32{B[31]}},B};
            UnsignedProduct={32'b0,A}*{32'b0,B};
            case(Kind)
                3'd0: Reference=UnsignedProduct[31:0];
                3'd1:
                begin SignedProduct=SignedA*SignedB; Reference=SignedProduct[63:32]; end
                3'd2:
                begin SignedProduct=SignedA*$signed({32'b0,B}); Reference=SignedProduct[63:32]; end
                3'd3: Reference=UnsignedProduct[63:32];
                3'd4:
                    if(B==0) Reference=32'hFFFF_FFFF;
                    else if(A==32'h8000_0000 && B==32'hFFFF_FFFF) Reference=A;
                    else Reference=SignedA/SignedB;
                3'd5: Reference=(B==0) ? 32'hFFFF_FFFF : A/B;
                3'd6:
                    if(B==0) Reference=A;
                    else if(A==32'h8000_0000 && B==32'hFFFF_FFFF) Reference=0;
                    else Reference=SignedA%SignedB;
                3'd7: Reference=(B==0) ? A : A%B;
                default: Reference=32'hXXXX_XXXX;
            endcase
        end
    endfunction

    task Run;
        input [2:0] Kind;
        input [31:0] A,B;
        reg [31:0] Expected;
        begin
            Expected=Reference(Kind,A,B);
            @(negedge clk); Request=0;
            @(negedge clk);
            if(Busy || Done) $fatal(1,"FAIL: unit did not return Idle");
            Operation=Kind; OperandA=A; OperandB=B; Request=1;
            Latency=0;
            begin: AwaitDone
                for(Cycle=0;Cycle<40;Cycle=Cycle+1)
                begin
                    @(negedge clk); Latency=Latency+1;
                    if(Done) disable AwaitDone;
                    if(!Busy) $fatal(1,"FAIL: operation disappeared while pending");
                    // A captured transaction must not use changing inputs.
                    OperandA=~A; OperandB=~B; Operation=Kind^3'd7;
                end
                $fatal(1,"FAIL: MulDiv timeout op=%0d",Kind);
            end
            if(!Busy || Result!==Expected)
                $fatal(1,"FAIL: RV32M op=%0d A=%h B=%h got=%h expected=%h latency=%0d",
                       Kind,A,B,Result,Expected,Latency);
            if(Latency<MinimumLatency[Kind]) MinimumLatency[Kind]=Latency;
            if(Latency>MaximumLatency[Kind]) MaximumLatency[Kind]=Latency;
            PerOperation[Kind]=PerOperation[Kind]+1;
            Cases=Cases+1;
            // Retaining Request high cannot re-execute after completion.
            repeat(4)
            begin
                @(negedge clk);
                if(Busy || Done || Result!==Expected)
                    $fatal(1,"FAIL: duplicate response or unstable completed result");
            end
            Request=0;
        end
    endtask

    task Cancel;
        input [2:0] Kind;
        input integer Delay;
        begin
            @(negedge clk); Request=0;
            repeat(2) @(negedge clk);
            OperandA=32'h8123_4567; OperandB=32'd7; Operation=Kind; Request=1;
            repeat(Delay) @(negedge clk);
            reset=1;
            #1;
            if(Busy || Done || Result!==32'b0) $fatal(1,"FAIL: reset did not cancel MDU");
            repeat(3) @(negedge clk);
            reset=0;
            // Old held Request must not restart the transaction after reset.
            repeat(40)
            begin
                @(negedge clk);
                if(Busy || Done) $fatal(1,"FAIL: stale transaction after reset");
            end
            Request=0;
        end
    endtask

    initial
    begin
        clk=0; reset=1; Request=0; Operation=0; OperandA=0; OperandB=0;
        Cases=0; Seed=32'h4D32_17C0;
        Corners[0]=0; Corners[1]=1; Corners[2]=32'hFFFF_FFFF;
        Corners[3]=32'h8000_0000; Corners[4]=32'h7FFF_FFFF;
        Corners[5]=2; Corners[6]=32'hFFFF_FFFE;
        Corners[7]=32'h0001_0000; Corners[8]=32'hFFFF_0000; Corners[9]=32'h8000_0001;
        for(Op=0;Op<8;Op=Op+1)
        begin MinimumLatency[Op]=100; MaximumLatency[Op]=0; PerOperation[Op]=0; end
        repeat(5) @(negedge clk); reset=0;
        for(Op=0;Op<8;Op=Op+1)
            for(Left=0;Left<10;Left=Left+1)
                for(Right=0;Right<10;Right=Right+1)
                    Run(Op[2:0],Corners[Left],Corners[Right]);
        for(CaseIndex=0;CaseIndex<1000;CaseIndex=CaseIndex+1)
        begin
            RandomA=$random(Seed); RandomB=$random(Seed);
            for(Op=0;Op<8;Op=Op+1) Run(Op[2:0],RandomA,RandomB);
        end
        Cancel(3'd0,1); Cancel(3'd1,2);
        for(ResetDelay=0;ResetDelay<=34;ResetDelay=ResetDelay+1)
            Cancel(3'd4,ResetDelay);
        for(Op=0;Op<8;Op=Op+1)
        begin
            if(PerOperation[Op]!=1100) $fatal(1,"FAIL: missing arithmetic coverage");
            $display("MDU_LATENCY,funct3=%0d,cases=%0d,min=%0d,max=%0d",
                     Op,PerOperation[Op],MinimumLatency[Op],MaximumLatency[Op]);
        end
        if(Cases!=8800) $fatal(1,"FAIL: case count");
        $display("PASS: MulDivUnitTB 8800 arithmetic cases and 37 reset cancellations");
        $finish;
    end
endmodule
