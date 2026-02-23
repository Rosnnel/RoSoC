`timescale 1ns / 1ps

module ControlUnit(OpCode,Funct3,RegWr,ALUOp,PCOp,SELMux1,RD,WR,
MemEn,SELMux2,size,sign,SELMux4);

input [6:0] OpCode;
input [2:0] Funct3;
output reg [3:0] PCOp;
output reg [2:0] ALUOp;
output reg [1:0] size,SELMux1,SELMux4;
output reg RegWr,SELMux2,RD,WR,MemEn,sign;

always@(*)
begin
    case(OpCode)
        7'b0110011:         // R-type
        begin
            RegWr = 1'b1;
            SELMux1 = 2'b00;
            ALUOp = 3'b010;
            SELMux2 = 1'b1;
            RD = 1'b0;
            WR = 1'b0;
            sign = 1'b1;
            size = 2'b00; 
            SELMux4 = 2'b01;
            PCOp = 4'b0000;
            MemEn = 1'b0;
        end
        7'b0010011:         // I-type (arithmetic)
        begin
            RegWr = 1'b1;
            SELMux1 = 2'b01;
            ALUOp = 3'b000;
            SELMux2 = 1'b1;
            RD = 1'b0;
            WR = 1'b0;
            sign = 1'b1;
            size = 2'b00; 
            SELMux4 = 2'b01;
            PCOp = 4'b0000;
            MemEn = 1'b0;
        end
        7'b0000011:         // I-type (load)
        begin
            case(Funct3)
                3'b000:
                begin
                    size = 2'b00; // LB
                    sign = 1'b1;
                end
                3'b001:
                begin
                    size = 2'b01; // LH
                    sign = 1'b1;
                end
                3'b010:
                begin
                    size = 2'b10; // LW
                    sign = 1'b1;
                end
                3'b100:
                begin
                    size = 2'b00; // LBU
                    sign = 1'b0;
                end
                3'b101:
                begin
                    size = 2'b01; // LHU
                    sign = 1'b0;
                end
                default:
                begin
                    size = 2'b00;
                    sign = 1'b1;
                end
            endcase
            RegWr = 1'b1;
            SELMux1 = 2'b01;
            ALUOp = 3'b011;
            SELMux2 = 1'b0;
            RD = 1'b1;
            WR = 1'b0;
            SELMux4 = 2'b01;
            PCOp = 4'b0000;
            MemEn = 1'b1;
        end
        7'b1100111:         //I-type (JalR)
        begin
            RegWr = 1'b1;
            SELMux1 = 2'b00;
            ALUOp = 3'b001;
            SELMux2 = 1'b1;
            RD = 1'b0;
            WR = 1'b0;
            sign = 1'b1;
            size = 2'b00; 
            SELMux4 = 2'b00;
            PCOp = 4'b1000;
            MemEn = 1'b0;
        end
        7'b0001111:         //I-Type (Fence)
        begin
            RegWr = 1'b0;
            SELMux1 = 2'b01;
            ALUOp = 3'b001;
            SELMux2 = 1'b0;
            RD = 1'b0;
            WR = 1'b0;
            sign = 1'b0;
            size = 2'b00; 
            SELMux4 = 2'b01;
            PCOp = 4'b0000;
            MemEn = 1'b0;
        end
        7'b0100011:         //S-Type (Store)
        begin
            case(Funct3)
                3'b000:
                    size = 2'b00; // SB
                3'b001:
                    size = 2'b01; // SH
                3'b010:
                    size = 2'b10; // SW
                default:
                    size = 2'b10;
            endcase
            sign = 1'b1;
            RegWr = 1'b0;
            SELMux1 = 2'b10;
            ALUOp = 3'b011;
            SELMux2 = 1'b0;
            RD = 1'b0;
            WR = 1'b1;
            sign = 1'b0;
            SELMux4 = 2'b01;
            PCOp = 4'b0000;
            MemEn = 1'b1;
        end
        7'b1100011:         // B-Type (Branch)        
        begin
            case(Funct3)
                4'b0000: // BEQ
                    PCOp = 4'b0001;
                4'b0001: // BNE
                    PCOp = 4'b0010;
                4'b0100: // BLT
                    PCOp = 4'b0011;
                4'b0101: // BGE
                    PCOp = 4'b0100;
                4'b0110: // BLTU
                    PCOp = 4'b0101;
                4'b0111: // BGEU
                    PCOp = 4'b0110;
                default:
                    PCOp = 4'b0000;
            endcase
            RegWr = 1'b0;
            SELMux1 = 2'b00;
            ALUOp = 3'b001;
            SELMux2 = 1'b1;
            RD = 1'b0;
            WR = 1'b0;
            sign = 1'b1;
            size = 2'b00;
            SELMux4 = 2'b01;
            MemEn = 1'b0;
        end
        7'b0110111:         //U-Type (LUI)
        begin
            RegWr = 1'b1;
            SELMux1 = 2'b11;
            ALUOp = 3'b001;
            SELMux2 = 1'b1;
            RD = 1'b0;
            WR = 1'b0;
            sign = 1'b1;
            size = 2'b00; 
            SELMux4 = 2'b10;
            PCOp = 4'b0000;
            MemEn = 1'b0;
        end
        7'b0010111:         //U-Type (AUIPC)
        begin
            RegWr = 1'b1;
            SELMux1 = 2'b11;
            ALUOp = 3'b011;
            SELMux2 = 1'b1;
            RD = 1'b0;
            WR = 1'b0;
            sign = 1'b1;
            size = 2'b00; 
            SELMux4 = 2'b10;
            PCOp = 4'b0000;
            MemEn = 1'b0;
        end
        7'b1101111:     //J-TYPE(JAL)
        begin
            RegWr = 1'b1;
            SELMux1 = 2'b00;
            ALUOp = 3'b001;
            SELMux2 = 1'b1;
            RD = 1'b0;
            WR = 1'b0;
            sign = 1'b1;
            size = 2'b00; 
            SELMux4 = 2'b10;
            PCOp = 4'b0111;
            MemEn = 1'b0;
        end                
        default:
        begin
            RegWr = 1'b0;
            SELMux1 = 2'b00;
            ALUOp = 3'b001;
            SELMux2 = 1'b1;
            RD = 1'b0;
            WR = 1'b0;
            sign = 1'b1;
            size = 2'b00; 
            SELMux4 = 2'b01;
            PCOp = 4'b0000;
            MemEn = 1'b0;
        end
    endcase
end
endmodule

