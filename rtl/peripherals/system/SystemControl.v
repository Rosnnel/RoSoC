`timescale 1ns / 1ps
`default_nettype none

// Read-only identification and exception telemetry, plus one software scratch
// register. All registers are naturally aligned 32-bit APB4 locations.
module SystemControl #(parameter SoCIdentifier = 32'h5253_4431,
                       parameter SoCVersion = 32'h0001_0000)
(PCLK,PRESET,PSEL,PENABLE,PWRITE,PADDR,PWDATA,PSTRB,PRDATA,PREADY,
 PSLVERR,TrapValid,TrapCause,TrapPC,TrapValue);

    input PCLK,PRESET,PSEL,PENABLE,PWRITE,TrapValid;
    input [31:0] PADDR,PWDATA,TrapCause,TrapPC,TrapValue;
    input [3:0] PSTRB;
    output PREADY,PSLVERR;
    output reg [31:0] PRDATA;

    wire Access = PSEL && PENABLE;
    wire [7:0] Offset = PADDR[7:0];
    wire Aligned = (PADDR[1:0] == 2'b00);
    wire ValidAddress = (Offset == 8'h00) || (Offset == 8'h04) ||
                        (Offset == 8'h08) || (Offset == 8'h0C) ||
                        (Offset == 8'h10) || (Offset == 8'h14) ||
                        (Offset == 8'h18);
    wire WritableAddress = (Offset == 8'h18);

    reg [31:0] Scratch;
    integer ByteIndex;

    assign PREADY = Access;
    assign PSLVERR = Access && (!Aligned || !ValidAddress ||
                      (PWRITE && !WritableAddress));

    always@(posedge PCLK or posedge PRESET)
    begin
        if(PRESET)
            Scratch <= 32'b0;
        else if(Access && PWRITE && !PSLVERR)
            for(ByteIndex = 0; ByteIndex < 4; ByteIndex = ByteIndex + 1)
                if(PSTRB[ByteIndex])
                    Scratch[ByteIndex*8 +: 8] <= PWDATA[ByteIndex*8 +: 8];
    end

    always@(*)
    begin
        case(Offset)
            8'h00: PRDATA = SoCIdentifier;
            8'h04: PRDATA = SoCVersion;
            8'h08: PRDATA = {31'b0, TrapValid};
            8'h0C: PRDATA = TrapCause;
            8'h10: PRDATA = TrapPC;
            8'h14: PRDATA = TrapValue;
            8'h18: PRDATA = Scratch;
            default: PRDATA = 32'b0;
        endcase
    end

endmodule

`default_nettype wire
