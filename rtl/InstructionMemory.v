`timescale 1ns / 1ps

module InstructionMemory #(parameter depth=1024, Width=32)
(RDAddress, Instruction);
    
    localparam AddrLines = $clog2(depth);

    input [AddrLines-1:0]RDAddress;
    output [Width-1:0] Instruction;

    reg [Width-1:0] IMEM [0:depth-1];

    initial
    begin
        $readmemh("instructions.mem", IMEM);
    end

    assign Instruction = IMEM[RDAddress[AddrLines-1:2]];


endmodule

