`timescale 1ns / 1ps
// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Verificacion privada: configuracion segmentada y publicacion coherente.
module TimingSetupCase #(parameter ClockHz=50000000)(Finished);
    output reg Finished=0;
    reg clk=0,reset=1,Start=0,FastMode=0;
    always #10 clk=~clk;
    reg [15:0] LowCount=0,HighCount=0;
    wire [15:0] LowCycles,HighCycles;
    wire Busy,Done;
    integer Cases=0,Index,Seed;
    reg [15:0] LowTest,HighTest;
    I2CTimingSetup #(.SysClk(ClockHz)) DUT
    (.clk(clk),.reset(reset),.Start(Start),.FastMode(FastMode),
    .LowCount(LowCount),.HighCount(HighCount),.LowCycles(LowCycles),
    .HighCycles(HighCycles),.Busy(Busy),.Done(Done));

    function [15:0] Cycles;
        input [31:0] Nanoseconds;
        reg [63:0] Product;
        begin
            Product=(64'd1*ClockHz*Nanoseconds+999999999)/1000000000;
            Cycles=Product>65535 ? 16'hffff : Product[15:0];
        end
    endfunction
    task Trial;
        input Mode;
        input [15:0] Low,High;
        reg [15:0] ExpectedLow,ExpectedHigh,FloorHigh,Period,OldLow,OldHigh;
        integer Guard;
        begin
            @(negedge clk);
            if(Busy || Done) $fatal(1,"calculator not idle");
            ExpectedLow=Mode ? Cycles(1300) : Cycles(4700);
            if(Low>ExpectedLow) ExpectedLow=Low;
            FloorHigh=Mode ? Cycles(600) : Cycles(4000);
            Period=Mode ? Cycles(2500) : Cycles(10000);
            ExpectedHigh=Period>ExpectedLow ? Period-ExpectedLow : FloorHigh;
            if(ExpectedHigh<FloorHigh) ExpectedHigh=FloorHigh;
            if(ExpectedHigh<High) ExpectedHigh=High;
            OldLow=LowCycles;OldHigh=HighCycles;
            Start=1;FastMode=Mode;LowCount=Low;HighCount=High;
            @(negedge clk);
            Start=0;LowCount=16'h5678;HighCount=16'h1234;FastMode=!Mode;
            Guard=0;
            while(!Done)
            begin
                if(!Busy || LowCycles!==OldLow || HighCycles!==OldHigh)
                    $fatal(1,"partial result or busy failure at %0d Hz",ClockHz);
                @(negedge clk);Guard=Guard+1;
                if(Guard>8) $fatal(1,"calculator timeout");
            end
            if(LowCycles!==ExpectedLow || HighCycles!==ExpectedHigh)
                $fatal(1,"clamp mismatch Hz=%0d low=%0d high=%0d",ClockHz,Low,High);
            Cases=Cases+1;
            @(negedge clk);
            if(Done || Busy) $fatal(1,"Done is not a single cycle");
        end
    endtask
    initial
    begin
        Seed=ClockHz^32'h19a72026;
        repeat(3) @(negedge clk);reset=0;
        Trial(0,0,0);Trial(1,0,0);Trial(0,16'hffff,16'hffff);
        Trial(1,16'hffff,0);Trial(0,Cycles(4700)-1,Cycles(4000)-1);
        Trial(1,Cycles(1300)-1,Cycles(600)-1);
        Trial(0,Cycles(10000),1);Trial(1,Cycles(2500),1);
        for(Index=0;Index<1000;Index=Index+1)
        begin
            LowTest=$random(Seed);HighTest=$random(Seed);
            if(Index%3==0) LowTest=LowTest%600;
            if(Index%5==0) HighTest=HighTest%300;
            Trial(Index%2,LowTest,HighTest);
        end
        @(negedge clk);Start=1;LowCount=16'hffff;HighCount=16'hffff;
        @(negedge clk);Start=0;
        @(negedge clk);reset=1;
        #1;
        if(Busy || Done || LowCycles!==Cycles(6000) || HighCycles!==Cycles(4000))
            $fatal(1,"reset during configuration");
        @(negedge clk);reset=0;
        repeat(6) @(negedge clk);
        if(LowCycles!==Cycles(6000) || HighCycles!==Cycles(4000))
            $fatal(1,"stale publication after reset");
        $display("TIMING_SETUP_PASS clock=%0d cases=%0d",ClockHz,Cases);
        Finished=1;
    end
endmodule

module TimingSetup_TB;
    wire A,B,C,D;
    TimingSetupCase #(.ClockHz(1)) TestA(A);
    TimingSetupCase #(.ClockHz(1000000)) TestB(B);
    TimingSetupCase #(.ClockHz(50000000)) TestC(C);
    TimingSetupCase #(.ClockHz(100000000)) TestD(D);
    initial begin wait(A && B && C && D);$display("TIMING_SETUP_ALL_PASS");$finish;end
    initial begin #1000000;$fatal(1,"global timeout");end
endmodule
