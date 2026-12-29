`timescale 1ns / 1ps

// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
// Zbb combinacional. Conteos balanceados y rotador compartido por via.
module BitManipBasicUnit(OperandA,OperandB,Operation,Result);
    input [31:0] OperandA,OperandB;
    input [4:0] Operation;

    output reg [31:0] Result;

    wire [31:0] ReversedBits;
    wire [31:0] CountInput=(Operation==5'd4) ? ReversedBits : OperandA;
    wire [4:0] RotateAmount=(Operation==5'd13) ?
                           (5'b0-OperandB[4:0]) : OperandB[4:0];
    wire [63:0] RotateDouble={OperandA,OperandA} >> RotateAmount;
    wire [1:0] Count2 [0:15];
    wire [2:0] Count4 [0:7];
    wire [3:0] Count8 [0:3];
    wire [4:0] Count16 [0:1];
    wire [5:0] Population={1'b0,Count16[0]}+{1'b0,Count16[1]};
    wire SignedLess=$signed(OperandA)<$signed(OperandB);
    wire UnsignedLess=OperandA<OperandB;
    reg [31:0] CountRemaining;
    reg [5:0] ZeroCount;

    genvar BitIndex,Group;
    generate
        for(BitIndex=0;BitIndex<32;BitIndex=BitIndex+1)
        begin: Reverse
            assign ReversedBits[BitIndex]=OperandA[31-BitIndex];
        end
        for(Group=0;Group<16;Group=Group+1)
        begin: Population2
            assign Count2[Group]={1'b0,OperandA[2*Group]}+
                                {1'b0,OperandA[2*Group+1]};
        end
        for(Group=0;Group<8;Group=Group+1)
        begin: Population4
            assign Count4[Group]={1'b0,Count2[2*Group]}+{1'b0,Count2[2*Group+1]};
        end
        for(Group=0;Group<4;Group=Group+1)
        begin: Population8
            assign Count8[Group]={1'b0,Count4[2*Group]}+{1'b0,Count4[2*Group+1]};
        end
        for(Group=0;Group<2;Group=Group+1)
        begin: Population16
            assign Count16[Group]={1'b0,Count8[2*Group]}+{1'b0,Count8[2*Group+1]};
        end
    endgenerate

    // Busqueda jerarquica 16/8/4/2/1. CTZ reutiliza CLZ con bits invertidos.
    always@(*)
    begin
        CountRemaining=CountInput;
        ZeroCount=6'b0;
        if(CountRemaining[31:16]==16'b0)
        begin
            ZeroCount=ZeroCount+6'd16;
            CountRemaining=CountRemaining << 16;
        end
        if(CountRemaining[31:24]==8'b0)
        begin
            ZeroCount=ZeroCount+6'd8;
            CountRemaining=CountRemaining << 8;
        end
        if(CountRemaining[31:28]==4'b0)
        begin
            ZeroCount=ZeroCount+6'd4;
            CountRemaining=CountRemaining << 4;
        end
        if(CountRemaining[31:30]==2'b0)
        begin
            ZeroCount=ZeroCount+6'd2;
            CountRemaining=CountRemaining << 2;
        end
        if(!CountRemaining[31]) ZeroCount=ZeroCount+6'd1;
        if(CountInput==32'b0) ZeroCount=6'd32;
    end

    always@(*)
    begin
        case(Operation)
            5'd0: Result=OperandA & ~OperandB;
            5'd1: Result=OperandA | ~OperandB;
            5'd2: Result=~(OperandA ^ OperandB);
            5'd3,5'd4: Result={26'b0,ZeroCount};
            5'd5: Result={26'b0,Population};
            5'd6: Result=SignedLess ? OperandA : OperandB;
            5'd7: Result=UnsignedLess ? OperandA : OperandB;
            5'd8: Result=SignedLess ? OperandB : OperandA;
            5'd9: Result=UnsignedLess ? OperandB : OperandA;
            5'd10: Result={{24{OperandA[7]}},OperandA[7:0]};
            5'd11: Result={{16{OperandA[15]}},OperandA[15:0]};
            5'd12: Result={16'b0,OperandA[15:0]};
            5'd13,5'd14,5'd15: Result=RotateDouble[31:0];
            5'd16: Result={{8{|OperandA[31:24]}},{8{|OperandA[23:16]}},
                           {8{|OperandA[15:8]}},{8{|OperandA[7:0]}}};
            5'd17: Result={OperandA[7:0],OperandA[15:8],OperandA[23:16],OperandA[31:24]};
            default: Result=32'b0;
        endcase
    end
endmodule
