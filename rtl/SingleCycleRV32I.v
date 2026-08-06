`timescale 1ns / 1ps

module SingleCycleRV32I(clk,reset,PREADY,PRDATA,PSELx,PENABLE,PWRITE,
PADDR,PWDATA,PSTRB);

    input clk,reset,PREADY;
    input [31:0]PRDATA;
    output [31:0] PWDATA;
    output [15:0]PADDR;
    output [3:0] PSTRB;
    output [3:0]PSELx;
    output PENABLE,PWRITE;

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
    RegisterBank #(.Width(32), .NREGS(32)) REGBANK
    (.clk(clk),.RegWr(RegWr),.RS1(RS1),.RS2(RS2),.RD(RD),.WriteData(WriteData),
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

    //ALU Logic
    reg [31:0]MUX1OUT,MUX4OUT;
    always@(*)  //MUX1
    begin
        case(SELMux1)
            2'b00: MUX1OUT = Source2;
            2'b01: MUX1OUT = {{20{Imm1[11]}},Imm1[11:0]};
            2'b10: MUX1OUT = {{20{Imm2[11]}},Imm2[11:0]};
            2'b11: MUX1OUT = {Imm4[19:0],12'b0};
            default: MUX1OUT = Source2;
        endcase
    end

    always@(*)  //MUX4
    begin
        case(SELMux4)
            2'b00: MUX4OUT = NextPC;
            2'b01: MUX4OUT = Source1;
            2'b10: MUX4OUT = CurrentPC;
            default: MUX4OUT = Source1;
        endcase
    end

    wire [3:0] OpDecoded;
    ALUDecoder ALUDecoder
    (.ALUOp(ALUOp),.Funct3(Funct3),.Funct7(Funct7),.OpDecoded(OpDecoded));

    wire [31:0] ALUOUT;
    ALU #(.Width(32))ALU 
    (.IN1(MUX1OUT), .IN2(MUX4OUT), .Sel(OpDecoded), .OUT(ALUOUT));
    ////////////////////////

    //LSU Interface
    wire LSUBusy,WriteMem,APBStart,APBWr,APBRd,APBBusy;
    wire [1:0]APBSel;
	wire [15:0]word_addr;
    wire [3:0] APBStrb;
    wire [31:0] LSURD,LSUWRAligned,MemRdData,APBDataReceived;

	assign StallFlg = LSUBusy;
 
    LoadStoreUnit LSU(.clk(clk),.reset(reset),.LSURD(LSURD),.WRData(Source2),.Addr(ALUOUT),.MemEn(MemEn),
    .StartRD(StartRD),.StartWR(StartWR),.LSUBusy(LSUBusy),.Size(size),.Sign(sign),.WriteMem(WriteMem),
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
        case(SELMux2)
            1'b0: MUX2OUT = LSURD;
            default: MUX2OUT = ALUOUT;
        endcase
    end

    assign WriteData = MUX2OUT;   
    
endmodule
