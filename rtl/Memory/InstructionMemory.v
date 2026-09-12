`timescale 1ns / 1ps
`default_nettype none

module InstructionMemory #(
    parameter Depth = 4096,
    parameter Width = 32,
    parameter InstructionFile = ""
)(
    clk,
    reset,
    Request,
    ByteAddress,
    Instruction,
    Ready,
    Error
);

    localparam AddrLines = $clog2(Depth);
    localparam [31:0] SizeBytes = Depth * 4;

    input clk,reset,Request;
    input [31:0] ByteAddress;
    output [Width-1:0] Instruction;
    output reg Ready,Error;

    /* Synchronous read and explicit style allow Cyclone IV M9K inference. */
    (* ramstyle = "M9K" *)
    reg [Width-1:0] Memory [0:Depth-1];
    reg [Width-1:0] MemoryInstruction;
    wire AddressInRange = (ByteAddress < SizeBytes);
    wire AddressAligned = (ByteAddress[1:0] == 2'b00);
    wire [AddrLines-1:0] WordAddress = ByteAddress[AddrLines+1:2];

    initial
    begin
        if(InstructionFile != "")
            $readmemh(InstructionFile, Memory);
    end

    assign Instruction = (AddressInRange && AddressAligned) ?
                         MemoryInstruction : 32'h0000_0013;

    /*
     * The core keeps Request asserted and advances ByteAddress only after it
     * observes Ready. Ready is therefore pulsed for one cycle and followed by
     * one low cycle. This prevents the synchronous ROM from accepting the old
     * PC again on the edge in which the processor consumes its response.
     */
    always@(posedge clk)
    begin
        MemoryInstruction <= Memory[WordAddress];
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Ready <= 1'b0;
            Error <= 1'b0;
        end
        else if(Ready && Request)
        begin
            Ready <= 1'b0;
            Error <= 1'b0;
        end
        else if(Request)
        begin
            Ready <= 1'b1;
            Error <= !AddressInRange || !AddressAligned;
        end
        else
        begin
            /* Discard a response cancelled by a redirect or pipeline stall. */
            Ready <= 1'b0;
            Error <= 1'b0;
        end
    end

endmodule

`default_nettype wire
