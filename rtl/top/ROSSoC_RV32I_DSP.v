`timescale 1ns / 1ps
`default_nettype none
`include "ROSSoCMemoryMap.vh"

module ROSSoC_RV32I_DSP #(parameter InstructionMemoryDepth = 4096,
                          parameter DataMemoryDepth = 4096,
                          parameter InstructionFile = "",
                          parameter DataFile = "",
                          parameter ClockFrequency = 50000000)
(clk,reset,GPIO,
 UART0RX,UART0TX,
 UART1RX,UART1TX,
 PWM,
 ADCDOUT,ADCDIN,ADCSCLK,ADCCSN,
 SPI0MISO,SPI0MOSI,SPI0SCLK,SPI0CSN,
 IRQ,
 TrapValid,TrapCause,TrapPC,TrapValue,
 CommitValid,CommitPC,CommitInstruction);

    input clk,reset;

    // GPIO Interface
    inout [15:0] GPIO;

    // UART Interfaces
    input UART0RX,UART1RX;
    output UART0TX,UART1TX;

    // PWM Interface
    output [5:0] PWM;

    // ADC Interface
    input ADCDOUT;
    output ADCDIN,ADCSCLK,ADCCSN;

    // SPI Interface
    input SPI0MISO;
    output SPI0MOSI,SPI0SCLK,SPI0CSN;

    // Interrupt and Exception Interfaces
    output [9:0] IRQ;
    output TrapValid;
    output [31:0] TrapCause,TrapPC,TrapValue;

    // Instruction Commit Interface
    output CommitValid;
    output [31:0] CommitPC,CommitInstruction;

    localparam DefaultUARTDivider = (ClockFrequency / 115200) - 1;

    wire InstructionRequest, InstructionReady, InstructionError;
    wire [31:0] InstructionAddress, InstructionData;
    wire DataRequest, DataWrite, DataReady, DataError;
    wire [31:0] DataAddress, DataWriteData, DataReadData;
    wire [3:0] DataByteEnable;

    ROSCoreRV32I Core
    (.clk(clk), .reset(reset),
    .InstructionRequest(InstructionRequest),
    .InstructionAddress(InstructionAddress),
    .InstructionData(InstructionData), .InstructionReady(InstructionReady),
    .InstructionError(InstructionError), .DataRequest(DataRequest),
    .DataWrite(DataWrite), .DataAddress(DataAddress),
    .DataWriteData(DataWriteData), .DataByteEnable(DataByteEnable),
    .DataReadData(DataReadData), .DataReady(DataReady), .DataError(DataError),
    .TrapValid(TrapValid),
    .TrapCause(TrapCause), .TrapPC(TrapPC), .TrapValue(TrapValue),
    .CommitValid(CommitValid), .CommitPC(CommitPC),
    .CommitInstruction(CommitInstruction));

    InstructionMemory #(
        .Depth(InstructionMemoryDepth), .InstructionFile(InstructionFile)
    ) InstructionMemory
    (.Request(InstructionRequest), .ByteAddress(InstructionAddress),
    .Instruction(InstructionData), .Ready(InstructionReady),
    .Error(InstructionError));

    wire [`ROSSOC_PERIPHERAL_COUNT-1:0] PSEL;
    wire PENABLE, PWRITE;
    wire [31:0] PADDR, PWDATA;
    wire [3:0] PSTRB;
    reg [31:0] PRDATA;
    reg PREADY, PSLVERR;

    SystemInterconnect #(.DataMemoryDepth(DataMemoryDepth),
                         .DataMemoryFile(DataFile)) Interconnect
    (.clk(clk), .reset(reset), .Request(DataRequest), .Write(DataWrite),
    .Address(DataAddress), .WriteData(DataWriteData),
    .ByteEnable(DataByteEnable), .ReadData(DataReadData), .Ready(DataReady),
    .Error(DataError), .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),
    .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB), .PRDATA(PRDATA),
    .PREADY(PREADY), .PSLVERR(PSLVERR));

    wire [31:0] SystemReadData, GPIOReadData, TimerReadData;
    wire [31:0] UART0ReadData, UART1ReadData, PWMReadData;
    wire [31:0] ADCReadData, SPI0ReadData, MACReadData, CICReadData;
    wire SystemReady, GPIOReady, TimerReady, UART0Ready, UART1Ready;
    wire PWMReady, ADCReady, SPI0Ready, MACReady, CICReady;
    wire SystemError, GPIOError, TimerError, UART0Error, UART1Error;
    wire PWMError, ADCError, SPI0Error, MACError, CICError;
    wire Timer0IRQ, Timer1IRQ, UART0IRQ, UART1IRQ;
    wire ADCIRQ, SPI0IRQ, MACIRQ, CICIRQ;

    SystemControl SystemControl
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[0]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(SystemReadData), .PREADY(SystemReady), .PSLVERR(SystemError),
    .TrapValid(TrapValid), .TrapCause(TrapCause), .TrapPC(TrapPC),
    .TrapValue(TrapValue));

    GPIOPeripheral GPIOPeripheral
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[1]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(GPIOReadData), .PREADY(GPIOReady), .PSLVERR(GPIOError),
    .GPIO(GPIO));

    TimerPeripheral TimerPeripheral
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[2]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(TimerReadData), .PREADY(TimerReady), .PSLVERR(TimerError),
    .Timer0IRQ(Timer0IRQ), .Timer1IRQ(Timer1IRQ));

    UARTPeripheral #(.DefaultBaudDivider(DefaultUARTDivider)) UART0
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[3]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(UART0ReadData), .PREADY(UART0Ready), .PSLVERR(UART0Error),
    .RX(UART0RX), .TX(UART0TX), .IRQ(UART0IRQ));

    UARTPeripheral #(.DefaultBaudDivider(DefaultUARTDivider),
    .BaseAddress(16'h0400)) UART1
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[4]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(UART1ReadData), .PREADY(UART1Ready), .PSLVERR(UART1Error),
    .RX(UART1RX), .TX(UART1TX), .IRQ(UART1IRQ));

    PWMPeripheral PWMPeripheral
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[5]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(PWMReadData), .PREADY(PWMReady), .PSLVERR(PWMError), .PWM(PWM));

    ADCPeripheral ADCPeripheral
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[6]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(ADCReadData), .PREADY(ADCReady), .PSLVERR(ADCError),
    .ADCDOUT(ADCDOUT), .ADCDIN(ADCDIN), .ADCSCLK(ADCSCLK), .ADCCSN(ADCCSN),
    .IRQ(ADCIRQ));

    SPIPeripheral SPI0
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[7]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(SPI0ReadData), .PREADY(SPI0Ready), .PSLVERR(SPI0Error),
    .MISO(SPI0MISO), .MOSI(SPI0MOSI), .SCLK(SPI0SCLK), .CSN(SPI0CSN),
    .IRQ(SPI0IRQ));

    MACPeripheral MACPeripheral
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[8]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(MACReadData), .PREADY(MACReady), .PSLVERR(MACError),
    .IRQ(MACIRQ));

    CICPeripheral CICPeripheral
    (.PCLK(clk), .PRESET(reset), .PSEL(PSEL[9]), .PENABLE(PENABLE),
    .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB),
    .PRDATA(CICReadData), .PREADY(CICReady), .PSLVERR(CICError),
    .IRQ(CICIRQ));

    always@(*)
    begin
        PRDATA = 32'b0;
        PREADY = 1'b0;
        PSLVERR = 1'b0;
        if(PSEL[0]) begin PRDATA=SystemReadData; PREADY=SystemReady; PSLVERR=SystemError; end
        else if(PSEL[1]) begin PRDATA=GPIOReadData; PREADY=GPIOReady; PSLVERR=GPIOError; end
        else if(PSEL[2]) begin PRDATA=TimerReadData; PREADY=TimerReady; PSLVERR=TimerError; end
        else if(PSEL[3]) begin PRDATA=UART0ReadData; PREADY=UART0Ready; PSLVERR=UART0Error; end
        else if(PSEL[4]) begin PRDATA=UART1ReadData; PREADY=UART1Ready; PSLVERR=UART1Error; end
        else if(PSEL[5]) begin PRDATA=PWMReadData; PREADY=PWMReady; PSLVERR=PWMError; end
        else if(PSEL[6]) begin PRDATA=ADCReadData; PREADY=ADCReady; PSLVERR=ADCError; end
        else if(PSEL[7]) begin PRDATA=SPI0ReadData; PREADY=SPI0Ready; PSLVERR=SPI0Error; end
        else if(PSEL[8]) begin PRDATA=MACReadData; PREADY=MACReady; PSLVERR=MACError; end
        else if(PSEL[9]) begin PRDATA=CICReadData; PREADY=CICReady; PSLVERR=CICError; end
    end

    assign IRQ = {CICIRQ, MACIRQ, SPI0IRQ, ADCIRQ, 1'b0,
                  UART1IRQ, UART0IRQ, Timer1IRQ, Timer0IRQ, 1'b0};

endmodule

`default_nettype wire
