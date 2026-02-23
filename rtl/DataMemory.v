`timescale 1ns / 1ps

module DataMemory(clk,reset,MemRD,MemWR,MemAddr,MemEn,StartRD,StartWR,MemBusy,Size,Sign);

    input clk,reset,MemEn,StartRD,StartWR,Sign;
    input [1:0] Size;
    input [31:0] MemAddr,MemWR;
    output reg MemBusy;
    output reg [31:0] MemRD;

    reg [31:0] DataMemory [0:1024]; //16KB Data Memory

	/*
    initial 
    begin
        $readmemh("memory.mem", DataMemory);
    end
*/    
    reg [2:0]CS,NS;
    
    localparam Idle = 3'b000,
                ReadReq = 3'b001,
                ReadResp= 3'b010,
                WriteReq = 3'b011,
                WriteResp = 3'b100; 
   

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            CS <= Idle;
        else
            CS <= NS;
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                if(MemEn && StartRD && !StartWR)
                    NS = ReadReq;
                else if(MemEn && StartWR && !StartRD)
                    NS = WriteReq;
                else
                    NS = Idle;
            end
            ReadReq:
                NS = ReadResp;
            ReadResp:
                NS = Idle;
            WriteReq:
                NS = WriteResp;
            WriteResp:
                NS = Idle;
            default:
                NS = Idle;
        endcase
    end

	 reg WriteSignal, ReadSignal;
    always@(*)
    begin
        case(CS)
            Idle:
				begin
                MemBusy <= (MemEn && (StartRD || StartWR)) ? 1'b1 : 1'b0;
					 WriteSignal <= 1'b0;
					 ReadSignal <= 1'b0;
				end
            ReadReq:
            begin
                MemBusy <= 1'b1;
					 WriteSignal <= 1'b0;
					 ReadSignal <= 1'b1;
            end
            ReadResp:
            begin
                MemBusy <= 1'b0;
					 WriteSignal <= 1'b0;
					 ReadSignal <= 1'b0;
            end
            WriteReq:
            begin
                MemBusy <= 1'b1;
					 WriteSignal <= 1'b1;
					 ReadSignal <= 1'b0;
            end
            WriteResp:
            begin
                MemBusy <= 1'b0;
					 WriteSignal <= 1'b0;
					 ReadSignal <= 1'b0;
            end
            default:
            begin
                MemBusy <= 1'b0;
					 WriteSignal <= 1'b0;
            end
        endcase
    end

    reg [31:0] MemWRAligned;
    always @(*) begin
        case (Size)
            2'b00: MemWRAligned = {24'b0, MemWR[7:0]};   // SB
            2'b01: MemWRAligned = {16'b0, MemWR[15:0]};  // SH
            2'b10: MemWRAligned = MemWR;                 // SW
            default: MemWRAligned = MemWR;
        endcase
    end
   
    wire [31:0] addr_offset;
    
    assign addr_offset = MemAddr - 32'h10000000;
    
    reg [31:0] ram_q;
    wire [11:0] word_addr ;
    assign word_addr = addr_offset[13:2];

    always @(posedge clk) 
    begin
        if (WriteSignal)
            DataMemory[word_addr] <= MemWRAligned;   // SOLO palabra completa
    end

    always@(posedge clk)
	 begin
		  if (ReadSignal)
				ram_q <= DataMemory[word_addr];      // SOLO palabra completa
	 end
		  
    always @(*) 
    begin
        case(CS)
            ReadResp:
            case (Size)
                2'b00: // Byte
                    MemRD = Sign ?
                        {{24{ram_q[7]}}, ram_q[7:0]} :
                        {24'b0, ram_q[7:0]};

                2'b01: // Half
                    MemRD = Sign ?
                        {{16{ram_q[15]}}, ram_q[15:0]} :
                        {16'b0, ram_q[15:0]};

                2'b10: // Word
                    MemRD = ram_q;
                default:
                    MemRD = ram_q;
            endcase
            default: 
                MemRD = ram_q;
        endcase
    end
endmodule