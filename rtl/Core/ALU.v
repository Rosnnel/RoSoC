`timescale 1ns / 1ps

module ALU #(parameter Width = 32)(OperandA, OperandB, Operation, Result);

    input [Width-1:0] OperandA, OperandB;
    input [3:0] Operation;
    output reg [Width-1:0] Result;

    always@(*)
    begin
        case(Operation)
            4'b0000: Result = OperandA + OperandB; // ADD
            4'b0001: Result = OperandA - OperandB; // SUB
            4'b0010: Result = OperandA << OperandB[4:0]; // SLL
            4'b0011: Result = ($signed(OperandA) < $signed(OperandB)) ? 1 : 0; // SLT
            4'b0100: Result = (OperandA < OperandB) ? 1 : 0; // SLTU
            4'b0101: Result = OperandA ^ OperandB; // XOR
            4'b0110: Result = OperandA >> OperandB[4:0]; // SRL
            4'b0111: Result = $signed(OperandA) >>> OperandB[4:0]; // SRA
            4'b1000: Result = OperandA | OperandB; // OR
            4'b1001: Result = OperandA & OperandB; // AND
            4'b1010: Result = OperandA; // PASS A
            4'b1011: Result = OperandB; // PASS B
            default: Result = 0;
        endcase
    end

endmodule
