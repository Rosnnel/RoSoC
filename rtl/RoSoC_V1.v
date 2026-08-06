module RoSoC_V1(clk,reset,GPIOINOUT);

    input clk,reset;
	 
    inout [15:0] GPIOINOUT;

    wire PWRITE,PENABLE,
         Busy1,RdWr1,
         Busy2,RdWr2,
         Busy3,RdWr3,
         Busy4,RdWr4,
         RespReady1,RespReady2,RespReady3,RespReady4,
         GPIOPREADY,TimerPREADY,MACPREADY,CICPREADY;

    wire [31:0] PWDATA,
                ResponseData1,ReceivedData1,
                ResponseData2,ReceivedData2,
                ResponseData3,ReceivedData3,
                ResponseData4,ReceivedData4,
                GPIOPRDATA,TimerPRDATA,MACPRDATA,CICPRDATA;

    wire [15:0] PADDR,
                 Address1,
                 Address2,
                 Address3,
                 Address4;

    wire [3:0] PSTRB;
    wire [3:0] PSELx;

    reg [31:0] PRDATA,PREADY;

    RoSCore_V1 CORE(.clk(clk),.reset(reset),.PREADY(PREADY),.PRDATA(PRDATA),.PSELx(PSELx),
    .PENABLE(PENABLE),.PWRITE(PWRITE),.PADDR(PADDR),.PWDATA(PWDATA),.PSTRB(PSTRB));

    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter1
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[0]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady1),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(GPIOPRDATA),.PREADY(GPIOPREADY),
    .Address(Address1),.ReceivedData(ReceivedData1),.ResponseData(ResponseData1),.Busy(Busy1),.RdWr(RdWr1));

    GPIOModule #(.DIRADDR(16'h0409),.DATADDR(16'h040a)) GPIOModule
    (.clk(clk),.reset(reset),.RespReady(RespReady1),.Address(Address1),.ReceivedData(ReceivedData1),
    .ResponseData(ResponseData1),.Busy(Busy1),.RdWr(RdWr1),.GPIOINOUT(GPIOINOUT));

    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter2
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[1]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady2),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(TimerPRDATA),.PREADY(TimerPREADY),
    .Address(Address2),.ReceivedData(ReceivedData2),.ResponseData(ResponseData2),.Busy(Busy2),.RdWr(RdWr2));

    TimerModule #(.CONTROLADDR(16'h040c),.VALUEADDR(16'h040d),.LIMITADDR(16'h0410)) TimerModule
    (.clk(clk),.reset(reset),.RespReady(RespReady2),.Address(Address2),.ReceivedData(ReceivedData2),
    .ResponseData(ResponseData2),.Busy(Busy2),.RdWr(RdWr2));

    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter3
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[2]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady3),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(MACPRDATA),.PREADY(MACPREADY),
    .Address(Address3),.ReceivedData(ReceivedData3),.ResponseData(ResponseData3),.Busy(Busy3),.RdWr(RdWr3));

    MACModule #(.CTRLADDR(16'h0411),.STATUSADDR(16'h0412),.AAddr(16'h0414),.BAddr(16'h0415),.ResultAddr(16'h0416))
    MACModule
    (.clk(clk),.reset(reset),.RespReady(RespReady3),.Address(Address3),.ReceivedData(ReceivedData3),
    .ResponseData(ResponseData3),.Busy(Busy3),.RdWr(RdWr3));

    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter4
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[3]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady4),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(CICPRDATA),.PREADY(CICPREADY),
    .Address(Address4),.ReceivedData(ReceivedData4),.ResponseData(ResponseData4),.Busy(Busy4),.RdWr(RdWr4));

    CICModule #(.CTRLADDR(16'h0450),.STATUSADDR(16'h0451),.DATAINADDR(16'h0452),.DATAOUTADDR(16'h0453))
    CICModule
    (.clk(clk),.reset(reset),.RespReady(RespReady4),.Address(Address4),.ReceivedData(ReceivedData4),
    .ResponseData(ResponseData4),.Busy(Busy4),.RdWr(RdWr4));

    always@(*)  
    begin
        case (PSELx)

            4'b0001: 
            begin
                PRDATA = GPIOPRDATA;
                PREADY = GPIOPREADY;
            end

            4'b0010:
            begin
                PRDATA = TimerPRDATA;
                PREADY = TimerPREADY;
            end

            4'b0100:
            begin
                PRDATA = MACPRDATA;
                PREADY = MACPREADY;
            end

            4'b1000:
            begin
                PRDATA = CICPRDATA;
                PREADY = CICPREADY;
            end

            default:
            begin
                PRDATA = GPIOPRDATA;
                PREADY = GPIOPREADY;
            end

        endcase
    end

endmodule