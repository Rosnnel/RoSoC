`timescale 1ns / 1ps

module PipelinedRV32I(clk,reset,PREADY,PRDATA,PSELx,PENABLE,PWRITE,
PADDR,PWDATA,PSTRB);

    input clk,reset,PREADY;
    input [31:0]PRDATA;
    output [31:0] PWDATA;
    output [15:0]PADDR;
    output [3:0] PSTRB;
    output [3:0]PSELx;
    output PENABLE,PWRITE;

    //ID Stage

    //Program Counter 
    reg [31:0] NextPC;
    wire [31:0] CurrentPC;
    wire StallFlg;
    PC #(.Width(32)) PC
    (.clk(clk), .reset(reset), .Stall(StallFlg), .NextPC(NextPC), .CurrentPC(CurrentPC));
    //////////

    //Instruction Memory 
    wire [31:0] InstructionOut;
    InstructionMemory #(.depth(1024), .Width(32)) InstructionMemory
    (.RDAddress(CurrentPC), .Instruction(InstructionOut));
    //////////
	 
	 
    //Decoded Instruction Fields
    wire Funct7 = InstructionOut [30];
    wire [2:0]Funct3 = InstructionOut[14:12];
    wire[4:0] RS1 = InstructionOut[19:15],
              RS2 = InstructionOut[24:20],
              RD = InstructionOut[11:7];
    wire [6:0]OpCode = InstructionOut[6:0];
    wire [11:0]Imm1 = InstructionOut[31:20],
               Imm2 = {InstructionOut[31:25],InstructionOut[11:7]},
               Imm3 = {InstructionOut[31],InstructionOut[30:25],InstructionOut[11:8],
                       InstructionOut[7]};
    wire [19:0]Imm4 = InstructionOut[31:12],
               Imm5 = {InstructionOut[31],InstructionOut[30:21],InstructionOut[20],
                       InstructionOut[19:12]};
    //////////////////////////////////////////////////

    //Control Unit
    wire RegWr,SELMux2,MemEn,sign,StartRD,StartWR;
    wire [2:0] ALUOp;
    wire [3:0] PCOp;
    wire [1:0] size,SELMux1,SELMux4;
    ControlUnit ControlUnit
    (.OpCode(OpCode),.Funct3(Funct3),.RegWr(RegWr),.ALUOp(ALUOp),.PCOp(PCOp),.SELMux1(SELMux1),
    .RD(StartRD),.WR(StartWR),.MemEn(MemEn),.SELMux2(SELMux2),.size(size),.sign(sign),.SELMux4(SELMux4));
    ////////////////////////
    
    //Register File
    wire [31:0] Source1, Source2, WriteData;
    reg EXMEMRegWr;
    reg [4:0]EXMEMRD;
    RegisterBank #(.Width(32), .NREGS(32)) REGBANK
    (.clk(clk),.RegWr(EXMEMRegWr),.RS1(RS1),.RS2(RS2),.RD(EXMEMRD),.WriteData(WriteData),
    .Source1(Source1), .Source2(Source2));
    ////////////////////////

    //NextPc Logic
    wire [31:0] PcBranchAdder,NextPCAdder;
    wire JmpSel0, PcSel;
    wire [1:0] JmpSel1;
    reg [31:0] MUXOUT5, MUXOUT6;

    PCController PCController
    (.RS1(Source1),.RS2(Source2),.PCOp(PCOp),.JmpSel0(JmpSel0),
    .JmpSel1(JmpSel1),.PcSel(PcSel));
    
    always@(*)  //MUX5
    begin
        case(JmpSel0)
            1'b0: MUXOUT5 = Source1;
            default: MUXOUT5 = CurrentPC;
        endcase
    end
    always@(*)  //MUX6
    begin
        case(JmpSel1)
            2'b00: MUXOUT6 = {{20{Imm1[11]}},Imm1[11:0]};
            2'b01: MUXOUT6 = {{20{Imm3[11]}},Imm3[11:0]};
            2'b10: MUXOUT6 = {{11{Imm5[19]}}, Imm5[19], Imm5[7:0], Imm5[8], Imm5[18:9], 1'b0};
            default: MUXOUT6 = {{20{Imm1[11]}},Imm1[11:0]};
        endcase
    end

    Adder #(.width(32)) PcBranchAdd
    (.IN1(MUXOUT5), .IN2(MUXOUT6), .OUT(PcBranchAdder));
    
    Adder #(.width(32)) NextPcAdder
    (.IN1(CurrentPC), .IN2(32'd4), .OUT(NextPCAdder));

    always@(*)  //MUX3
    begin
        case(PcSel)
            1'b0: NextPC = {PcBranchAdder[31:1],1'b0};
            default: NextPC = NextPCAdder;
        endcase
    end
    ////////////////////////



    /////IDtoEX Pipeline Registers
    reg IDEXRegWr,IDEXStartRD,IDEXStartWR,IDEXMemEn,IDEXsign,IDEXSELMux2,IDEXFunct7;
    reg [1:0]IDEXSELMux1,IDEXSELMux4,IDEXsize;
    reg [2:0]IDEXALUOp,IDEXFunct3;
    reg [4:0]IDEXRS1,IDEXRS2,IDEXRD;
    reg [11:0]IDEXImm1,IDEXImm2;
    reg [19:0]IDEXImm4;
    reg [31:0]IDEXSource1,IDEXSource2,IDEXCurrentPC,IDEXNextPC;

    always@(posedge clk or posedge reset)
    begin
        if (reset)
        begin
            IDEXRegWr <= 0;
            IDEXFunct7 <= 0;
            IDEXFunct3 <= 0;
            IDEXALUOp <= 0;
            IDEXSELMux1 <= 0;
            IDEXSELMux2 <= 0;
            IDEXStartRD <= 0;
            IDEXStartWR <= 0;
            IDEXMemEn <= 0;
            IDEXsize <= 0;
            IDEXsign <= 0;
            IDEXSELMux4 <= 0;
            IDEXRS1 <= 0;
            IDEXRS2 <= 0;
            IDEXRD <= 0;
            IDEXImm1 <= 0;
            IDEXImm2 <= 0;
            IDEXImm4 <= 0;
            IDEXCurrentPC <= 0;
            IDEXNextPC <= 0; 
            IDEXSource2 <= 0; 
            IDEXSource1 <= 0;
        end
        else if (!StallFlg)
        begin
            IDEXRegWr <= RegWr;
            IDEXFunct7 <= Funct7;
            IDEXFunct3 <= Funct3;
            IDEXALUOp <= ALUOp;
            IDEXSELMux1 <= SELMux1;
            IDEXSELMux2 <= SELMux2;
            IDEXStartRD <= StartRD;
            IDEXStartWR <= StartWR;
            IDEXMemEn <= MemEn;
            IDEXsize <= size;
            IDEXsign <= sign;
            IDEXSELMux4 <= SELMux4;
            IDEXRS1 <= RS1;
            IDEXRS2 <= RS2;
            IDEXRD <= RD;
            IDEXImm1 <= Imm1;
            IDEXImm2 <= Imm2;
            IDEXImm4 <= Imm4;
            IDEXCurrentPC <= CurrentPC;
            IDEXNextPC <= NextPCAdder;    
            IDEXSource2 <= Source2; 
            IDEXSource1 <= Source1;       
        end
    end

    ////EX Stage

    //ALU Logic
    reg [31:0]MUX1OUT,MUX4OUT;
    always@(*)  //MUX1
    begin
        case(IDEXSELMux1)
            2'b00: MUX1OUT = IDEXSource2;
            2'b01: MUX1OUT = {{20{IDEXImm1[11]}},IDEXImm1[11:0]};
            2'b10: MUX1OUT = {{20{IDEXImm2[11]}},IDEXImm2[11:0]};
            2'b11: MUX1OUT = {IDEXImm4[19:0],12'b0};
            default: MUX1OUT = IDEXSource2;
        endcase
    end

    always@(*)  //MUX4
    begin
        case(IDEXSELMux4)
            2'b00: MUX4OUT = IDEXNextPC;
            2'b01: MUX4OUT = IDEXSource1;
            2'b10: MUX4OUT = IDEXCurrentPC;
            default: MUX4OUT = IDEXSource1;
        endcase
    end

    wire [3:0] OpDecoded;
    ALUDecoder ALUDecoder
    (.ALUOp(IDEXALUOp),.Funct3(IDEXFunct3),.Funct7(IDEXFunct7),.OpDecoded(OpDecoded));

    wire [31:0] ALUOUT;
    ALU #(.Width(32))ALU 
    (.IN1(MUX1OUT), .IN2(MUX4OUT), .Sel(OpDecoded), .OUT(ALUOUT));
    ////////////////////////




    //EXtoMEM Pipeline Registers
    reg EXMEMStartRD,EXMEMStartWR,EXMEMMemEn,EXMEMsign,EXMEMSELMux2;
    reg [1:0]EXMEMsize;
    reg [4:0]EXMEMRS1,EXMEMRS2;
    reg [31:0]EXMEMSource2,EXMEMALUOUT;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            EXMEMRegWr <= 0;
            EXMEMStartRD <= 0;
            EXMEMStartWR <= 0;
            EXMEMMemEn <= 0;
            EXMEMsize <= 0;
            EXMEMsign <= 0;
            EXMEMSELMux2 <= 0;
            EXMEMRS1 <= 0;
            EXMEMRS2 <= 0;
            EXMEMRD <= 0;
            EXMEMSource2 <= 0;
            EXMEMALUOUT <= 0;
        end
        else if (!StallFlg)
         begin
            EXMEMRegWr <= IDEXRegWr;
            EXMEMStartRD <= IDEXStartRD;
            EXMEMStartWR <= IDEXStartWR;
            EXMEMMemEn <= IDEXMemEn;
            EXMEMsize <= IDEXsize;
            EXMEMsign <= IDEXsign;
            EXMEMSELMux2 <= IDEXSELMux2;
            EXMEMRS1 <= IDEXRS1;
            EXMEMRS2 <= IDEXRS2;
            EXMEMRD <= IDEXRD;
            EXMEMSource2 <= IDEXSource2;
            EXMEMALUOUT <= ALUOUT;
        end
    end

    //MEM Stage

    //LSU Interface
    wire LSUBusy,WriteMem,APBStart,APBWr,APBRd,APBBusy;
    wire [1:0]APBSel;   
	wire [15:0]word_addr;
    wire [3:0] APBStrb;
    wire [31:0] LSURD,LSUWRAligned,MemRdData,APBDataReceived;

	assign StallFlg = LSUBusy;
 
    LoadStoreUnit LSU(.clk(clk),.reset(reset),.LSURD(LSURD),.WRData(EXMEMSource2),.Addr(EXMEMALUOUT),.MemEn(EXMEMMemEn),
    .StartRD(EXMEMStartRD),.StartWR(EXMEMStartWR),.LSUBusy(LSUBusy),.Size(EXMEMsize),.Sign(EXMEMsign),.WriteMem(WriteMem),
    .word_addr(word_addr),.RDData(MemRdData),.LSUWRAligned(LSUWRAligned),.APBStart(APBStart),
    .APBStrb(APBStrb),
    .APBWr(APBWr),.APBRd(APBRd),.APBBusy(APBBusy),.APBDataReceived(APBDataReceived),.APBSel(APBSel));

    RAMmem RAMmem(.clk(clk),.WriteSignal(WriteMem),.WriteMem(LSUWRAligned),
    .word_addr(word_addr),.MemRdData(MemRdData));

    APBRequester #(.DataWidth(32),.AddrWidth(16),.Slaves(2)) APBReq
    (.PCLK(clk),.reset(reset),.Start(APBStart),.RD(APBRd),.WR(APBWr),.Addr(word_addr),.Sel(APBSel),
    .SendData(LSUWRAligned),.Strb(APBStrb),.PREADY(PREADY),.PRDATA(PRDATA),.PSELx(PSELx),.PENABLE(PENABLE),
    .PWRITE(PWRITE),.PADDR(PADDR),.PWDATA(PWDATA),.PSTRB(PSTRB),.DataReceived(APBDataReceived),.Busy(APBBusy));

    ////////////////////////

    //Write Back MUX
    reg [31:0] MUX2OUT;
    always@(*)  //MUX2
    begin
        case(EXMEMSELMux2)
            1'b0: MUX2OUT = LSURD;
            default: MUX2OUT = EXMEMALUOUT;
        endcase
    end

    assign WriteData = MUX2OUT;   
    
endmodule
