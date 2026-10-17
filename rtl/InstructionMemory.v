`timescale 1ns / 1ps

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
    wire [31:0] SequentialByteAddress = ByteAddress + 32'd4;
    wire StreamAdvance = Ready && Request;
    wire [31:0] ReadByteAddress = StreamAdvance ? SequentialByteAddress :
                                                    ByteAddress;
    wire ReadAddressInRange = (ReadByteAddress < SizeBytes);
    wire ReadAddressAligned = (ReadByteAddress[1:0] == 2'b00);
    wire [AddrLines-1:0] ReadWordAddress =
        ReadByteAddress[AddrLines+1:2];

    initial
    begin
        if(InstructionFile != "")
            $readmemh(InstructionFile, Memory);
    end

    assign Instruction = MemoryInstruction;

    /*
     * The first request pays the native one-cycle synchronous read latency.
     * Once Ready is active, the core consumes the current response and moves
     * ByteAddress by four on the same edge. Reading ByteAddress+4 on that edge
     * keeps the M9K pipeline full and sustains one response per clock without
     * presenting the old instruction twice. A deasserted Request cancels the
     * stream; the next request restarts from its explicit ByteAddress, which
     * also handles branches, traps and memory stalls.
     */
    always@(posedge clk)
    begin
        MemoryInstruction <= ReadAddressInRange && ReadAddressAligned ?
                             Memory[ReadWordAddress] : 32'h0000_0013;
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Ready <= 1'b0;
            Error <= 1'b0;
        end
        else if(Request)
        begin
            Ready <= 1'b1;
            Error <= !ReadAddressInRange || !ReadAddressAligned;
        end
        else
        begin
            /* Discard a response cancelled by a redirect or pipeline stall. */
            Ready <= 1'b0;
            Error <= 1'b0;
        end
    end

endmodule
