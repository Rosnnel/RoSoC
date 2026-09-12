//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`default_nettype none

module RAMByteBank #(parameter Depth = 1024)
(clk,WriteEnable,Address,WriteData,ReadData);

    localparam AddressBits = (Depth > 1) ? $clog2(Depth) : 1;

    input clk,WriteEnable;
    input [AddressBits-1:0] Address;
    input [7:0] WriteData;
    output reg [7:0] ReadData;

    /* One synchronous port matches the native Cyclone IV M9K template. */
    (* ramstyle = "M9K" *)
    reg [7:0] DataMemoryData [0:Depth-1];

    always@(posedge clk)
    begin
        if(WriteEnable)
            DataMemoryData[Address] <= WriteData;

        ReadData <= DataMemoryData[Address];
    end

endmodule

`default_nettype wire
