`timescale 1ns / 1ps

module ALU #(parameter Width = 32, parameter EnableZba = 0, parameter EnableZbb = 0)(OperandA, OperandB, Operation, Result, ZbbOperation);

    input [Width-1:0] OperandA, OperandB;
    input [3:0] Operation;
    input [4:0] ZbbOperation;
    output reg [Width-1:0] Result;

    wire [31:0] ZbbResult;
    generate
        if(EnableZbb)
        begin: WithZbb
            BitManipBasicUnit Zbb
            (.OperandA(OperandA),.OperandB(OperandB),
            .Operation(ZbbOperation),.Result(ZbbResult));
        end
        else
        begin: WithoutZbb
            assign ZbbResult=32'b0;
        end
    endgenerate

    wire [Width-1:0] ZbaResult;

    generate
        if(EnableZba)
        begin: WithZba
            BitManipUnit #(.Width(Width)) BitManip
            (.OperandIndex(OperandA),.OperandBase(OperandB),
            .ShiftSelect(Operation[1:0]),.Result(ZbaResult));
        end
        else
        begin: WithoutZba
            assign ZbaResult={Width{1'b0}};
        end
    endgenerate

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
            4'b1100,4'b1101,4'b1110: Result = ZbaResult;
            4'b1111: Result = ZbbResult;
            default: Result = {Width{1'b0}};
        endcase
    end

endmodule
