`timescale 1ns / 1ps
// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
module RV32ZbbUnitTB;
    reg [127:0] Vectors [0:9719];
    reg [35:0] Encodings [0:65535];
    reg [31:0] Instruction,OperandA,OperandB;
    wire Valid,DisabledValid,UsesSource2;
    wire [4:0] Operation;
    wire [31:0] Result;
    integer Index;
    ZbbDecoder #(.EnableZbb(1)) Decode
    (.Instruction(Instruction),.Valid(Valid),.Operation(Operation),.UsesSource2(UsesSource2));
    ZbbDecoder #(.EnableZbb(0)) Disabled
    (.Instruction(Instruction),.Valid(DisabledValid),.Operation(),.UsesSource2());
    BitManipBasicUnit Execute
    (.OperandA(OperandA),.OperandB(OperandB),.Operation(Operation),.Result(Result));
    initial
    begin
        $readmemh("artifacts/zbb/vectors.mem",Vectors);
        $readmemh("artifacts/zbb/legality.mem",Encodings);
        for(Index=0;Index<9720;Index=Index+1)
        begin
            {Instruction,OperandA,OperandB}=Vectors[Index][127:32];
            #1;
            if(!Valid || DisabledValid || Result!==Vectors[Index][31:0])
                $fatal(1,"FAIL Zbb vector %0d instruction=%h result=%h expected=%h",Index,Instruction,Result,Vectors[Index][31:0]);
            if(UsesSource2!==((Instruction[6:0]==7'h33) && Operation!=5'd12))
                $fatal(1,"FAIL Zbb source metadata");
        end
        for(Index=0;Index<65536;Index=Index+1)
        begin
            Instruction=Encodings[Index][31:0];
            #1;
            if(Valid!==Encodings[Index][32] || DisabledValid)
                $fatal(1,"FAIL Zbb encoding %h",Instruction);
        end
        $display("PASS: RV32ZbbUnitTB 9720 vectors, 65536 encodings and disabled decode");
        $finish;
    end
endmodule
