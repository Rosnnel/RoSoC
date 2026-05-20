module LoadStoreUnit(clk,reset,LSURD,WRData,Addr,MemEn,StartRD,StartWR,
LSUBusy,Size,Sign,WriteMem,word_addr,RDData,LSUWRAligned,APBStart,APBStrb,
APBWr,APBRd,APBBusy,APBDataReceived,APBSel);

    //////Memory Interface
    input clk,reset,MemEn,StartRD,StartWR,Sign;
    input [1:0] Size;
    input [31:0] Addr,WRData,RDData;
    output [15:0]word_addr;
    output reg LSUBusy, WriteMem;
    output reg [31:0] LSURD,LSUWRAligned;

    //////APB Interface
    output reg APBStart, APBWr, APBRd;
    output reg [3:0] APBStrb;
    output reg [2:0] APBSel;
    input APBBusy;
    input [31:0] APBDataReceived;

    reg SignReg;
    reg[1:0] SizeReg;   
    reg [31:0] AddrReg, WRReg;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            AddrReg <= 0;
            WRReg <= 0;
            SizeReg <= 0;
            SignReg <= 0;
        end
        else
        begin
            if(StartRD || StartWR)
            begin
                AddrReg <= Addr;
                WRReg <= WRData;
                SizeReg <= Size;
                SignReg <= Sign;
            end
        end
    end
    
    
    always @(*) 
    begin
        if (AddrReg >= 32'h1024 && AddrReg <= 32'h1028) //GPIO
            APBSel = 3'b000;
        else if (AddrReg >= 32'h1030 && AddrReg <= 32'h1044) //Timers
            APBSel = 3'b001;
        else if (AddrReg >= 32'h1048 && AddrReg <= 32'h1054) //UART
            APBSel = 3'b010;
        else if (AddrReg >= 32'h105C && AddrReg <= 32'h1078) //PWM
            APBSel = 3'b011;
        else if (AddrReg >= 32'h1080 && AddrReg <= 32'h1088) //ADC
            APBSel = 3'b100;
        else
            APBSel = 3'b111; 
    end

    always@(*)
    begin
        case(Size)
            2'b00: APBStrb = 4'b0001; // SB
            2'b01: APBStrb = 4'b0011; // SH
            2'b10: APBStrb = 4'b1111; // SW
            default: APBStrb = 4'b1111;
        endcase
    end

    reg [3:0]CS,NS;

    localparam Idle = 4'b0000,
                MEMReadReq = 4'b0001,
                MEMReadResp = 4'b0010,
                MEMWriteReq = 4'b0011,
                MEMWriteResp = 4'b0100,
                APBWrReq = 4'b0101,
                APBWrResp = 4'b0110,
                APBRdReq = 4'b0111,
                APBRdResp = 4'b1000; 
    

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
                if(MemEn && StartRD && !StartWR && ((Addr >= 32'h0) && (Addr <= 32'h1000)))
                    NS = MEMReadReq;
                else if(MemEn && StartWR && !StartRD && ((Addr >= 32'h0) && (Addr <= 32'h1000)))
                    NS = MEMWriteReq;
                else if(MemEn && StartWR && !StartRD && (Addr >= 32'h1024) && (Addr <= 32'h1100))
                    NS = APBWrReq;
                else if(MemEn && StartRD && !StartWR && (Addr >= 32'h1024) && (Addr <= 32'h1100))
                    NS = APBRdReq;
                else
                    NS = Idle;
            end
            MEMReadReq:
                NS = MEMReadResp;
            MEMReadResp:
                NS = Idle;
            MEMWriteReq:
                NS = MEMWriteResp;
            MEMWriteResp:
                NS = Idle;
            APBWrReq:
                NS = APBWrResp;
            APBWrResp:
                if (APBBusy)
                    NS = APBWrResp;
                else
                    NS = Idle;
            APBRdReq:
                NS = APBRdResp;
            APBRdResp:
                if (APBBusy)       
                    NS = APBRdResp;
                else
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
                    LSUBusy = (NS != Idle ) ? 1'b1 : 1'b0;
				    WriteMem = 1'b0;
                    APBStart = 1'b0;
                    APBWr = 1'b0;
                    APBRd = 1'b0;
				end
            MEMReadReq:
            begin
                LSUBusy = 1'b1;
				WriteMem = 1'b0;
                APBStart = 1'b0;
                APBWr = 1'b0;
                APBRd = 1'b0;
            end
            MEMReadResp:
            begin
                LSUBusy = 1'b0;
				WriteMem = 1'b0;
                APBStart = 1'b0;
                APBWr = 1'b0;
                APBRd = 1'b0;
            end
            MEMWriteReq:
            begin
                LSUBusy =  1'b1;
				WriteMem = 1'b1;
                APBStart = 1'b0;
                APBWr = 1'b0;
                APBRd = 1'b0;
            end
            MEMWriteResp:
            begin
                LSUBusy = 1'b0;
				WriteMem = 1'b0;
                APBStart = 1'b0;
                APBWr = 1'b0;
                APBRd = 1'b0;
            end
            APBWrReq:
            begin
                LSUBusy = 1'b1;
                WriteMem = 1'b0;
                APBStart = 1'b1;
                APBWr = 1'b1;
                APBRd = 1'b0;
            end
            APBWrResp:
            begin
                LSUBusy = (APBBusy) ? 1'b1 : 1'b0;
                WriteMem = 1'b0;
                APBStart = 1'b0;
                APBWr = 1'b0;
                APBRd = 1'b0;
            end
            APBRdReq:
            begin
                LSUBusy = 1'b1;
                WriteMem = 1'b0;
                APBStart = 1'b1;
                APBWr = 1'b0;
                APBRd = 1'b1;
            end
            APBRdResp:
            begin
                LSUBusy = (APBBusy) ? 1'b1 : 1'b0;
                WriteMem = 1'b0;
                APBStart = 1'b0;
                APBWr = 1'b0;
                APBRd = 1'b0;
            end
            default:
            begin
                LSUBusy = 1'b0;
				WriteMem = 1'b0;
                APBStart = 1'b0;
                APBWr = 1'b0;
                APBRd = 1'b0;
            end
        endcase
    end

    always @(*) 
    begin
        case (SizeReg)
            2'b00: LSUWRAligned = {24'b0, WRReg[7:0]};   // SB
            2'b01: LSUWRAligned = {16'b0, WRReg[15:0]};  // SH
            2'b10: LSUWRAligned = WRReg;                 // SW
            default: LSUWRAligned = WRReg;
        endcase
    end
   
    assign word_addr = AddrReg[15:2];

    always @(*) 
    begin
        case(CS)
            MEMReadResp:
            case (SizeReg)
                2'b00: // Byte
                    LSURD = SignReg ?
                        {{24{RDData[7]}}, RDData[7:0]} :
                        {24'b0, RDData[7:0]};

                2'b01: // Half
                    LSURD = SignReg ?
                        {{16{RDData[15]}}, RDData[15:0]} :
                        {16'b0, RDData[15:0]};

                2'b10: // Word
                    LSURD = RDData;
                default:
                    LSURD = RDData;
            endcase
            APBRdResp:
            case (SizeReg)
                2'b00: // Byte
                    LSURD = SignReg ?
                        {{24{APBDataReceived[7]}}, APBDataReceived[7:0]} :
                        {24'b0, APBDataReceived[7:0]};

                2'b01: // Half
                    LSURD = SignReg ?
                        {{16{APBDataReceived[15]}}, APBDataReceived[15:0]} :
                        {16'b0, APBDataReceived[15:0]};

                2'b10: // Word
                    LSURD = APBDataReceived;
                default:
                    LSURD = APBDataReceived;
            endcase   
            default: 
                LSURD = RDData;
        endcase
    end
endmodule