//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`timescale 1ns / 1ps
`include "RoSCore_Profile.vh"

// Experimental MMIO instrumentation, not CSR/Zicntr. Commands are stores
// committed by the core, not APB setup pulses. Events and commands share a
// staging register; snapshot reads never sample live counters.
module PerformanceMonitor #(
    parameter EnableM=1,
    parameter PhysicalLanes=2
)
(clk,reset,Events,RawMask,CommandValid,CommandData,CommandStrobes,
 TrapValid,SecondIssueEnabled,ReadOffset,ReadData);

    input clk,reset,CommandValid,TrapValid,SecondIssueEnabled;
    input [`ROS_PROFILE_COUNT-1:0] Events;
    input [15:0] RawMask;
    input [31:0] CommandData;
    input [3:0] CommandStrobes;
    input [5:0] ReadOffset;
    output reg [31:0] ReadData;

    localparam [31:0] Config=(EnableM ? 32'd1 : 32'b0) |
                      (PhysicalLanes==2 ? 32'h200 : 32'h100) | 32'd4;

    reg [`ROS_PROFILE_COUNT-1:0] EventStage;
    reg [15:0] RawStage;
    reg CommandStage,TrapStage,ModeStage;
    reg [31:0] CommandDataStage;
    reg [3:0] CommandStrobesStage;
    reg Active,SnapshotValid,Aborted,CommandError,ModeChanged,WindowMode;
    reg [31:0] Generation,SnapshotGeneration;
    reg [63:0] Counters [0:`ROS_PROFILE_COUNT-1];
    wire [63:0] Snapshot [0:`ROS_PROFILE_COUNT-1];
    reg [15:0] LastRaw,RawOr,LastOverlap;
    reg [15:0] SnapshotLastRaw,SnapshotRawOr,SnapshotOverlap;
    integer CounterIndex;

    wire Command=CommandStage && CommandStrobesStage[0];
    wire Start=Command && CommandDataStage==32'd1;
    wire Stop=Command && CommandDataStage==32'd2;
    wire Clear=Command && CommandDataStage==32'd4;
    wire InvalidCommand=Command && !Start && !Stop && !Clear;
    wire [5:0] CounterOffset=ReadOffset-6'd8;
    wire [4:0] ReadCounterIndex=CounterOffset[5:1];

    // STOP freezes every counter at the same edge. Reads are disabled
    // while Active/invalid, so no second 1792-bit storage bank is needed.
    genvar FrozenCounter;
    generate
        for(FrozenCounter=0;FrozenCounter<`ROS_PROFILE_COUNT;FrozenCounter=FrozenCounter+1)
        begin: FrozenSnapshot
            assign Snapshot[FrozenCounter]=Counters[FrozenCounter];
        end
    endgenerate

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            EventStage<={`ROS_PROFILE_COUNT{1'b0}}; RawStage<=16'b0;
            CommandStage<=1'b0; CommandDataStage<=32'b0; CommandStrobesStage<=4'b0;
            TrapStage<=1'b0; ModeStage<=1'b0;
        end
        else
        begin
            EventStage<=Events; RawStage<=RawMask;
            CommandStage<=CommandValid;
            CommandDataStage<=CommandData; CommandStrobesStage<=CommandStrobes;
            TrapStage<=TrapValid; ModeStage<=SecondIssueEnabled;
        end
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Active<=1'b0; SnapshotValid<=1'b0;
            Aborted<=1'b0; CommandError<=1'b0;
            ModeChanged<=1'b0; WindowMode<=1'b0;
            Generation<=32'b0; SnapshotGeneration<=32'b0;
            LastRaw<=16'b0; RawOr<=16'b0; LastOverlap<=16'b0;
            SnapshotLastRaw<=16'b0; SnapshotRawOr<=16'b0; SnapshotOverlap<=16'b0;
            for(CounterIndex=0;CounterIndex<`ROS_PROFILE_COUNT;CounterIndex=CounterIndex+1)
            begin
                Counters[CounterIndex]<=64'b0;
            end
        end
        else if(Start || Clear)
        begin
            Active<=Start;
            SnapshotValid<=1'b0;
            Aborted<=1'b0; CommandError<=1'b0; ModeChanged<=1'b0;
            WindowMode<=Start && ModeStage;
            if(Start) Generation<=Generation+32'd1;
            LastRaw<=16'b0; RawOr<=16'b0; LastOverlap<=16'b0;
            for(CounterIndex=0;CounterIndex<`ROS_PROFILE_COUNT;CounterIndex=CounterIndex+1)
                Counters[CounterIndex]<=64'b0;
        end
        else
        begin
            if(InvalidCommand) CommandError<=1'b1;
            if(Active)
            begin
                if(Stop || TrapStage)
                begin
                    Active<=1'b0;
                    SnapshotValid<=1'b1;
                    Aborted<=TrapStage;
                    SnapshotGeneration<=Generation;
                    SnapshotLastRaw<=LastRaw;
                    SnapshotRawOr<=RawOr;
                    SnapshotOverlap<=LastOverlap;
                end
                else
                begin
                    Counters[0]<=Counters[0]+64'd1;
                    for(CounterIndex=1;CounterIndex<`ROS_PROFILE_COUNT;CounterIndex=CounterIndex+1)
                        if(EventStage[CounterIndex])
                            Counters[CounterIndex]<=Counters[CounterIndex]+64'd1;
                    if(ModeStage!=WindowMode) ModeChanged<=1'b1;
                    LastRaw<=RawStage;
                    RawOr<=RawOr|RawStage;
                    if(EventStage[`ROS_PROFILE_RAW_OVERLAP])
                        LastOverlap<=RawStage;
                end
            end
        end
    end

    always@(*)
    begin
        ReadData=32'b0;
        case(ReadOffset)
            6'd0: ReadData={26'b0,WindowMode,ModeChanged,CommandError,
                           Aborted,SnapshotValid,Active};
            6'd1: ReadData=Config;
            6'd2: ReadData=Generation;
            6'd3: ReadData=SnapshotValid ? SnapshotGeneration : 32'b0;
            6'd4: ReadData=SnapshotValid ? {16'b0,SnapshotLastRaw} : 32'b0;
            6'd5: ReadData=SnapshotValid ? {16'b0,SnapshotRawOr} : 32'b0;
            6'd6: ReadData=SnapshotValid ? {16'b0,SnapshotOverlap} : 32'b0;
            6'd7: ReadData=`ROS_PROFILE_VERSION;
            default:
            begin
                if(SnapshotValid)
                    ReadData=ReadOffset[0] ? Snapshot[ReadCounterIndex][63:32] :
                                            Snapshot[ReadCounterIndex][31:0];
            end
        endcase
    end
endmodule
