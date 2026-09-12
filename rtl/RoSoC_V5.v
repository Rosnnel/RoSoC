//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`default_nettype none

module RoSoC_V5 #(
    parameter SysClk = 50000000,
    parameter InstructionDepth = 4096,
    parameter DataDepth = 1024,
    parameter InstructionFile = ""
)
(clk,reset,GPIOInput,GPIOOutput,GPIODirection,UART0RX,UART0TX,UART1RX,UART1TX,
 DOUT,CS_n,SCLK,DIN,
 PWMOut,SPIMISO,SPIMOSI,SPICS,SPISCLK,TrapValid,TrapCause,TrapPC,TrapValue,
 CommitValid,CommitPC,CommitInstruction);

    input clk,reset;

    input [15:0] GPIOInput;
    output [15:0] GPIOOutput,GPIODirection;

    input UART0RX;
    output UART0TX;
    input UART1RX;
    output UART1TX;

    input DOUT;
    output CS_n,SCLK,DIN;

    output [5:0] PWMOut;

    input SPIMISO;
    inout SPIMOSI;
    output SPICS,SPISCLK;

    output TrapValid;
    output [31:0] TrapCause,TrapPC,TrapValue;
    output CommitValid;
    output [31:0] CommitPC,CommitInstruction;

    wire InstructionRequest,InstructionReady,InstructionError;
    wire [31:0] InstructionAddress,InstructionData;
    wire CoreDataRequest,CoreDataWrite,CoreDataReady,CoreDataError;
    wire [31:0] CoreDataAddress,CoreDataWriteData,CoreDataReadData;
    wire [3:0] CoreDataByteEnable;

    ROSCoreRV32IPipelined CORE
    (.clk(clk),.reset(reset),.InstructionRequest(InstructionRequest),
    .InstructionAddress(InstructionAddress),.InstructionData(InstructionData),
    .InstructionReady(InstructionReady),.InstructionError(InstructionError),
    .DataRequest(CoreDataRequest),.DataWrite(CoreDataWrite),
    .DataAddress(CoreDataAddress),.DataWriteData(CoreDataWriteData),
    .DataByteEnable(CoreDataByteEnable),.DataReadData(CoreDataReadData),
    .DataReady(CoreDataReady),.DataError(CoreDataError),.TrapValid(TrapValid),
    .TrapCause(TrapCause),.TrapPC(TrapPC),.TrapValue(TrapValue),
    .CommitValid(CommitValid),.CommitPC(CommitPC),
    .CommitInstruction(CommitInstruction));

    InstructionMemory #(.Depth(InstructionDepth),
    .InstructionFile(InstructionFile)) InstructionMemory
    (.clk(clk),.reset(reset),.Request(InstructionRequest),
    .ByteAddress(InstructionAddress),
    .Instruction(InstructionData),.Ready(InstructionReady),
    .Error(InstructionError));

    wire RAMRequest,RAMWrite,RAMReady,RAMError;
    wire [31:0] RAMAddress,RAMWriteData,RAMReadData;
    wire [3:0] RAMByteEnable;

    wire APBStart,APBRd,APBWr,APBBusy,APBDone,APBError;
    wire [15:0] APBAddress;
    wire [3:0] APBSel;
    wire [31:0] APBWriteData,APBDataReceived;
    wire [3:0] APBStrb;

    DataBusController DataBusController
    (.clk(clk),.reset(reset),.Request(CoreDataRequest),
    .Write(CoreDataWrite),.Address(CoreDataAddress),
    .WriteData(CoreDataWriteData),.ByteEnable(CoreDataByteEnable),
    .ReadData(CoreDataReadData),.Ready(CoreDataReady),.Error(CoreDataError),
    .RAMRequest(RAMRequest),.RAMWrite(RAMWrite),.RAMAddress(RAMAddress),
    .RAMWriteData(RAMWriteData),.RAMByteEnable(RAMByteEnable),
    .RAMReadData(RAMReadData),.RAMReady(RAMReady),.RAMError(RAMError),
    .APBStart(APBStart),.APBRd(APBRd),.APBWr(APBWr),
    .APBAddress(APBAddress),.APBSel(APBSel),
    .APBWriteData(APBWriteData),.APBStrb(APBStrb),.APBBusy(APBBusy),
    .APBDone(APBDone),.APBError(APBError),
    .APBDataReceived(APBDataReceived));

    RAMmem #(.Depth(DataDepth),.Width(32)) RAMmem
    (.clk(clk),.reset(reset),.Request(RAMRequest),.Write(RAMWrite),
    .Address(RAMAddress),.WriteData(RAMWriteData),.ByteEnable(RAMByteEnable),
    .ReadData(RAMReadData),.Ready(RAMReady),.Error(RAMError));

    wire [8:0] PSEL;
    wire PENABLE,PWRITE,PREADY,PSLVERR;
    wire [15:0] PADDR;
    wire [31:0] PWDATA,PRDATA;
    wire [3:0] PSTRB;

    APBRequester #(.DataWidth(32),.AddrWidth(16),.Slaves(9)) APBRequester
    (.PCLK(clk),.reset(reset),.Start(APBStart),.RD(APBRd),.WR(APBWr),
    .Addr(APBAddress),.Sel(APBSel),.SendData(APBWriteData),.Strb(APBStrb),
    .PREADY(PREADY),.PSLVERR(PSLVERR),.PRDATA(PRDATA),.PSELx(PSEL),
    .PENABLE(PENABLE),.PWRITE(PWRITE),.PADDR(PADDR),.PWDATA(PWDATA),
    .PSTRB(PSTRB),.DataReceived(APBDataReceived),.Busy(APBBusy),
    .Done(APBDone),.Error(APBError));

    wire SystemBusy,SystemRdWr,SystemRespReady,SystemPREADY;
    wire GPIOBusy,GPIORdWr,GPIORespReady,GPIOPREADY;
    wire TimerBusy,TimerRdWr,TimerRespReady,TimerPREADY;
    wire UART0Busy,UART0RdWr,UART0RespReady,UART0PREADY;
    wire UART1Busy,UART1RdWr,UART1RespReady,UART1PREADY;
    wire PWMBusy,PWMRdWr,PWMRespReady,PWMPREADY;
    wire ADCCICBusy,ADCCICRdWr,ADCCICRespReady,ADCCICPREADY;
    wire SPIBusy,SPIRdWr,SPIRespReady,SPIPREADY;
    wire MACBusy,MACRdWr,MACRespReady,MACPREADY;

    wire [15:0] SystemAddress,GPIOAddress,TimerAddress,UART0Address;
    wire [15:0] UART1Address,PWMAddress,ADCCICAddress,SPIAddress,MACAddress;

    wire [31:0] SystemReceivedData,SystemResponseData,SystemPRDATA;
    wire [31:0] GPIOReceivedData,GPIOResponseData,GPIOPRDATA;
    wire [31:0] TimerReceivedData,TimerResponseData,TimerPRDATA;
    wire [31:0] UART0ReceivedData,UART0ResponseData,UART0PRDATA;
    wire [31:0] UART1ReceivedData,UART1ResponseData,UART1PRDATA;
    wire [31:0] PWMReceivedData,PWMResponseData,PWMPRDATA;
    wire [31:0] ADCCICReceivedData,ADCCICResponseData,ADCCICPRDATA;
    wire [31:0] SPIReceivedData,SPIResponseData,SPIPRDATA;
    wire [31:0] MACReceivedData,MACResponseData,MACPRDATA;

    wire [3:0] SystemWriteStrobes,GPIOWriteStrobes,TimerWriteStrobes;
    wire [3:0] UART0WriteStrobes;
    wire [3:0] UART1WriteStrobes,PWMWriteStrobes;
    wire [3:0] ADCCICWriteStrobes,SPIWriteStrobes,MACWriteStrobes;

    APBCompleter SystemCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[0]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(SystemRespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(SystemPRDATA),
    .PREADY(SystemPREADY),.Address(SystemAddress),
    .ReceivedData(SystemReceivedData),.WriteStrobes(SystemWriteStrobes),
    .ResponseData(SystemResponseData),.Busy(SystemBusy),.RdWr(SystemRdWr));

    SystemModule SystemModule
    (.clk(clk),.reset(reset),.TrapValid(TrapValid),.TrapCause(TrapCause),
    .TrapPC(TrapPC),.TrapValue(TrapValue),.RespReady(SystemRespReady),
    .Address(SystemAddress),.ReceivedData(SystemReceivedData),
    .WriteStrobes(SystemWriteStrobes),.ResponseData(SystemResponseData),
    .Busy(SystemBusy),.RdWr(SystemRdWr));

    APBCompleter GPIOCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[1]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(GPIORespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(GPIOPRDATA),.PREADY(GPIOPREADY),
    .Address(GPIOAddress),.ReceivedData(GPIOReceivedData),
    .WriteStrobes(GPIOWriteStrobes),.ResponseData(GPIOResponseData),
    .Busy(GPIOBusy),.RdWr(GPIORdWr));

    GPIOModule #(.DIRADDR(16'h0410),.DATADDR(16'h0411)) GPIOModule
    (.clk(clk),.reset(reset),.RespReady(GPIORespReady),.Address(GPIOAddress),
    .ReceivedData(GPIOReceivedData),.WriteStrobes(GPIOWriteStrobes),
    .ResponseData(GPIOResponseData),.Busy(GPIOBusy),.RdWr(GPIORdWr),
    .GPIOInput(GPIOInput),.GPIOOutput(GPIOOutput),
    .GPIODirection(GPIODirection));

    APBCompleter TimerCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[2]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(TimerRespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(TimerPRDATA),
    .PREADY(TimerPREADY),.Address(TimerAddress),
    .ReceivedData(TimerReceivedData),.WriteStrobes(TimerWriteStrobes),
    .ResponseData(TimerResponseData),.Busy(TimerBusy),.RdWr(TimerRdWr));

    TimerModule #(.TIMER1CONTROLADDR(16'h0420),.TIMER1VALUEADDR(16'h0421),
    .TIMER1LIMITADDR(16'h0422),.TIMER2CONTROLADDR(16'h0423),
    .TIMER2VALUEADDR(16'h0424),.TIMER2LIMITADDR(16'h0425)) TimerModule
    (.clk(clk),.reset(reset),.RespReady(TimerRespReady),.Address(TimerAddress),
    .ReceivedData(TimerReceivedData),.WriteStrobes(TimerWriteStrobes),
    .ResponseData(TimerResponseData),.Busy(TimerBusy),.RdWr(TimerRdWr));

    APBCompleter UART0Completer
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[3]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(UART0RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(UART0PRDATA),
    .PREADY(UART0PREADY),.Address(UART0Address),
    .ReceivedData(UART0ReceivedData),.WriteStrobes(UART0WriteStrobes),
    .ResponseData(UART0ResponseData),.Busy(UART0Busy),.RdWr(UART0RdWr));

    UARTModule #(.CONTROLADDR(16'h0430),.STATUSADDR(16'h0431),
    .TXDATAADDR(16'h0432),.RXDATAADDR(16'h0433),.FreqClk(SysClk)) UART0
    (.clk(clk),.reset(reset),.RX(UART0RX),.TX(UART0TX),
    .RespReady(UART0RespReady),.Address(UART0Address),
    .ReceivedData(UART0ReceivedData),.WriteStrobes(UART0WriteStrobes),
    .ResponseData(UART0ResponseData),.Busy(UART0Busy),.RdWr(UART0RdWr));

    APBCompleter UART1Completer
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[4]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(UART1RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(UART1PRDATA),
    .PREADY(UART1PREADY),.Address(UART1Address),
    .ReceivedData(UART1ReceivedData),.WriteStrobes(UART1WriteStrobes),
    .ResponseData(UART1ResponseData),.Busy(UART1Busy),.RdWr(UART1RdWr));

    UARTModule #(.CONTROLADDR(16'h0440),.STATUSADDR(16'h0441),
    .TXDATAADDR(16'h0442),.RXDATAADDR(16'h0443),.FreqClk(SysClk)) UART1
    (.clk(clk),.reset(reset),.RX(UART1RX),.TX(UART1TX),
    .RespReady(UART1RespReady),.Address(UART1Address),
    .ReceivedData(UART1ReceivedData),.WriteStrobes(UART1WriteStrobes),
    .ResponseData(UART1ResponseData),.Busy(UART1Busy),.RdWr(UART1RdWr));

    APBCompleter PWMCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[5]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(PWMRespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(PWMPRDATA),.PREADY(PWMPREADY),
    .Address(PWMAddress),.ReceivedData(PWMReceivedData),
    .WriteStrobes(PWMWriteStrobes),.ResponseData(PWMResponseData),
    .Busy(PWMBusy),.RdWr(PWMRdWr));

    PWMModule #(.CONTROLADDR(16'h0450),.PRESCALERADDR(16'h0451),
    .PWM0ADDR(16'h0452),.PWM1ADDR(16'h0453),.PWM2ADDR(16'h0454),
    .PWM3ADDR(16'h0455),.PWM4ADDR(16'h0456),.PWM5ADDR(16'h0457),
    .Resolution(8)) PWMModule
    (.clk(clk),.reset(reset),.RespReady(PWMRespReady),.Address(PWMAddress),
    .ReceivedData(PWMReceivedData),.WriteStrobes(PWMWriteStrobes),
    .ResponseData(PWMResponseData),.Busy(PWMBusy),.RdWr(PWMRdWr),
    .PWMOut(PWMOut));

    APBCompleter ADCCICCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[6]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(ADCCICRespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(ADCCICPRDATA),
    .PREADY(ADCCICPREADY),.Address(ADCCICAddress),
    .ReceivedData(ADCCICReceivedData),.WriteStrobes(ADCCICWriteStrobes),
    .ResponseData(ADCCICResponseData),.Busy(ADCCICBusy),.RdWr(ADCCICRdWr));

    ADCCICModule #(.SysClk(SysClk),.ADCClkFreq(2000000)) ADCCICModule
    (.clk(clk),.reset(reset),.DOUT(DOUT),.CS_n(CS_n),.SCLK(SCLK),.DIN(DIN),
    .RespReady(ADCCICRespReady),.Address(ADCCICAddress),
    .ReceivedData(ADCCICReceivedData),.WriteStrobes(ADCCICWriteStrobes),
    .ResponseData(ADCCICResponseData),.Busy(ADCCICBusy),.RdWr(ADCCICRdWr));

    APBCompleter SPICompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[7]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(SPIRespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(SPIPRDATA),.PREADY(SPIPREADY),
    .Address(SPIAddress),.ReceivedData(SPIReceivedData),
    .WriteStrobes(SPIWriteStrobes),.ResponseData(SPIResponseData),
    .Busy(SPIBusy),.RdWr(SPIRdWr));

    SPIModule #(.CONTROLADDR(16'h0470),.STATUSADDR(16'h0471),
    .TXDATAADDR(16'h0472),.RXDATAADDR(16'h0473),.SysClk(SysClk),
    .SPIClkFreq(1000000),.WordLen(8)) SPI0
    (.clk(clk),.reset(reset),.MISO(SPIMISO),.MOSI(SPIMOSI),.SS(SPICS),
    .SCLK(SPISCLK),.RespReady(SPIRespReady),.Address(SPIAddress),
    .ReceivedData(SPIReceivedData),.WriteStrobes(SPIWriteStrobes),
    .ResponseData(SPIResponseData),.Busy(SPIBusy),.RdWr(SPIRdWr));

    APBCompleter MACCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[8]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(MACRespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(MACPRDATA),.PREADY(MACPREADY),
    .Address(MACAddress),.ReceivedData(MACReceivedData),
    .WriteStrobes(MACWriteStrobes),.ResponseData(MACResponseData),
    .Busy(MACBusy),.RdWr(MACRdWr));

    MACModule MACModule
    (.clk(clk),.reset(reset),.RespReady(MACRespReady),.Address(MACAddress),
    .ReceivedData(MACReceivedData),.WriteStrobes(MACWriteStrobes),
    .ResponseData(MACResponseData),.Busy(MACBusy),.RdWr(MACRdWr));

    reg PREADYMux;
    reg [31:0] PRDATAMux;

    always@(*)
    begin
        case(PSEL)
            9'b000000001: begin PREADYMux=SystemPREADY; PRDATAMux=SystemPRDATA; end
            9'b000000010: begin PREADYMux=GPIOPREADY; PRDATAMux=GPIOPRDATA; end
            9'b000000100: begin PREADYMux=TimerPREADY; PRDATAMux=TimerPRDATA; end
            9'b000001000: begin PREADYMux=UART0PREADY; PRDATAMux=UART0PRDATA; end
            9'b000010000: begin PREADYMux=UART1PREADY; PRDATAMux=UART1PRDATA; end
            9'b000100000: begin PREADYMux=PWMPREADY; PRDATAMux=PWMPRDATA; end
            9'b001000000: begin PREADYMux=ADCCICPREADY; PRDATAMux=ADCCICPRDATA; end
            9'b010000000: begin PREADYMux=SPIPREADY; PRDATAMux=SPIPRDATA; end
            9'b100000000: begin PREADYMux=MACPREADY; PRDATAMux=MACPRDATA; end
            default: begin PREADYMux=1'b0; PRDATAMux=32'b0; end
        endcase
    end

    assign PREADY = PREADYMux;
    assign PRDATA = PRDATAMux;
    assign PSLVERR = 1'b0;

endmodule

`default_nettype wire
