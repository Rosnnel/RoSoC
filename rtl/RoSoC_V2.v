module RoSoC_V2 #(parameter SysClk = 50000000)
(clk,reset,GPIOINOUT, UARTRX,UARTTX,DOUT,CS_n,SCLK,DIN,PWMOut);

    input clk,reset;
    
    //UART Interface
    input UARTRX;
    output UARTTX;

    //ADC Interface
    input DOUT;
    output CS_n,SCLK,DIN;

    //GPIO Interface
    inout [15:0] GPIOINOUT;
	 
	 //PWM Outs
	 output [5:0]PWMOut;


    wire PWRITE,PENABLE,
         Busy1,RdWr1,
         Busy2,RdWr2,
         Busy3,RdWr3,
         Busy4,RdWr4,
         Busy5,RdWr5,
         RespReady1,RespReady2,RespReady3,RespReady4,RespReady5,
         GPIOPREADY,TimerPREADY,UARTPREADY,PWMPRREADY,ADCPREADY;

    wire [31:0] PWDATA,
                ResponseData1,ReceivedData1,
                ResponseData2,ReceivedData2,
                ResponseData3,ReceivedData3,
                ResponseData4,ReceivedData4,
                ResponseData5,ReceivedData5,
                GPIOPRDATA,TimerPRDATA,UARTPRDATA,PWMPRDATA,ADCPRDATA;

    wire [15:0] PADDR,
                 Address1,
                 Address2,
                 Address3,
                 Address4,
                 Address5;

    wire [3:0] PSTRB;
    wire [7:0] PSELx;

    reg PREADY;
    reg [31:0] PRDATA;

    RoSCore_V2 CORE(.clk(clk),.reset(reset),.PREADY(PREADY),.PRDATA(PRDATA),.PSELx(PSELx),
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

    TimerModule #(.TIMER1CONTROLADDR(16'h040c),.TIMER1VALUEADDR(16'h040d),.TIMER1LIMITADDR(16'h040e),
    .TIMER2CONTROLADDR(16'h040f),.TIMER2VALUEADDR(16'h0410),.TIMER2LIMITADDR(16'h0411)) TimerModule
    (.clk(clk),.reset(reset),.RespReady(RespReady2),.Address(Address2),.ReceivedData(ReceivedData2),
    .ResponseData(ResponseData2),.Busy(Busy2),.RdWr(RdWr2));

    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter3
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[2]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady3),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(UARTPRDATA),.PREADY(UARTPREADY),
    .Address(Address3),.ReceivedData(ReceivedData3),.ResponseData(ResponseData3),.Busy(Busy3),.RdWr(RdWr3));

    UARTModule #(.CONTROLADDR(16'h0412),.STATUSADDR(16'h0413),.TXDATAADDR(16'h0414),
    .RXDATAADDR(16'h0415),.FreqClk(SysClk)) UARTModule
    (.clk(clk),.reset(reset),.RX(UARTRX),.TX(UARTTX),.RespReady(RespReady3),.Address(Address3),
    .ReceivedData(ReceivedData3),.ResponseData(ResponseData3),.Busy(Busy3),.RdWr(RdWr3));

    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter4
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[3]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady4),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(PWMPRDATA),.PREADY(PWMPRREADY),
    .Address(Address4),.ReceivedData(ReceivedData4),.ResponseData(ResponseData4),.Busy(Busy4),.RdWr(RdWr4));

    PWMModule #(.CONTROLADDR(16'h0417),.PRESCALERADDR(16'h0418),.PWM0ADDR(16'h0419),.PWM1ADDR(16'h041A),
    .PWM2ADDR(16'h041B),.PWM3ADDR(16'h041C),.PWM4ADDR(16'h041D),.PWM5ADDR(16'h041E),.Resolution(8)) PWMModule
    (.clk(clk),.reset(reset),.RespReady(RespReady4),.Address(Address4),.ReceivedData(ReceivedData4),
    .ResponseData(ResponseData4),.Busy(Busy4),.RdWr(RdWr4),.PWMOut(PWMOut));

     APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter5
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[4]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady5),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(ADCPRDATA),.PREADY(ADCPREADY),
    .Address(Address5),.ReceivedData(ReceivedData5),.ResponseData(ResponseData5),.Busy(Busy5),.RdWr(RdWr5));

    ADCModule #(.CONTROLADDR(16'h0420),.STATUSADDR(16'h0421),.DATAADDR(16'h0422),.SysClk(SysClk),
    .SPIClkFreq(2000000)) ADCModule
    (.clk(clk),.reset(reset),.RespReady(RespReady5),.Address(Address5),.ReceivedData(ReceivedData5),
    .ResponseData(ResponseData5),.Busy(Busy5),.RdWr(RdWr5),.CS_n(CS_n),.SCLK(SCLK),.DIN(DIN),.DOUT(DOUT));

    always@(*)  
    begin
        case (PSELx)

            8'b0000_0001: 
            begin
                PRDATA = GPIOPRDATA;
                PREADY = GPIOPREADY;
            end

            8'b0000_0010:
            begin
                PRDATA = TimerPRDATA;
                PREADY = TimerPREADY;
            end

            8'b0000_0100:
            begin
                PRDATA = UARTPRDATA;
                PREADY = UARTPREADY;
            end

            8'b0000_1000:
            begin
                PRDATA = PWMPRDATA;
                PREADY = PWMPRREADY;
            end

            8'b0001_0000:
            begin
                PRDATA = ADCPRDATA;
                PREADY = ADCPREADY;
            end
            default:
            begin
                PRDATA = GPIOPRDATA;
                PREADY = GPIOPREADY;
            end
        endcase
    end

endmodule