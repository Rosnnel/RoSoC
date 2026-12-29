//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`timescale 1ns / 1ps

module RV32IMDecodeTB;
    reg [31:0] Instruction;
    wire ValidI,ValidIM,WriteI,WriteIM,ReadIM,StoreIM,CallIM,BreakIM,WBIM;
    wire [1:0] OperandA,OperandB;
    wire [3:0] NextPC;
    integer Funct7,Funct3,Checks;
    reg ExpectedI,ExpectedIM;

    ControlUnit #(.EnableM(0)) Base
    (.Instruction(Instruction),.InstructionValid(ValidI),.RegisterWriteEnable(WriteI));
    ControlUnit #(.EnableM(1)) Extended
    (.Instruction(Instruction),.InstructionValid(ValidIM),.RegisterWriteEnable(WriteIM),
    .MemoryReadRequest(ReadIM),.MemoryWriteRequest(StoreIM),
    .EnvironmentCall(CallIM),.Breakpoint(BreakIM),.WriteBackSourceSelect(WBIM),
    .ALUOperandASelect(OperandA),.ALUOperandBSelect(OperandB),.NextPCOperation(NextPC));

    initial
    begin
        Checks=0;
        for(Funct7=0;Funct7<128;Funct7=Funct7+1)
            for(Funct3=0;Funct3<8;Funct3=Funct3+1)
            begin
                Instruction={Funct7[6:0],5'd2,5'd1,Funct3[2:0],5'd3,7'b0110011};
                ExpectedI=(Funct7==0) || (Funct7==32 && (Funct3==0 || Funct3==5));
                ExpectedIM=ExpectedI || Funct7==1;
                #1;
                if(ValidI!==ExpectedI || ValidIM!==ExpectedIM ||
                   WriteI!==ExpectedI || WriteIM!==ExpectedIM)
                    $fatal(1,"FAIL: R-type decode f7=%0d f3=%0d",Funct7,Funct3);
                if(Funct7==1 && (ReadIM || StoreIM || CallIM || BreakIM ||
                   !WBIM || OperandA!=0 || OperandB!=0 || NextPC!=0))
                    $fatal(1,"FAIL: M has nonarithmetic side effects");
                Checks=Checks+1;
            end
        $display("PASS: RV32IMDecodeTB %0d encodings with I/IM configuration",Checks);
        $finish;
    end
endmodule
