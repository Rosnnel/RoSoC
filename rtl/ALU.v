`timescale 1ns / 1ps

module ALU#(parameter Width = 32)(IN1, IN2 , Sel, OUT);

    input [Width-1:0] IN1, IN2;
    input [3:0] Sel;
    output reg [Width-1:0] OUT;

    always@(*)
    begin
        case(Sel)
            4'b0000: OUT = IN1 + IN2; // ADD
            4'b0001: OUT = IN2 - IN1; // SUB
            4'b0010: OUT = IN2 << IN1; // SLL
            4'b0011: OUT = ($signed(IN1) < $signed(IN2)) ? 1 : 0; // SLT
            4'b0100: OUT = ($unsigned(IN1) < $unsigned(IN2)) ? 1 : 0; // SLTU
            4'b0101: OUT = IN1 ^ IN2; // XOR
            4'b0110: OUT = IN2 >> IN1; // SRL
            4'b0111: OUT = $signed(IN2) >>> IN1; // SRA
            4'b1000: OUT = IN1 | IN2; // OR
            4'b1001: OUT = IN1 & IN2; // AND
            4'b1010: OUT = IN1;
            4'b1011: OUT = IN2;
            default: OUT = IN1;
        endcase
    end

endmodule