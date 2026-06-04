module RoSoC_V3 #(parameter SysClk = 50000000)
(clk,reset,GPIOINOUT,
 UART0RX,UART0TX,
 UART1RX,UART1TX,
 DOUT,CS_n,SCLK,DIN,PWMOut,SPIMISO,SPIMOSI,SPICS,SPISCLK);

    input clk,reset;
    
    //UART Interface
    input UART0RX;
    output UART0TX;

    input UART1RX;
    output UART1TX;

    //ADC Interface
    input DOUT;
    output CS_n,SCLK,DIN;

    //GPIO Interface
    inout [15:0] GPIOINOUT;
	 
	 //PWM Outs
	 output [5:0]PWMOut;

    //SPI Interface
    input SPIMISO;
    inout SPIMOSI;
    output SPICS;
    output SPISCLK;

    wire PWRITE,PENABLE,
         Busy1,RdWr1,
         Busy2,RdWr2,
         Busy3,RdWr3,
         Busy4,RdWr4,
         Busy5,RdWr5,
         Busy6,RdWr6,
         Busy7,RdWr7,
         RespReady1,RespReady2,RespReady3,RespReady4,RespReady5,RespReady6,RespReady7,
         GPIOPREADY,TimerPREADY,UART0PREADY,PWMPRREADY,ADCPREADY,UART1PREADY,SPIPREADY;

    wire [31:0] PWDATA,
                ResponseData1,ReceivedData1,
                ResponseData2,ReceivedData2,
                ResponseData3,ReceivedData3,
                ResponseData4,ReceivedData4,
                ResponseData5,ReceivedData5,
                ResponseData6,ReceivedData6,
                ResponseData7,ReceivedData7,
                GPIOPRDATA,TimerPRDATA,UART0PRDATA,PWMPRDATA,ADCPRDATA,UART1PRDATA,SPIPDATA;

    wire [15:0] PADDR,
                 Address1,
                 Address2,
                 Address3,
                 Address4,
                 Address5,
                 Address6,
                 Address7;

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
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(UART0PRDATA),.PREADY(UART0PREADY),
    .Address(Address3),.ReceivedData(ReceivedData3),.ResponseData(ResponseData3),.Busy(Busy3),.RdWr(RdWr3));

    UARTModule #(.CONTROLADDR(16'h0412),.STATUSADDR(16'h0413),.TXDATAADDR(16'h0414),
    .RXDATAADDR(16'h0415),.FreqClk(SysClk)) UART0
    (.clk(clk),.reset(reset),.RX(UART0RX),.TX(UART0TX),.RespReady(RespReady3),.Address(Address3),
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

    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter6
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[5]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady6),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(UART1PRDATA),.PREADY(UART1PREADY),
    .Address(Address6),.ReceivedData(ReceivedData6),.ResponseData(ResponseData6),.Busy(Busy6),.RdWr(RdWr6));

    UARTModule #(.CONTROLADDR(16'h0423),.STATUSADDR(16'h0424),.TXDATAADDR(16'h0425),
    .RXDATAADDR(16'h0426),.FreqClk(SysClk)) UART1
    (.clk(clk),.reset(reset),.RX(UART1RX),.TX(UART1TX),.RespReady(RespReady6),.Address(Address6),
    .ReceivedData(ReceivedData6),.ResponseData(ResponseData6),.Busy(Busy6),.RdWr(RdWr6));

    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter7
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[6]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(RespReady7),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),
    .PRDATA(SPIPRDATA),.PREADY(SPIPREADY),
    .Address(Address7),.ReceivedData(ReceivedData7),
    .ResponseData(ResponseData7),.Busy(Busy7),.RdWr(RdWr7));

    SPIModule #(.CONTROLADDR(16'h0428),.STATUSADDR(16'h0429),.TXDATAADDR(16'h042A),.RXDATAADDR(16'h042B),
    .SysClk(SysClk),.SPIClkFreq(1000000),.WordLen(8)) SPI0
    (.clk(clk),.reset(reset),.MISO(SPIMISO),.MOSI(SPIMOSI),.SS(SPISS),.SCLK(SPISCLK),
    .RespReady(RespReady7),.Address(Address7),.ReceivedData(ReceivedData7),.ResponseData(ResponseData7),
    .Busy(Busy7),.RdWr(RdWr7));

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
                PRDATA = UART0PRDATA;
                PREADY = UART0PREADY;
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

            8'b0010_0000:
            begin
                PRDATA = UART1PRDATA;
                PREADY = UART1PREADY;
            end

            8'b0100_0000:
            begin
                PRDATA = SPIPRDATA;
                PREADY = SPIPREADY;
            end

            default:
            begin
                PRDATA = GPIOPRDATA;
                PREADY = GPIOPREADY;
            end
        endcase
    end

endmodule