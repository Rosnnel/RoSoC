`timescale 1ns / 1ps

module NextPCController(NextPCOperation, SourceData1, SourceData2,
TakeControlTransfer, TargetBaseIsRegister, TargetImmediateSelect);

    input [3:0] NextPCOperation;
    input [31:0] SourceData1, SourceData2;
    output reg TakeControlTransfer, TargetBaseIsRegister;
    output reg [1:0] TargetImmediateSelect;

    always@(*)
    begin
        case(NextPCOperation)
            4'b1000: // JALR
            begin
                TakeControlTransfer = 1'b1;
                TargetBaseIsRegister = 1'b1;
                TargetImmediateSelect = 2'b00; // Immediate I
            end
            4'b0001: // BEQ
            begin
                TakeControlTransfer = (SourceData1 == SourceData2);
                TargetBaseIsRegister = 1'b0;
                TargetImmediateSelect = 2'b01; // Immediate B
            end
            4'b0010: // BNE
            begin
                TakeControlTransfer = (SourceData1 != SourceData2);
                TargetBaseIsRegister = 1'b0;
                TargetImmediateSelect = 2'b01;
            end
            4'b0011: // BLT
            begin
                TakeControlTransfer = ($signed(SourceData1) < $signed(SourceData2));
                TargetBaseIsRegister = 1'b0;
                TargetImmediateSelect = 2'b01;
            end
            4'b0100: // BGE
            begin
                TakeControlTransfer = ($signed(SourceData1) >= $signed(SourceData2));
                TargetBaseIsRegister = 1'b0;
                TargetImmediateSelect = 2'b01;
            end
            4'b0101: // BLTU
            begin
                TakeControlTransfer = (SourceData1 < SourceData2);
                TargetBaseIsRegister = 1'b0;
                TargetImmediateSelect = 2'b01;
            end
            4'b0110: // BGEU
            begin
                TakeControlTransfer = (SourceData1 >= SourceData2);
                TargetBaseIsRegister = 1'b0;
                TargetImmediateSelect = 2'b01;
            end
            4'b0111: // JAL
            begin
                TakeControlTransfer = 1'b1;
                TargetBaseIsRegister = 1'b0;
                TargetImmediateSelect = 2'b10; // Immediate J
            end
            default: // PC + 4
            begin
                TakeControlTransfer = 1'b0;
                TargetBaseIsRegister = 1'b0;
                TargetImmediateSelect = 2'b01;
            end
        endcase
    end

endmodule
