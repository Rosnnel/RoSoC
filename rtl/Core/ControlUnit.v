`timescale 1ns / 1ps

module ControlUnit #(parameter EnableM=0, parameter EnableZba=0, parameter EnableZbb=0)
(Instruction, RegisterWriteEnable, ALUDecodeMode,
ALUOperandASelect, ALUOperandBSelect, WriteBackSourceSelect, MemoryReadRequest,
MemoryWriteRequest, MemoryAccessSize, LoadUnsigned, NextPCOperation,
InstructionValid, EnvironmentCall, Breakpoint,ZbbOperation,ZbbUsesSource2);

    input [31:0] Instruction;
    output reg RegisterWriteEnable, WriteBackSourceSelect;
    output reg MemoryReadRequest, MemoryWriteRequest, LoadUnsigned;
    output reg InstructionValid, EnvironmentCall, Breakpoint;
    output reg [2:0] ALUDecodeMode;
    output reg [1:0] ALUOperandASelect, ALUOperandBSelect, MemoryAccessSize;
    output reg [3:0] NextPCOperation;

    output [4:0] ZbbOperation;
    output ZbbUsesSource2;
    wire ZbbValid;

    ZbbDecoder #(.EnableZbb(EnableZbb)) ZbbDecoder
    (.Instruction(Instruction),.Valid(ZbbValid),.Operation(ZbbOperation),
    .UsesSource2(ZbbUsesSource2));

    wire [6:0] OpCode = Instruction[6:0];
    wire [2:0] Funct3 = Instruction[14:12];
    wire [6:0] Funct7 = Instruction[31:25];

    always@(*)
    begin
        // Safe values used for illegal or unsupported instructions
        RegisterWriteEnable = 1'b0;
        ALUDecodeMode = 3'b001;
        ALUOperandASelect = 2'b00;
        ALUOperandBSelect = 2'b00;
        WriteBackSourceSelect = 1'b1;
        MemoryReadRequest = 1'b0;
        MemoryWriteRequest = 1'b0;
        MemoryAccessSize = 2'b10;
        LoadUnsigned = 1'b0;
        NextPCOperation = 4'b0000;
        InstructionValid = 1'b0;
        EnvironmentCall = 1'b0;
        Breakpoint = 1'b0;

        case(OpCode)
            7'b0110011: // R-Type
            begin
                ALUDecodeMode = 3'b010;
                ALUOperandASelect = 2'b00; // Source Register 1
                ALUOperandBSelect = 2'b00; // Source Register 2
                case(Funct7)
                    7'b0000000:
                    begin
                        InstructionValid = 1'b1; // ADD, SLL, SLT, SLTU, XOR, SRL, OR, AND
                        RegisterWriteEnable = 1'b1;
                    end
                    7'b0100000:
                    begin
                        if((Funct3 == 3'b000) || (Funct3 == 3'b101)) // SUB or SRA
                        begin
                            InstructionValid = 1'b1;
                            RegisterWriteEnable = 1'b1;
                        end
                    end
                    7'b0010000: // Zba RV32: dos registros, resultado entero.
                    begin
                        if(EnableZba && ((Funct3 == 3'b010) ||
                           (Funct3 == 3'b100) || (Funct3 == 3'b110)))
                        begin
                            InstructionValid = 1'b1;
                            RegisterWriteEnable = 1'b1;
                            ALUDecodeMode = 3'b101;
                        end
                    end
                    7'b0000001: // M: result comes from the shared MDU.
                    begin
                        InstructionValid = EnableM != 0;
                        RegisterWriteEnable = EnableM != 0;
                        ALUDecodeMode = 3'b100;
                    end
                    default:
                    begin
                        InstructionValid = 1'b0;
                    end
                endcase
            end
            7'b0010011: // I-Type Arithmetic
            begin
                ALUDecodeMode = 3'b000;
                ALUOperandASelect = 2'b00; // Source Register 1
                ALUOperandBSelect = 2'b01; // Immediate I
                case(Funct3)
                    3'b001: // SLLI
                    begin
                        if(Funct7 == 7'b0000000)
                        begin
                            InstructionValid = 1'b1;
                            RegisterWriteEnable = 1'b1;
                        end
                    end
                    3'b101: // SRLI or SRAI
                    begin
                        if((Funct7 == 7'b0000000) || (Funct7 == 7'b0100000))
                        begin
                            InstructionValid = 1'b1;
                            RegisterWriteEnable = 1'b1;
                        end
                    end
                    default: // ADDI, SLTI, SLTIU, XORI, ORI, ANDI
                    begin
                        InstructionValid = 1'b1;
                        RegisterWriteEnable = 1'b1;
                    end
                endcase
            end
            7'b0000011: // I-Type Load
            begin
                ALUDecodeMode = 3'b011;
                ALUOperandASelect = 2'b00;
                ALUOperandBSelect = 2'b01;
                WriteBackSourceSelect = 1'b0; // Memory Data
                case(Funct3)
                    3'b000:
                    begin
                        MemoryAccessSize = 2'b00; // LB
                        LoadUnsigned = 1'b0;
                        InstructionValid = 1'b1;
                    end
                    3'b001:
                    begin
                        MemoryAccessSize = 2'b01; // LH
                        LoadUnsigned = 1'b0;
                        InstructionValid = 1'b1;
                    end
                    3'b010:
                    begin
                        MemoryAccessSize = 2'b10; // LW
                        LoadUnsigned = 1'b0;
                        InstructionValid = 1'b1;
                    end
                    3'b100:
                    begin
                        MemoryAccessSize = 2'b00; // LBU
                        LoadUnsigned = 1'b1;
                        InstructionValid = 1'b1;
                    end
                    3'b101:
                    begin
                        MemoryAccessSize = 2'b01; // LHU
                        LoadUnsigned = 1'b1;
                        InstructionValid = 1'b1;
                    end
                    default:
                    begin
                        InstructionValid = 1'b0;
                    end
                endcase
                RegisterWriteEnable = InstructionValid;
                MemoryReadRequest = InstructionValid;
            end
            7'b1100111: // I-Type JALR
            begin
                if(Funct3 == 3'b000)
                begin
                    InstructionValid = 1'b1;
                    RegisterWriteEnable = 1'b1;
                    ALUDecodeMode = 3'b001;
                    ALUOperandASelect = 2'b10; // PC + 4
                    ALUOperandBSelect = 2'b01;
                    NextPCOperation = 4'b1000;
                end
            end
            7'b0001111: // FENCE
            begin
                if(Funct3 == 3'b000)
                    InstructionValid = 1'b1;
            end
            7'b0100011: // S-Type Store
            begin
                ALUDecodeMode = 3'b011;
                ALUOperandASelect = 2'b00;
                ALUOperandBSelect = 2'b10; // Immediate S
                case(Funct3)
                    3'b000:
                    begin
                        MemoryAccessSize = 2'b00; // SB
                        InstructionValid = 1'b1;
                    end
                    3'b001:
                    begin
                        MemoryAccessSize = 2'b01; // SH
                        InstructionValid = 1'b1;
                    end
                    3'b010:
                    begin
                        MemoryAccessSize = 2'b10; // SW
                        InstructionValid = 1'b1;
                    end
                    default:
                    begin
                        InstructionValid = 1'b0;
                    end
                endcase
                MemoryWriteRequest = InstructionValid;
            end
            7'b1100011: // B-Type Branch
            begin
                case(Funct3)
                    3'b000:
                    begin
                        NextPCOperation = 4'b0001; // BEQ
                        InstructionValid = 1'b1;
                    end
                    3'b001:
                    begin
                        NextPCOperation = 4'b0010; // BNE
                        InstructionValid = 1'b1;
                    end
                    3'b100:
                    begin
                        NextPCOperation = 4'b0011; // BLT
                        InstructionValid = 1'b1;
                    end
                    3'b101:
                    begin
                        NextPCOperation = 4'b0100; // BGE
                        InstructionValid = 1'b1;
                    end
                    3'b110:
                    begin
                        NextPCOperation = 4'b0101; // BLTU
                        InstructionValid = 1'b1;
                    end
                    3'b111:
                    begin
                        NextPCOperation = 4'b0110; // BGEU
                        InstructionValid = 1'b1;
                    end
                    default:
                    begin
                        InstructionValid = 1'b0;
                    end
                endcase
            end
            7'b0110111: // U-Type LUI
            begin
                InstructionValid = 1'b1;
                RegisterWriteEnable = 1'b1;
                ALUDecodeMode = 3'b100; // Pass Operand B
                ALUOperandASelect = 2'b11; // Zero
                ALUOperandBSelect = 2'b11; // Immediate U
            end
            7'b0010111: // U-Type AUIPC
            begin
                InstructionValid = 1'b1;
                RegisterWriteEnable = 1'b1;
                ALUDecodeMode = 3'b011;
                ALUOperandASelect = 2'b01; // Current PC
                ALUOperandBSelect = 2'b11; // Immediate U
            end
            7'b1101111: // J-Type JAL
            begin
                InstructionValid = 1'b1;
                RegisterWriteEnable = 1'b1;
                ALUDecodeMode = 3'b001;
                ALUOperandASelect = 2'b10; // PC + 4
                ALUOperandBSelect = 2'b00;
                NextPCOperation = 4'b0111;
            end
            7'b1110011: // SYSTEM
            begin
                case(Instruction)
                    32'h00000073: // ECALL
                    begin
                        InstructionValid = 1'b1;
                        EnvironmentCall = 1'b1;
                    end
                    32'h00100073: // EBREAK
                    begin
                        InstructionValid = 1'b1;
                        Breakpoint = 1'b1;
                    end
                    default:
                    begin
                        InstructionValid = 1'b0;
                    end
                endcase
            end
            default:
            begin
                InstructionValid = 1'b0;
            end
        endcase
        if(ZbbValid)
        begin
            InstructionValid=1'b1;
            RegisterWriteEnable=1'b1;
            ALUDecodeMode=3'b110;
            ALUOperandASelect=2'b00;
            ALUOperandBSelect=(OpCode==7'b0010011) ? 2'b01 : 2'b00;
        end

    end

endmodule
