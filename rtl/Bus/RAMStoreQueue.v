//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

// In-order RAM store queue. A RAM load can obtain complete bytes from older
// stores or read RAM ahead of queued stores and merge their pending bytes.
// APB and FENCE still wait for all committed stores to become physical.
module RAMStoreQueue #(
    parameter Depth=4,
    parameter DataDepth=8192
)
(clk,reset,CoreRequest,CoreWrite,CoreAddress,CoreWriteData,
 CoreByteEnable,CoreReadData,CoreReady,CoreError,
 BusRequest,BusWrite,BusAddress,BusWriteData,BusByteEnable,
 BusReadData,BusReady,BusError,Empty,Full,Count,DrainError);

    input clk,reset,CoreRequest,CoreWrite;
    input [31:0] CoreAddress,CoreWriteData;
    input [3:0] CoreByteEnable;
    output [31:0] CoreReadData;
    output CoreReady,CoreError;

    output BusRequest,BusWrite;
    output [31:0] BusAddress,BusWriteData;
    output [3:0] BusByteEnable;
    input [31:0] BusReadData;
    input BusReady,BusError;

    output Empty,Full;
    output [((Depth>1) ? $clog2(Depth+1) : 1)-1:0] Count;
    output reg DrainError;

    localparam PointerWidth=(Depth>1) ? $clog2(Depth) : 1;
    localparam CountWidth=(Depth>1) ? $clog2(Depth+1) : 1;
    localparam Idle=2'b00,Drain=2'b01,Forward=2'b10;

    reg [1:0] CS,NS;
    reg [PointerWidth-1:0] Head,Tail;
    reg [CountWidth-1:0] QueueCount;
    reg [31:0] AddressQueue [0:Depth-1];
    reg [31:0] DataQueue [0:Depth-1];
    reg [3:0] StrobeQueue [0:Depth-1];
    reg [3:0] PendingMask,ReadOverlayMask;
    reg [31:0] PendingData,ReadOverlayData;
    reg ForwardRAMRead;
    wire [31:0] MergedReadData;
    integer SearchIndex,ByteIndex;
    wire [PointerWidth:0] SlotAge [0:Depth-1];
    wire [Depth-1:0] SlotMatch;
    wire [Depth-1:0] ByteMatch [0:3];
    wire [Depth-1:0] YoungestByteMatch [0:3];

    wire LocalRAMStore=CoreRequest && CoreWrite &&
                       (CoreAddress < DataDepth*4) &&
                       (CoreAddress[1:0]==2'b00) &&
                       (CoreByteEnable!=4'b0000);
    wire LocalRAMLoad=CoreRequest && !CoreWrite &&
                      (CoreAddress < DataDepth*4) &&
                      (CoreAddress[1:0]==2'b00) &&
                      (CoreByteEnable!=4'b0000);
    wire LoadFullyCovered=LocalRAMLoad &&
                            ((PendingMask & CoreByteEnable)==CoreByteEnable);
    wire LaunchRAMLoad=LocalRAMLoad && !LoadFullyCovered;
    wire LaunchNonRAM=CoreRequest && !LocalRAMStore &&
                      !LocalRAMLoad && Empty;
    wire SelectDrain=(CS==Drain) ||
                     ((CS==Idle) && !Empty && !LaunchRAMLoad);
    wire Push=LocalRAMStore && (CS!=Forward) && !Full;
    wire Pop=(CS==Drain) && BusReady;

    // Compare physical slots in parallel. The previous dynamic, age-ordered
    // walk placed its index mux and byte-mask priority chain on CoreReady,
    // then on the core's global MEM stall/issue path. A byte is covered by
    // any older queued store; only its data needs youngest-store priority.
    genvar Slot,ByteLane,OtherSlot;
    generate
        for(Slot=0;Slot<Depth;Slot=Slot+1)
        begin: QueueSlotCompare
            localparam [PointerWidth:0] PhysicalSlot=Slot;
            localparam [PointerWidth:0] QueueDepth=Depth;

            assign SlotAge[Slot]=({1'b0,Head}<=PhysicalSlot) ?
                                 PhysicalSlot-{1'b0,Head} :
                                 QueueDepth+PhysicalSlot-{1'b0,Head};
            assign SlotMatch[Slot]=(SlotAge[Slot]<QueueCount) &&
                                   (AddressQueue[Slot][31:2]==
                                    CoreAddress[31:2]);
        end

        for(ByteLane=0;ByteLane<4;ByteLane=ByteLane+1)
        begin: QueueByteCompare
            for(Slot=0;Slot<Depth;Slot=Slot+1)
            begin: QueueByteSlot
                wire [Depth-1:0] YoungerMatch;

                assign ByteMatch[ByteLane][Slot]=
                    SlotMatch[Slot] && StrobeQueue[Slot][ByteLane];
                for(OtherSlot=0;OtherSlot<Depth;OtherSlot=OtherSlot+1)
                begin: QueueYoungerSlot
                    if(OtherSlot==Slot)
                        assign YoungerMatch[OtherSlot]=1'b0;
                    else
                        assign YoungerMatch[OtherSlot]=
                            ByteMatch[ByteLane][OtherSlot] &&
                            (SlotAge[OtherSlot]>SlotAge[Slot]);
                end
                assign YoungestByteMatch[ByteLane][Slot]=
                    ByteMatch[ByteLane][Slot] && !(|YoungerMatch);
            end
        end
    endgenerate

    // Coverage is an OR reduction, independent of store age. The one-hot
    // youngest match selects each forwarded byte without a serial data mux.
    always@(*)
    begin
        PendingMask=4'b0000;
        PendingData=32'b0;
        for(ByteIndex=0;ByteIndex<4;ByteIndex=ByteIndex+1)
        begin
            for(SearchIndex=0;SearchIndex<Depth;SearchIndex=SearchIndex+1)
            begin
                PendingMask[ByteIndex]=PendingMask[ByteIndex] |
                                       ByteMatch[ByteIndex][SearchIndex];
                PendingData[ByteIndex*8 +: 8]=
                    PendingData[ByteIndex*8 +: 8] |
                    ({8{YoungestByteMatch[ByteIndex][SearchIndex]}} &
                     DataQueue[SearchIndex][ByteIndex*8 +: 8]);
            end
        end
    end

    genvar MergeByte;
    generate
        for(MergeByte=0;MergeByte<4;MergeByte=MergeByte+1)
        begin: ReadMerge
            assign MergedReadData[MergeByte*8 +: 8]=
                ReadOverlayMask[MergeByte] ?
                ReadOverlayData[MergeByte*8 +: 8] :
                BusReadData[MergeByte*8 +: 8];
        end
    endgenerate

    assign Count=QueueCount;
    assign Empty=(QueueCount=={CountWidth{1'b0}});
    assign Full=(QueueCount==Depth);

    // An accepted store is architecturally committed at this edge. RAMmem
    // cannot later fault it: range and alignment are checked before Push.
    assign CoreReady=Push ||
                     ((CS!=Forward) && LoadFullyCovered) ||
                     ((CS==Forward) && BusReady);
    assign CoreError=(CS==Forward) && BusReady && BusError;
    assign CoreReadData=((CS!=Forward) && LoadFullyCovered) ?
                        PendingData :
                        (ForwardRAMRead ? MergedReadData : BusReadData);

    assign BusRequest=(CS==Drain) || (CS==Forward) ||
                      ((CS==Idle) &&
                       (!Empty || LaunchRAMLoad || LaunchNonRAM));
    assign BusWrite=SelectDrain ? 1'b1 : CoreWrite;
    assign BusAddress=SelectDrain ? AddressQueue[Head] : CoreAddress;
    assign BusWriteData=SelectDrain ? DataQueue[Head] : CoreWriteData;
    assign BusByteEnable=SelectDrain ? StrobeQueue[Head] : CoreByteEnable;

    always@(posedge clk or posedge reset)
    begin
        if(reset) CS<=Idle;
        else CS<=NS;
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                if(LaunchRAMLoad) NS=Forward;
                else if(!Empty) NS=Drain;
                else if(LaunchNonRAM) NS=Forward;
                else NS=Idle;
            end
            Drain:
            begin
                if(BusReady) NS=Idle;
                else NS=Drain;
            end
            Forward:
            begin
                if(BusReady) NS=Idle;
                else NS=Forward;
            end
            default: NS=Idle;
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Head<={PointerWidth{1'b0}};
            Tail<={PointerWidth{1'b0}};
            QueueCount<={CountWidth{1'b0}};
            DrainError<=1'b0;
            ReadOverlayMask<=4'b0000;
            ReadOverlayData<=32'b0;
            ForwardRAMRead<=1'b0;
        end
        else
        begin
            if(CS==Idle && (LaunchRAMLoad || LaunchNonRAM))
            begin
                ForwardRAMRead<=LaunchRAMLoad;
                ReadOverlayMask<=PendingMask;
                ReadOverlayData<=PendingData;
            end
            if(Push)
            begin
                AddressQueue[Tail]<=CoreAddress;
                DataQueue[Tail]<=CoreWriteData;
                StrobeQueue[Tail]<=CoreByteEnable;
                Tail<=(Tail==Depth-1) ? {PointerWidth{1'b0}} : Tail+1'b1;
            end
            if(Pop)
            begin
                Head<=(Head==Depth-1) ? {PointerWidth{1'b0}} : Head+1'b1;
                if(BusError) DrainError<=1'b1;
            end
            case({Push,Pop})
                2'b10: QueueCount<=QueueCount+1'b1;
                2'b01: QueueCount<=QueueCount-1'b1;
                default: QueueCount<=QueueCount;
            endcase
        end
    end

endmodule
