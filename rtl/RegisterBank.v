`timescale 1ns / 1ps

module RegisterBank #(parameter Width = 32, NREGS = 32)
(clk,RegWr, RS1, RS2, RD, WriteData, Source1, Source2);

    localparam RegLines = $clog2(NREGS);

    input clk, RegWr;
    input [RegLines-1:0] RS1, RS2, RD;
    input [Width-1:0] WriteData;
    output reg [Width-1:0] Source1, Source2;

    reg [Width-1:0] REGFILE [0:NREGS-1];
 
    integer i;
    always @(posedge clk) 
    begin  
        if (RegWr && (RD != 0))
            REGFILE[RD] <= WriteData;
    end

    always @(*)
    begin
        if (RS1 == 0)
            Source1 = 0;
        else if (RegWr && (RD == RS1) && (RD != 0))
            Source1 = WriteData;
        else
            Source1 = REGFILE[RS1];
    end
    always@(*)
    begin
        if (RS2 == 0)
            Source2 = 0;
        else if (RegWr && (RD == RS2) && (RD != 0))
            Source2 = WriteData;
        else
            Source2 = REGFILE[RS2];
    end

endmodule


