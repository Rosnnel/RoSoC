`timescale 1ns / 1ps

module PCController(RS1,RS2,PCOp,JmpSel0,JmpSel1,PcSel);

    input [31:0] RS1,RS2;
    input [3:0] PCOp;
    output reg JmpSel0,PcSel;
    output reg [1:0]JmpSel1;

    always@(*)
    begin
        case(PCOp)
        4'b1000: // JALR
        begin
            JmpSel0 = 1'b0;
            JmpSel1 = 2'b00;
            PcSel = 1'b0;
        end
        4'b0001: // BEQ
        begin
            if(RS1 == RS2)
            begin
                JmpSel0 = 1'b1;
                JmpSel1 = 2'b01;
                PcSel = 1'b0;
            end
            else
            begin
                JmpSel0 = 1'b0;
                JmpSel1 = 2'b00;
                PcSel = 1'b1;
            end
        end
        4'b0010: // BNE
        begin
            if(RS1 != RS2)
            begin
                JmpSel0 = 1'b1;
                JmpSel1 = 2'b01;
                PcSel = 1'b0;
            end
            else
            begin
                JmpSel0 = 1'b0;
                JmpSel1 = 2'b00;
                PcSel = 1'b1;
            end
        end
        4'b0011: // BLT
        begin
            if($signed(RS1) < $signed(RS2))
            begin
                JmpSel0 = 1'b1;
                JmpSel1 = 2'b01;
                PcSel = 1'b0;
            end
            else
            begin
                JmpSel0 = 1'b0;
                JmpSel1 = 2'b00;
                PcSel = 1'b1;
            end
        end
        4'b0100: // BGE
        begin
            if($signed(RS1) >= $signed(RS2))
            begin
                JmpSel0 = 1'b1;
                JmpSel1 = 2'b01;
                PcSel = 1'b0;
            end
            else
            begin
                JmpSel0 = 1'b0;
                JmpSel1 = 2'b00;
                PcSel = 1'b1;
            end
        end
        4'b0101: // BLTU
        begin
            if(RS1 < RS2)
            begin
                JmpSel0 = 1'b1;
                JmpSel1 = 2'b01;
                PcSel = 1'b0;
            end
            else
            begin
                JmpSel0 = 1'b0;
                JmpSel1 = 2'b00;
                PcSel = 1'b1;
            end
        end
        4'b0110:    // BGEU
        begin
            if(RS1 >= RS2)
            begin
                JmpSel0 = 1'b1;
                JmpSel1 = 2'b01;
                PcSel = 1'b0;
            end
            else
            begin
                JmpSel0 = 1'b0;
                JmpSel1 = 2'b00;
                PcSel = 1'b1;
            end
        end
        4'b0111:    //JAL 
        begin
            JmpSel0 = 1'b1;
            JmpSel1 = 2'b10;
            PcSel = 1'b0;
        end
        4'b0000:
        begin // PC + 4
            JmpSel0 = 1'b0;
            JmpSel1 = 2'b00;
            PcSel = 1'b1;
        end
        default:
        begin
            JmpSel0 = 1'b0;
            JmpSel1 = 2'b00;
            PcSel = 1'b1;
        end
        endcase
    end

endmodule