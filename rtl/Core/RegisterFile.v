`timescale 1ns / 1ps

module RegisterFile #(parameter Width = 32, NREGS = 32)
(clk, WriteEnable, SourceRegister1, SourceRegister2, DestinationRegister,
WriteData, SourceData1, SourceData2);

    localparam RegLines = $clog2(NREGS);

    input clk, WriteEnable;
    input [RegLines-1:0] SourceRegister1, SourceRegister2, DestinationRegister;
    input [Width-1:0] WriteData;
    output reg [Width-1:0] SourceData1, SourceData2;

    reg [Width-1:0] Registers [0:NREGS-1];

    always@(posedge clk)
    begin
        if(WriteEnable && (DestinationRegister != 0))
            Registers[DestinationRegister] <= WriteData;
    end

    always@(*)
    begin
        SourceData1 = (SourceRegister1 == 0) ? 0 : Registers[SourceRegister1];
        SourceData2 = (SourceRegister2 == 0) ? 0 : Registers[SourceRegister2];
    end

endmodule
