`timescale 1ns / 1ps

module ALUDecoder(ALUOp, Funct3, Funct7, OpDecoded);

    input Funct7;
    input [2:0] ALUOp;
    input [2:0] Funct3;
    output reg [3:0] OpDecoded;

    always@(*)
    begin
        case(ALUOp)
            3'b000:
            begin
                case(Funct3)
                    3'b000: OpDecoded = 4'b0000; // ADD
                    3'b001: OpDecoded = 4'b0010; // SLL
                    3'b010: OpDecoded = 4'b0011; // SLT
                    3'b011: OpDecoded = 4'b0100; // SLTU
                    3'b100: OpDecoded = 4'b0101; // XOR
                    3'b101: OpDecoded = 4'b0110; // SRL
                    3'b110: OpDecoded = 4'b1000; // OR
                    3'b111: OpDecoded = 4'b1001; // AND
                    default: OpDecoded = 4'b0000;
                endcase
            end
            3'b001: OpDecoded = 4'b1010;
            3'b010:
            begin
                case(Funct7)
                    1'b0:
                    begin
                        case(Funct3)
                            3'b000: OpDecoded = 4'b0000; // ADD
                            3'b001: OpDecoded = 4'b0010; // SLL
                            3'b010: OpDecoded = 4'b0011; // SLT
                            3'b011: OpDecoded = 4'b0100; // SLTU
                            3'b100: OpDecoded = 4'b0101; // XOR
                            3'b101: OpDecoded = 4'b0110; // SRL
                            3'b110: OpDecoded = 4'b1000; // OR
                            3'b111: OpDecoded = 4'b1001; // AND
                            default: OpDecoded = 4'b0000;
                        endcase
                    end
                    1'b1:
                    begin
                        case(Funct3)
                            3'b000: OpDecoded = 4'b0001; // SUB
                            3'b101: OpDecoded = 4'b0111; // SRA
                            default: OpDecoded = 4'b0000;
                        endcase
                    end
                endcase
            end
            3'b011: OpDecoded = 4'b0000;
            3'b100: OpDecoded = 4'b1011;
            default: OpDecoded = 4'b0000;
        endcase
    end

endmodule
