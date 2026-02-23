`timescale 1ns / 1ps

module RegisterBank #(parameter Width = 32, NREGS = 32)
(clk,RegWr, RS1, RS2, RD, WriteData, Source1, Source2, RegDebugg1, 
DebuggAddr1);

    localparam RegLines = $clog2(NREGS);

    input clk, RegWr;
    input [RegLines-1:0] RS1, RS2, RD, DebuggAddr1;
    input [Width-1:0] WriteData;
    output reg [Width-1:0] Source1, Source2, RegDebugg1;

    reg [Width-1:0] REGFILE [0:NREGS-1];
 
    integer i;
    always @(posedge clk) 
    begin  
        if (RegWr && (RD != 0))
            REGFILE[RD] <= WriteData;
    end

    always @(*)
    begin
        Source1 = (RS1 == 0) ? 0 : REGFILE[RS1];
        Source2 = (RS2 == 0) ? 0 : REGFILE[RS2];
        RegDebugg1 = REGFILE[DebuggAddr1];
    end

endmodule


