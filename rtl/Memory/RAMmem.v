//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`default_nettype none

module RAMmem #(parameter Depth = 1024, Width = 32, DataFile = "")
(clk,reset,Request,Write,Address,WriteData,ByteEnable,ReadData,Ready,Error);

    input clk,reset,Request,Write;
    input [31:0] Address;
    input [Width-1:0] WriteData;
    input [(Width/8)-1:0] ByteEnable;
    output reg [Width-1:0] ReadData;
    output reg Ready,Error;

    localparam ByteCount = Width/8;
    localparam AddressBits = (Depth > 1) ? $clog2(Depth) : 1;

    reg [Width-1:0] DataMemory [0:Depth-1];
    wire [AddressBits-1:0] WordAddress;
    wire AddressInRange,AddressAligned;

    assign WordAddress = Address[AddressBits+1:2];
    assign AddressInRange = (Address < Depth*ByteCount);
    assign AddressAligned = (Address[1:0] == 2'b00);

    integer i;
    initial
    begin
        for(i=0; i<Depth; i=i+1)
            DataMemory[i] = {Width{1'b0}};
        if(DataFile != "")
            $readmemh(DataFile,DataMemory);
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            ReadData <= {Width{1'b0}};
            Ready <= 1'b0;
            Error <= 1'b0;
        end
        else
        begin
            Ready <= Request;
            Error <= Request && (!AddressInRange || !AddressAligned);

            if(Request && AddressInRange && AddressAligned)
            begin
                ReadData <= DataMemory[WordAddress];

                if(Write)
                begin
                    if(ByteEnable[0]) DataMemory[WordAddress][7:0] <= WriteData[7:0];
                    if(ByteEnable[1]) DataMemory[WordAddress][15:8] <= WriteData[15:8];
                    if(ByteEnable[2]) DataMemory[WordAddress][23:16] <= WriteData[23:16];
                    if(ByteEnable[3]) DataMemory[WordAddress][31:24] <= WriteData[31:24];
                end
            end
        end
    end

endmodule

`default_nettype wire
