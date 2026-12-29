`timescale 1ns / 1ps
// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
module RV32ZbaDecodeTB;
    reg [31:0] Instruction,A,B,Random;
    wire Valid,Write,ValidBase,ReadMem,WriteMem;
    wire [2:0] Mode;
    wire [1:0] SelectA,SelectB;
    wire [3:0] Operation,NextPC;
    wire [31:0] Result;
    integer Shift,Sample,Funct;

    ControlUnit #(.EnableM(1),.EnableZba(1)) Decoder
    (.Instruction(Instruction),.InstructionValid(Valid),.RegisterWriteEnable(Write),
    .ALUDecodeMode(Mode),.ALUOperandASelect(SelectA),.ALUOperandBSelect(SelectB),
    .MemoryReadRequest(ReadMem),.MemoryWriteRequest(WriteMem),.NextPCOperation(NextPC));
    ControlUnit #(.EnableM(1)) Base
    (.Instruction(Instruction),.InstructionValid(ValidBase));
    ALUDecoder ALUDecoder
    (.DecodeMode(Mode),.Funct3(Instruction[14:12]),.Funct7(Instruction[31:25]),.ALUOperation(Operation));
    ALU #(.EnableZba(1)) ALU
    (.OperandA(A),.OperandB(B),.Operation(Operation),.Result(Result));

    initial
    begin
        Random=32'h7892_3321;
        A=0;
        B=0;
        for(Funct=0;Funct<8;Funct=Funct+1)
        begin
            Instruction={7'b0010000,5'd2,5'd1,Funct[2:0],5'd3,7'b0110011};
            #1;
            if(Valid!==(Funct==2 || Funct==4 || Funct==6) || ValidBase!==1'b0)
                $fatal(1,"FAIL Zba legality funct3=%0d",Funct);
        end
        for(Shift=1;Shift<=3;Shift=Shift+1)
        begin
            Instruction[14:12]=Shift*2;
            for(Sample=0;Sample<1024;Sample=Sample+1)
            begin
                Random={Random[30:0],Random[31]^Random[21]^Random[1]^Random[0]};
                A=(Sample==0) ? 32'hffff_ffff : Random;
                B=(Sample==0) ? 32'h8000_0010 : (Random ^ (Random >> 11));
                #1;
                if({Valid,Write,ReadMem,WriteMem,SelectA,SelectB,NextPC}!==12'b110000000000 ||
                   Result!==((A * (32'd1 << Shift))+B))
                    $fatal(1,"FAIL Zba shift=%0d A=%h B=%h result=%h",Shift,A,B,Result);
            end
        end
        $display("PASS: RV32ZbaDecodeTB 3072 arithmetic vectors and 8 funct3 encodings");
        $finish;
    end
endmodule
