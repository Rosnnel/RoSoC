`timescale 1ns / 1ps
`default_nettype none

module InstructionMemory #(
    parameter Depth = 4096,
    parameter Width = 32,
    parameter InstructionFile = ""
)(
    Request,
    ByteAddress,
    Instruction,
    Ready,
    Error
);

    localparam AddrLines = $clog2(Depth);
    localparam [31:0] SizeBytes = Depth * 4;

    input Request;
    input [31:0] ByteAddress;
    output [Width-1:0] Instruction;
    output Ready, Error;

    reg [Width-1:0] Memory [0:Depth-1];
    integer Index;
    wire AddressInRange = (ByteAddress < SizeBytes);
    wire AddressAligned = (ByteAddress[1:0] == 2'b00);
    wire [AddrLines-1:0] WordAddress = ByteAddress[AddrLines+1:2];

    initial
    begin
        for(Index = 0; Index < Depth; Index = Index + 1)
            Memory[Index] = 32'h0000_0013;
        if(InstructionFile != "")
            $readmemh(InstructionFile, Memory);
    end

    assign Ready = Request;
    assign Error = Request && (!AddressInRange || !AddressAligned);
    assign Instruction = (Request && AddressInRange && AddressAligned) ?
                         Memory[WordAddress] : 32'h0000_0013;

endmodule

`default_nettype wire
