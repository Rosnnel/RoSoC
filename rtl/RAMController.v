`timescale 1ns / 1ps

module RAMController(clk,reset,MemRD,MemWR,MemAddr,MemEn,StartRD,StartWR,
MemBusy,Size,Sign,WriteSignal,word_addr,ram_q,MemWRAligned);

    input clk,reset,MemEn,StartRD,StartWR,Sign;
    input [1:0] Size;
    input [31:0] MemAddr,MemWR,ram_q;
    output [11:0]word_addr;
    output reg MemBusy, WriteSignal;
    output reg [31:0] MemRD,MemWRAligned;


    reg SignReg;
    reg[1:0] SizeReg;   
    reg [31:0] MemAddrReg, MemWRReg;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            MemAddrReg <= 0;
            MemWRReg <= 0;
            SizeReg <= 0;
            SignReg <= 0;
        end
        else
        begin
            if(StartRD || StartWR)
            begin
                MemAddrReg <= MemAddr;
                MemWRReg <= MemWR;
                SizeReg <= Size;
                SignReg <= Sign;
            end
        end
    end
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

	 
    always@(*)
    begin
        case(CS)
            Idle:
				begin
                MemBusy <= (MemEn) ? 1'b1 : 1'b0;
					 WriteSignal <= 1'b0;
				end
            ReadReq:
            begin
               MemBusy <= 1'b1;
					WriteSignal <= 1'b0;
            end
            ReadResp:
            begin
                MemBusy <= 1'b0;
				WriteSignal <= 1'b0;
            end
            WriteReq:
            begin
                MemBusy <= 1'b1;
					 WriteSignal <= 1'b1;
            end
            WriteResp:
            begin
                MemBusy <= 1'b0;
				WriteSignal <= 1'b0;
            end
            default:
            begin
                MemBusy <= 1'b0;
				WriteSignal <= 1'b0;
            end
        endcase
    end

    always @(*) begin
        case (SizeReg)
            2'b00: MemWRAligned = {24'b0, MemWRReg[7:0]};   // SB
            2'b01: MemWRAligned = {16'b0, MemWRReg[15:0]};  // SH
            2'b10: MemWRAligned = MemWRReg;                 // SW
            default: MemWRAligned = MemWRReg;
        endcase
    end
   
    wire [31:0] addr_offset;
    
    assign addr_offset = MemAddrReg - 32'h10000000;
    
    assign word_addr = addr_offset[13:2];

    always @(*) 
    begin
        case(CS)
            ReadResp:
            case (SizeReg)
                2'b00: // Byte
                    MemRD = SignReg ?
                        {{24{ram_q[7]}}, ram_q[7:0]} :
                        {24'b0, ram_q[7:0]};

                2'b01: // Half
                    MemRD = SignReg ?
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