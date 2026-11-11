//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`include "RoSoC_V7_MemoryMap.vh"
`include "RoSCore_Profile.vh"

module RoSoC_V7 #(
    parameter SysClk = 50000000,
    parameter EnableM = 1,
    parameter PhysicalLanes = 2,
    parameter InstructionDepth = 4096,
    parameter DataDepth = 8192,
    parameter InstructionFileEven = "",
    parameter InstructionFileOdd = "",
    parameter DataFile0 = "",
    parameter DataFile1 = "",
    parameter DataFile2 = "",
    parameter DataFile3 = "",
    parameter EarlyLoadForward = 1,
    parameter FetchDuringMemoryWait = 1,
    parameter EarlyBranchResolution = 1,
    parameter BranchInSecondLane = 1,
    // Alias historicos. Los parametros de replay al final son la interfaz actual.
    parameter RedirectPairCache = 1,
    parameter RedirectCacheIndexBits = 3,
    parameter EnableZba = 1,
    parameter ZbaSecondLane = 1,
    parameter EnableRedirectReplay = RedirectPairCache,
    parameter RedirectReplayIndexBits = RedirectCacheIndexBits,
    parameter EnableZbb = 0,
    parameter ZbbSecondLane = 1
)
(clk,reset,GPIOInput,GPIOOutput,GPIODirection,UART0RX,UART0TX,UART1RX,UART1TX,
 DOUT,CS_n,SCLK,DIN,
 PWMOut,SPIMISO,SPIMOSI,SPICS,SPISCLK,TrapValid,TrapCause,TrapPC,TrapValue,
 CommitValid,CommitPC,CommitInstruction,CommitValidSecond,
 CommitPCSecond,CommitInstructionSecond,
 I2CSCLInput,I2CSDAInput,I2CSCLDriveLow,I2CSDADriveLow);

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
    output CommitValidSecond;
    output [31:0] CommitPCSecond,CommitInstructionSecond;

    // Extension I2C master. El triestado se implementa solo en el envoltorio.
    input I2CSCLInput,I2CSDAInput;
    output I2CSCLDriveLow,I2CSDADriveLow;

    wire InstructionRequest,InstructionReady,InstructionError;
    wire InstructionErrorSecond;
    wire [31:0] InstructionAddress,InstructionData,InstructionDataSecond;
    wire CoreDataRequest,CoreDataWrite,CoreDataReady,CoreDataError;
    wire [31:0] CoreDataAddress,CoreDataWriteData,CoreDataReadData;
    wire [3:0] CoreDataByteEnable;
    wire CoreTrapValid,StoreQueueEmpty,StoreQueueFull,StoreQueueDrainError;
    wire [2:0] StoreQueueCount;
    wire BufferedDataRequest,BufferedDataWrite,BufferedDataReady;
    wire BufferedDataError;
    wire [31:0] BufferedDataAddress,BufferedDataWriteData;
    wire [31:0] BufferedDataReadData;
    wire [3:0] BufferedDataByteEnable;
    wire EnableSecondIssue;
    wire [`ROS_PROFILE_COUNT-1:0] CoreProfileEvents;
    wire [15:0] CoreProfileRawMask;

    ROSCoreRV32IDualIssue #(
    .EnableM(EnableM),
    .PhysicalLanes(PhysicalLanes),
    .EnableZbb(EnableZbb),.ZbbSecondLane(ZbbSecondLane),
        .EnableZba(EnableZba),.ZbaSecondLane(ZbaSecondLane),
    .EarlyLoadForward(EarlyLoadForward),
    .FetchDuringMemoryWait(FetchDuringMemoryWait),
    .EarlyBranchResolution(EarlyBranchResolution),
    .BranchInSecondLane(BranchInSecondLane),
    .EnableRedirectReplay(EnableRedirectReplay),
    .RedirectReplayIndexBits(RedirectReplayIndexBits)) CORE
    (.clk(clk),.reset(reset),.InstructionRequest(InstructionRequest),
    .InstructionAddress(InstructionAddress),.InstructionData(InstructionData),
    .InstructionDataSecond(InstructionDataSecond),
    .InstructionReady(InstructionReady),.InstructionError(InstructionError),
    .InstructionErrorSecond(InstructionErrorSecond),
    .DataRequest(CoreDataRequest),.DataWrite(CoreDataWrite),
    .DataAddress(CoreDataAddress),.DataWriteData(CoreDataWriteData),
    .DataByteEnable(CoreDataByteEnable),.DataReadData(CoreDataReadData),
    .DataReady(CoreDataReady),.DataError(CoreDataError),
    .StoreQueueEmpty(StoreQueueEmpty),
    .EnableSecondIssue(EnableSecondIssue),
    .TrapValid(CoreTrapValid),
    .TrapCause(TrapCause),.TrapPC(TrapPC),.TrapValue(TrapValue),
    .CommitValid(CommitValid),.CommitPC(CommitPC),
    .CommitInstruction(CommitInstruction),
    .CommitValidSecond(CommitValidSecond),
    .CommitPCSecond(CommitPCSecond),
    .CommitInstructionSecond(CommitInstructionSecond),
    .ProfileEvents(CoreProfileEvents),.ProfileRawMask(CoreProfileRawMask));

    DualIssueInstructionMemory #(.Depth(InstructionDepth),
    .InstructionFileEven(InstructionFileEven),
    .InstructionFileOdd(InstructionFileOdd)) InstructionMemory
    (.clk(clk),.reset(reset),.Request(InstructionRequest),
    .ByteAddress(InstructionAddress),
    .Instruction(InstructionData),
    .InstructionSecond(InstructionDataSecond),
    .Ready(InstructionReady),.Error(InstructionError),
    .ErrorSecond(InstructionErrorSecond));

    wire RAMRequest,RAMWrite,RAMReady,RAMError;
    wire [31:0] RAMAddress,RAMWriteData,RAMReadData;
    wire [3:0] RAMByteEnable;

    RAMStoreQueue #(.Depth(4),.DataDepth(DataDepth)) RAMStoreQueue
    (.clk(clk),.reset(reset),.CoreRequest(CoreDataRequest),
    .CoreWrite(CoreDataWrite),.CoreAddress(CoreDataAddress),
    .CoreWriteData(CoreDataWriteData),.CoreByteEnable(CoreDataByteEnable),
    .CoreReadData(CoreDataReadData),.CoreReady(CoreDataReady),
    .CoreError(CoreDataError),.BusRequest(BufferedDataRequest),
    .BusWrite(BufferedDataWrite),.BusAddress(BufferedDataAddress),
    .BusWriteData(BufferedDataWriteData),
    .BusByteEnable(BufferedDataByteEnable),
    .BusReadData(BufferedDataReadData),.BusReady(BufferedDataReady),
    .BusError(BufferedDataError),.Empty(StoreQueueEmpty),
    .Full(StoreQueueFull),.Count(StoreQueueCount),
    .DrainError(StoreQueueDrainError));

    // A younger fatal trap is externally visible only after every older
    // retired RAM store has reached the physical RAM.
    assign TrapValid=CoreTrapValid && StoreQueueEmpty;

    wire APBStart,APBRd,APBWr,APBBusy,APBDone,APBError;
    wire [15:0] APBAddress;
    wire [3:0] APBSel;
    wire [31:0] APBWriteData,APBDataReceived;
    wire [3:0] APBStrb;

    DataBusController DataBusController
    (.clk(clk),.reset(reset),.Request(BufferedDataRequest),
    .Write(BufferedDataWrite),.Address(BufferedDataAddress),
    .WriteData(BufferedDataWriteData),.ByteEnable(BufferedDataByteEnable),
    .ReadData(BufferedDataReadData),.Ready(BufferedDataReady),
    .Error(BufferedDataError),
    .RAMRequest(RAMRequest),.RAMWrite(RAMWrite),.RAMAddress(RAMAddress),
    .RAMWriteData(RAMWriteData),.RAMByteEnable(RAMByteEnable),
    .RAMReadData(RAMReadData),.RAMReady(RAMReady),.RAMError(RAMError),
    .APBStart(APBStart),.APBRd(APBRd),.APBWr(APBWr),
    .APBAddress(APBAddress),.APBSel(APBSel),
    .APBWriteData(APBWriteData),.APBStrb(APBStrb),.APBBusy(APBBusy),
    .APBDone(APBDone),.APBError(APBError),
    .APBDataReceived(APBDataReceived));

    RAMmem #(.Depth(DataDepth),.Width(32),.DataFile0(DataFile0),
    .DataFile1(DataFile1),.DataFile2(DataFile2),.DataFile3(DataFile3)) RAMmem
    (.clk(clk),.reset(reset),.Request(RAMRequest),.Write(RAMWrite),
    .Address(RAMAddress),.WriteData(RAMWriteData),.ByteEnable(RAMByteEnable),
    .ReadData(RAMReadData),.Ready(RAMReady),.Error(RAMError));

    wire [9:0] PSEL;
    wire PENABLE,PWRITE,PREADY,PSLVERR;
    wire [15:0] PADDR;
    wire [31:0] PWDATA,PRDATA;
    wire [3:0] PSTRB;

    APBRequester #(.DataWidth(32),.AddrWidth(16),.Slaves(`ROSOC_V7_SLAVES)) APBRequester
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
    wire I2CBusy,I2CRdWr,I2CRespReady,I2CPREADY;
    wire [15:0] I2CAddress;
    wire [31:0] I2CReceivedData,I2CResponseData,I2CPRDATA;
    wire [3:0] I2CWriteStrobes;

    wire [15:0] SystemAddress,GPIOAddress,TimerAddress,UART0Address;
    wire [15:0] UART1Address,PWMAddress,ADCCICAddress,SPIAddress,MACAddress;

    wire [31:0] SystemReceivedData,SystemResponseData,SystemPRDATA;
    wire [31:0] SystemBaseResponseData,ProfileReadData;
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

    SystemModule #(.PhysicalLanes(PhysicalLanes),
    .SystemVersion(32'h0007_0001),.SystemFeatures(32'h0000_0FFF),
    .IDADDR(16'h4000),.VERSIONADDR(16'h4001),
    .FEATURESADDR(16'h4002),.CYCLELOWADDR(16'h4003),
    .CYCLEHIGHADDR(16'h4004),.INSTRETLOWADDR(16'h4005),
    .INSTRETHIGHADDR(16'h4006),.TRAPCAUSEADDR(16'h4007),
    .TRAPPCADDR(16'h4008),.TRAPVALUEADDR(16'h4009),
    .ISSUECONTROLADDR(16'h400A)) SystemModule
    (.clk(clk),.reset(reset),.TrapValid(TrapValid),.TrapCause(TrapCause),
    .TrapPC(TrapPC),.TrapValue(TrapValue),.CommitValid(CommitValid),
    .CommitValidSecond(CommitValidSecond),
    .EnableSecondIssue(EnableSecondIssue),
    .RespReady(SystemRespReady),
    .Address(SystemAddress),.ReceivedData(SystemReceivedData),
    .WriteStrobes(SystemWriteStrobes),.ResponseData(SystemBaseResponseData),
    .Busy(SystemBusy),.RdWr(SystemRdWr));

    // Reuse the existing System APB response timing. Commands occur only on
    // architectural store retirement, never merely because Busy is held.
    wire ProfileCommand=CommitValid && CoreDataRequest && CoreDataWrite &&
                        CoreDataAddress==`ROS_PROFILE_BASE;
    wire ProfileRead=(SystemAddress>=16'h40C0) && (SystemAddress<=16'h40FF);
    assign SystemResponseData=ProfileRead ? ProfileReadData : SystemBaseResponseData;

    PerformanceMonitor #(.EnableM(EnableM),.PhysicalLanes(PhysicalLanes)) PerformanceMonitor
    (.clk(clk),.reset(reset),.Events(CoreProfileEvents),.RawMask(CoreProfileRawMask),
    .CommandValid(ProfileCommand),.CommandData(CoreDataWriteData),
    .CommandStrobes(CoreDataByteEnable),.TrapValid(CoreTrapValid),
    .SecondIssueEnabled(EnableSecondIssue),.ReadOffset(SystemAddress[5:0]),
    .ReadData(ProfileReadData));

    APBCompleter GPIOCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[1]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(GPIORespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(GPIOPRDATA),.PREADY(GPIOPREADY),
    .Address(GPIOAddress),.ReceivedData(GPIOReceivedData),
    .WriteStrobes(GPIOWriteStrobes),.ResponseData(GPIOResponseData),
    .Busy(GPIOBusy),.RdWr(GPIORdWr));

    GPIOModule #(.DIRADDR(16'h4010),.DATADDR(16'h4011)) GPIOModule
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

    TimerModule #(.TIMER1CONTROLADDR(16'h4020),.TIMER1VALUEADDR(16'h4021),
    .TIMER1LIMITADDR(16'h4022),.TIMER2CONTROLADDR(16'h4023),
    .TIMER2VALUEADDR(16'h4024),.TIMER2LIMITADDR(16'h4025)) TimerModule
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

    UARTModule #(.CONTROLADDR(16'h4030),.STATUSADDR(16'h4031),
    .TXDATAADDR(16'h4032),.RXDATAADDR(16'h4033),.FreqClk(SysClk)) UART0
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

    UARTModule #(.CONTROLADDR(16'h4040),.STATUSADDR(16'h4041),
    .TXDATAADDR(16'h4042),.RXDATAADDR(16'h4043),.FreqClk(SysClk)) UART1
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

    PWMModule #(.CONTROLADDR(16'h4050),.PRESCALERADDR(16'h4051),
    .PWM0ADDR(16'h4052),.PWM1ADDR(16'h4053),.PWM2ADDR(16'h4054),
    .PWM3ADDR(16'h4055),.PWM4ADDR(16'h4056),.PWM5ADDR(16'h4057),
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

    ADCCICModule #(.CONTROLADDR(16'h4060),.STATUSADDR(16'h4061),
    .OUTPUTADDR(16'h4062),.RAWDATAADDR(16'h4063),
    .FILTERLOWADDR(16'h4064),.FILTERHIGHADDR(16'h4065),
    .ADCDIVIDERADDR(16'h4066),.SAMPLEPERIODADDR(16'h4067),
    .CICRATEADDR(16'h4068),.SAMPLECOUNTADDR(16'h4069),
    .FILTERCOUNTADDR(16'h406A),.SysClk(SysClk),
    .ADCClkFreq(2000000)) ADCCICModule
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

    SPIModule #(.CONTROLADDR(16'h4070),.STATUSADDR(16'h4071),
    .TXDATAADDR(16'h4072),.RXDATAADDR(16'h4073),.SysClk(SysClk),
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

    MACModule #(.CTRLADDR(16'h4080),.STATUSADDR(16'h4081),
    .AADDR(16'h4082),.BADDR(16'h4083),.RESULTLOWADDR(16'h4084),
    .RESULTHIGHADDR(16'h4085),.COUNTADDR(16'h4086)) MACModule
    (.clk(clk),.reset(reset),.RespReady(MACRespReady),.Address(MACAddress),
    .ReceivedData(MACReceivedData),.WriteStrobes(MACWriteStrobes),
    .ResponseData(MACResponseData),.Busy(MACBusy),.RdWr(MACRdWr));

    APBCompleter I2CCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL[9]),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(I2CRespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(I2CPRDATA),.PREADY(I2CPREADY),
    .Address(I2CAddress),.ReceivedData(I2CReceivedData),
    .WriteStrobes(I2CWriteStrobes),.ResponseData(I2CResponseData),
    .Busy(I2CBusy),.RdWr(I2CRdWr));

    I2CModule #(.SysClk(SysClk)) I2C0
    (.clk(clk),.reset(reset),.RespReady(I2CRespReady),.Address(I2CAddress),
    .ReceivedData(I2CReceivedData),.WriteStrobes(I2CWriteStrobes),
    .ResponseData(I2CResponseData),.Busy(I2CBusy),.RdWr(I2CRdWr),
    .SCLInput(I2CSCLInput),.SDAInput(I2CSDAInput),
    .SCLDriveLow(I2CSCLDriveLow),.SDADriveLow(I2CSDADriveLow));

    reg PREADYMux;
    reg [31:0] PRDATAMux;

    always@(*)
    begin
        case(PSEL)
            10'b0000000001: begin PREADYMux=SystemPREADY; PRDATAMux=SystemPRDATA; end
            10'b0000000010: begin PREADYMux=GPIOPREADY; PRDATAMux=GPIOPRDATA; end
            10'b0000000100: begin PREADYMux=TimerPREADY; PRDATAMux=TimerPRDATA; end
            10'b0000001000: begin PREADYMux=UART0PREADY; PRDATAMux=UART0PRDATA; end
            10'b0000010000: begin PREADYMux=UART1PREADY; PRDATAMux=UART1PRDATA; end
            10'b0000100000: begin PREADYMux=PWMPREADY; PRDATAMux=PWMPRDATA; end
            10'b0001000000: begin PREADYMux=ADCCICPREADY; PRDATAMux=ADCCICPRDATA; end
            10'b0010000000: begin PREADYMux=SPIPREADY; PRDATAMux=SPIPRDATA; end
            10'b0100000000: begin PREADYMux=MACPREADY; PRDATAMux=MACPRDATA; end
            10'b1000000000: begin PREADYMux=I2CPREADY; PRDATAMux=I2CPRDATA; end
            default: begin PREADYMux=1'b0; PRDATAMux=32'b0; end
        endcase
    end

    assign PREADY = PREADYMux;
    assign PRDATA = PRDATAMux;
    assign PSLVERR = 1'b0;

endmodule
