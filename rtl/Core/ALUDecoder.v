`timescale 1ns / 1ps

module ALUDecoder(DecodeMode, Funct3, Funct7, ALUOperation);

    input [2:0] DecodeMode;
    input [2:0] Funct3;
    input [6:0] Funct7;
    output reg [3:0] ALUOperation;

    always@(*)
    begin
        case(DecodeMode)
            3'b000: // I-Type Arithmetic
            begin
                case(Funct3)
                    3'b000: ALUOperation = 4'b0000; // ADDI
                    3'b001: ALUOperation = 4'b0010; // SLLI
                    3'b010: ALUOperation = 4'b0011; // SLTI
                    3'b011: ALUOperation = 4'b0100; // SLTIU
                    3'b100: ALUOperation = 4'b0101; // XORI
                    3'b101: ALUOperation = (Funct7 == 7'b0100000) ? 4'b0111 : 4'b0110; // SRAI / SRLI
                    3'b110: ALUOperation = 4'b1000; // ORI
                    3'b111: ALUOperation = 4'b1001; // ANDI
                    default: ALUOperation = 4'b0000;
                endcase
            end
            3'b001: ALUOperation = 4'b1010; // Pass Operand A
            3'b010: // R-Type
            begin
                case(Funct3)
                    3'b000: ALUOperation = (Funct7 == 7'b0100000) ? 4'b0001 : 4'b0000; // SUB / ADD
                    3'b001: ALUOperation = 4'b0010; // SLL
                    3'b010: ALUOperation = 4'b0011; // SLT
                    3'b011: ALUOperation = 4'b0100; // SLTU
                    3'b100: ALUOperation = 4'b0101; // XOR
                    3'b101: ALUOperation = (Funct7 == 7'b0100000) ? 4'b0111 : 4'b0110; // SRA / SRL
                    3'b110: ALUOperation = 4'b1000; // OR
                    3'b111: ALUOperation = 4'b1001; // AND
                    default: ALUOperation = 4'b0000;
                endcase
            end
            3'b011: ALUOperation = 4'b0000; // ADD
            3'b100: ALUOperation = 4'b1011; // Pass Operand B
            3'b101: // Zba, habilitada por ControlUnit.
            begin
                case(Funct3)
                    3'b010: ALUOperation = 4'b1100; // SH1ADD
                    3'b100: ALUOperation = 4'b1101; // SH2ADD
                    3'b110: ALUOperation = 4'b1110; // SH3ADD
                    default: ALUOperation = 4'b0000;
                endcase
            end
            3'b110: ALUOperation = 4'b1111; // Zbb, selector dedicado registrado.
            default: ALUOperation = 4'b0000;
        endcase
    end

endmodule
