//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

// Two consecutive words are read from separate, single-read synchronous ROMs.
// Word 2n lives in MemoryEven[n], and word 2n+1 in MemoryOdd[n]. A fetch
// starting at an odd word reads the next even-bank entry for slot 1.
module DualIssueInstructionMemory #(
    parameter Depth=4096,
    parameter Width=32,
    parameter InstructionFileEven="",
    parameter InstructionFileOdd=""
)
(clk,reset,Request,ByteAddress,Instruction,InstructionSecond,
 Ready,Error,ErrorSecond);

    localparam AddrLines=$clog2(Depth);
    localparam BankDepth=Depth/2;
    localparam BankAddrLines=$clog2(BankDepth);
    localparam [31:0] SizeBytes=Depth*4;

    input clk,reset,Request;
    input [31:0] ByteAddress;
    output [Width-1:0] Instruction,InstructionSecond;
    output reg Ready,Error,ErrorSecond;

    (* ramstyle = "M9K" *)
    reg [Width-1:0] MemoryEven [0:BankDepth-1];
    (* ramstyle = "M9K" *)
    reg [Width-1:0] MemoryOdd [0:BankDepth-1];
    reg [Width-1:0] EvenReadData,OddReadData;
    reg FirstOdd,FirstValid,SecondValid;

    // Keep Request out of the registered-ROM address incrementer. The
    // speculative read while Request=0 is ignored by the core.
    wire [31:0] ReadByteAddress=Ready ?
                               ByteAddress+32'd8 : ByteAddress;
    wire ReadFirstValid=(ReadByteAddress<SizeBytes) &&
                        (ReadByteAddress[1:0]==2'b00);
    wire ReadSecondValid=ReadFirstValid &&
                         (ReadByteAddress<(SizeBytes-32'd4));
    wire [AddrLines-1:0] ReadWordAddress=ReadByteAddress[AddrLines+1:2];
    wire [BankAddrLines-1:0] ReadBankAddress=
                             ReadWordAddress[AddrLines-1:1];
    wire [BankAddrLines-1:0] ReadEvenAddress=
                             ReadBankAddress+ReadWordAddress[0];

    initial
    begin
        if(InstructionFileEven!="")
            $readmemh(InstructionFileEven,MemoryEven);
        if(InstructionFileOdd!="")
            $readmemh(InstructionFileOdd,MemoryOdd);
    end

    assign Instruction=FirstValid ?
                       (FirstOdd ? OddReadData : EvenReadData) :
                       32'h0000_0013;
    assign InstructionSecond=SecondValid ?
                             (FirstOdd ? EvenReadData : OddReadData) :
                             32'h0000_0013;

    // No enable, reset, or output mux is placed on the memory read ports.
    // This is the one-read-per-bank template required for M9K inference.
    always@(posedge clk)
    begin
        EvenReadData<=MemoryEven[ReadEvenAddress];
        OddReadData<=MemoryOdd[ReadBankAddress];
        FirstOdd<=ReadWordAddress[0];
        FirstValid<=ReadFirstValid;
        SecondValid<=ReadSecondValid;
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Ready<=1'b0;
            Error<=1'b0;
            ErrorSecond<=1'b0;
        end
        else if(Request)
        begin
            Ready<=1'b1;
            Error<=!ReadFirstValid;
            ErrorSecond<=!ReadSecondValid;
        end
        else
        begin
            Ready<=1'b0;
            Error<=1'b0;
            ErrorSecond<=1'b0;
        end
    end

endmodule
