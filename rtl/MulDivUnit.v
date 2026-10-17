//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`timescale 1ns / 1ps

// RV32M funct3 selects the operation. Request is accepted once in Idle;
// another request requires a low level to rearm. Busy includes Respond,
// where Result is registered and Done lasts exactly one cycle.
module MulDivUnit
(clk,reset,Request,Operation,OperandA,OperandB,Busy,Done,Result);

    input clk,reset,Request;
    input [2:0] Operation;
    input [31:0] OperandA,OperandB;

    output reg Busy,Done;
    output reg [31:0] Result;

    localparam Idle=3'd0,
               Multiply=3'd1,
               Divide=3'd2,
               Normalize=3'd3,
               Respond=3'd4;

    reg [2:0] CS,NS,OperationReg;
    reg Armed,NegativeQuotient,NegativeRemainder;
    reg [32:0] MultiplyA,MultiplyB,Remainder;
    reg [31:0] Quotient,Divisor;
    reg [5:0] Iteration;

    wire Accept=(CS==Idle) && Request && Armed;
    wire SignedDivide=!Operation[0];
    wire DivideZero=(OperandB==32'b0);
    wire DivideOverflow=SignedDivide && (OperandA==32'h8000_0000) &&
                        (OperandB==32'hFFFF_FFFF);
    wire SignedMultiplyA=(Operation==3'b001) || (Operation==3'b010);
    wire SignedMultiplyB=(Operation==3'b001);
    wire signed [65:0] Product=$signed(MultiplyA)*$signed(MultiplyB);
    wire [32:0] ShiftedRemainder={Remainder[31:0],Quotient[31]};
    wire [32:0] Difference=ShiftedRemainder-{1'b0,Divisor};
    wire QuotientBit=!Difference[32];
    wire [32:0] NextRemainder=QuotientBit ? Difference : ShiftedRemainder;
    wire [31:0] NextQuotient={Quotient[30:0],QuotientBit};
    wire [31:0] UnsignedResult=OperationReg[1] ? Remainder[31:0] : Quotient;
    wire NegateResult=OperationReg[1] ? NegativeRemainder : NegativeQuotient;

    always@(posedge clk or posedge reset)
    begin
        if(reset) CS<=Idle;
        else CS<=NS;
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                if(Accept)
                begin
                    if(!Operation[2]) NS=Multiply;
                    else if(DivideZero || DivideOverflow) NS=Respond;
                    else NS=Divide;
                end
                else NS=Idle;
            end
            Multiply: NS=Respond;
            Divide: NS=(Iteration==6'd31) ? Normalize : Divide;
            Normalize: NS=Respond;
            Respond: NS=Idle;
            default: NS=Idle;
        endcase
    end

    // Moore status: the result is never consumed from a live subtractor.
    always@(*)
    begin
        Busy=1'b1;
        Done=1'b0;
        case(CS)
            Idle: Busy=1'b0;
            Respond: Done=1'b1;
            Multiply,Divide,Normalize: Busy=1'b1;
            default: Busy=1'b0;
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Armed<=1'b0;
            OperationReg<=3'b0;
            MultiplyA<=33'b0;
            MultiplyB<=33'b0;
            Remainder<=33'b0;
            Quotient<=32'b0;
            Divisor<=32'b0;
            Iteration<=6'b0;
            NegativeQuotient<=1'b0;
            NegativeRemainder<=1'b0;
            Result<=32'b0;
        end
        else
        begin
            // A held request during/after reset cannot replay the old work.
            if(!Request) Armed<=1'b1;
            if(Accept)
            begin
                Armed<=1'b0;
                OperationReg<=Operation;
                MultiplyA<={SignedMultiplyA && OperandA[31],OperandA};
                MultiplyB<={SignedMultiplyB && OperandB[31],OperandB};
                NegativeQuotient<=SignedDivide && (OperandA[31]^OperandB[31]);
                NegativeRemainder<=SignedDivide && OperandA[31];
                Quotient<=(SignedDivide && OperandA[31]) ?
                          (~OperandA+32'd1) : OperandA;
                Divisor<=(SignedDivide && OperandB[31]) ?
                         (~OperandB+32'd1) : OperandB;
                Remainder<=33'b0;
                Iteration<=6'b0;
                if(Operation[2] && (DivideZero || DivideOverflow))
                    Result<=Operation[1] ? (DivideZero ? OperandA : 32'b0) :
                            (DivideZero ? 32'hFFFF_FFFF : 32'h8000_0000);
            end
            if(CS==Multiply)
                Result<=(OperationReg==3'b000) ? Product[31:0] : Product[63:32];
            if(CS==Divide)
            begin
                Quotient<=NextQuotient;
                Remainder<=NextRemainder;
                Iteration<=Iteration+6'd1;
            end
            // Sign correction has its own cycle, not a second carry chain
            // appended to the restoring divide's 33-bit subtraction path.
            if(CS==Normalize)
                Result<=NegateResult ? (~UnsignedResult+32'd1) : UnsignedResult;
        end
    end
endmodule
