`timescale 1ns / 1ps

// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
// Decode exacto RV32 Zbb. Las operaciones unarias no leen rs2.
module ZbbDecoder #(parameter EnableZbb=0)
(Instruction,Valid,Operation,UsesSource2);
    input [31:0] Instruction;

    output reg Valid,UsesSource2;
    output reg [4:0] Operation;

    always@(*)
    begin
        Valid=1'b0;
        UsesSource2=1'b0;
        Operation=5'b0;
            case(Instruction[6:0])
                7'b0110011:
                begin
                    UsesSource2=1'b1;
                    case({Instruction[31:25],Instruction[14:12]})
                        10'b0100000_111: begin Valid=1'b1; Operation=5'd0; end // ANDN
                        10'b0100000_110: begin Valid=1'b1; Operation=5'd1; end // ORN
                        10'b0100000_100: begin Valid=1'b1; Operation=5'd2; end // XNOR
                        10'b0000101_100: begin Valid=1'b1; Operation=5'd6; end // MIN
                        10'b0000101_101: begin Valid=1'b1; Operation=5'd7; end // MINU
                        10'b0000101_110: begin Valid=1'b1; Operation=5'd8; end // MAX
                        10'b0000101_111: begin Valid=1'b1; Operation=5'd9; end // MAXU
                        10'b0110000_001: begin Valid=1'b1; Operation=5'd13; end // ROL
                        10'b0110000_101: begin Valid=1'b1; Operation=5'd14; end // ROR
                        10'b0000100_100:
                        begin
                            Valid=Instruction[24:20]==5'b0;
                            Operation=5'd12; // ZEXT.H
                            UsesSource2=1'b0;
                        end
                        default: Valid=1'b0;
                    endcase
                end
                7'b0010011:
                begin
                    case(Instruction[14:12])
                        3'b001:
                        begin
                            case(Instruction[31:20])
                                12'h600: begin Valid=1'b1; Operation=5'd3; end // CLZ
                                12'h601: begin Valid=1'b1; Operation=5'd4; end // CTZ
                                12'h602: begin Valid=1'b1; Operation=5'd5; end // CPOP
                                12'h604: begin Valid=1'b1; Operation=5'd10; end // SEXT.B
                                12'h605: begin Valid=1'b1; Operation=5'd11; end // SEXT.H
                                default: Valid=1'b0;
                            endcase
                        end
                        3'b101:
                        begin
                            if(Instruction[31:25]==7'b0110000)
                            begin
                                Valid=1'b1;
                                Operation=5'd15; // RORI, shamt RV32 de cinco bits.
                            end
                            else if(Instruction[31:20]==12'h287)
                            begin
                                Valid=1'b1;
                                Operation=5'd16; // ORC.B
                            end
                            else if(Instruction[31:20]==12'h698)
                            begin
                                Valid=1'b1;
                                Operation=5'd17; // REV8 RV32
                            end
                        end
                        default: Valid=1'b0;
                    endcase
                end
                default: Valid=1'b0;
            endcase
        if(!EnableZbb)
        begin
            Valid=1'b0;
            UsesSource2=1'b0;
            Operation=5'b0;
        end
    end
endmodule
