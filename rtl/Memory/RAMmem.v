//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

module RAMmem #(
    parameter Depth = 8192,
    parameter Width = 32,
    parameter DataFile0 = "",
    parameter DataFile1 = "",
    parameter DataFile2 = "",
    parameter DataFile3 = ""
)
(clk,reset,Request,Write,Address,WriteData,ByteEnable,ReadData,Ready,Error);

    input clk,reset,Request,Write;
    input [31:0] Address;
    input [Width-1:0] WriteData;
    input [(Width/8)-1:0] ByteEnable;
    output [Width-1:0] ReadData;
    output reg Ready,Error;

    localparam ByteCount = Width/8;
    localparam AddressBits = (Depth > 1) ? $clog2(Depth) : 1;

    wire [AddressBits-1:0] WordAddress;
    wire AddressInRange,AddressAligned;
    wire MemoryAccess;
    wire [Width-1:0] MemoryReadData;

    assign WordAddress = Address[AddressBits+1:2];
    assign AddressInRange = (Address < Depth*ByteCount);
    assign AddressAligned = (Address[1:0] == 2'b00);
    assign MemoryAccess = Request && AddressInRange && AddressAligned;
    assign ReadData = MemoryReadData;

    /*
     * One native synchronous 8-bit memory per byte lane avoids the multiple
     * write-port interpretation that Quartus gives partial writes to a single
     * packed 32-bit array. At Width=32 these four banks infer four M9Ks.
     */
    genvar ByteIndex;
    generate
        for(ByteIndex=0; ByteIndex<ByteCount; ByteIndex=ByteIndex+1)
        begin: ByteBanks
            RAMByteBank #(.Depth(Depth),
            .InitializationFile(ByteIndex == 0 ? DataFile0 :
                                ByteIndex == 1 ? DataFile1 :
                                ByteIndex == 2 ? DataFile2 : DataFile3)) DataMemoryByte
            (.clk(clk),
            .WriteEnable(MemoryAccess && Write && ByteEnable[ByteIndex]),
            .Address(WordAddress),
            .WriteData(WriteData[ByteIndex*8 +: 8]),
            .ReadData(MemoryReadData[ByteIndex*8 +: 8]));
        end
    endgenerate

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Ready <= 1'b0;
            Error <= 1'b0;
        end
        else
        begin
            Ready <= Request;
            Error <= Request && (!AddressInRange || !AddressAligned);

        end
    end

endmodule

