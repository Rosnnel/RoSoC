//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
// Adaptacion del envoltorio de campana: interfaz generica sin pines de placa.
// Expone las elaboraciones escalar y dual y conserva la liberacion sincronizada de reset y RX UART.

module RoSoC_V7_Embebido #(
    parameter SysClk = 50000000,
    parameter PhysicalLanes = 2,
    parameter EnableZba = 1,
    parameter ZbaSecondLane = 1,
    parameter EnableM = 1,
    parameter EnableZbb = 0,
    parameter ZbbSecondLane = 1
)
(clk,reset,GPIO,UART0RX,UART0TX,UART1RX,UART1TX,DOUT,CS_n,SCLK,DIN,
 PWMOut,SPIMISO,SPIMOSI,SPICS,SPISCLK,TrapValid,I2CSCL,I2CSDA);

    input clk,reset;
    inout [15:0] GPIO;

    input UART0RX,UART1RX;
    output UART0TX,UART1TX;

    input DOUT;
    output CS_n,SCLK,DIN;
    output [5:0] PWMOut;

    input SPIMISO;
    output SPIMOSI,SPICS,SPISCLK;
    output TrapValid;
    inout I2CSCL,I2CSDA;

    // Open-drain: nunca conducir uno. Cada linea necesita pull-up externo
    // a una tension compatible con la FPGA y los dispositivos conectados.
    wire I2CSCLDriveLow,I2CSDADriveLow;
    assign I2CSCL = I2CSCLDriveLow ? 1'b0 : 1'bz;
    assign I2CSDA = I2CSDADriveLow ? 1'b0 : 1'bz;

    // Reset activo alto: asercion asincrona y liberacion en tres flancos.
    // La inicializacion conserva el comportamiento de encendido de la base.
    (* preserve *) reg [2:0] ResetPipeline = 3'b111;

    always @(posedge clk or posedge reset)
    begin
        if(reset)
            ResetPipeline <= 3'b111;
        else
            ResetPipeline <= {ResetPipeline[1:0],1'b0};
    end

    wire SoCReset;
    assign SoCReset = ResetPipeline[2];

    // Sincronizar RX antes de las FSM UART. Un RX sin uso se fija a uno.
    reg UART0RXSync0,UART0RXSync1;
    reg UART1RXSync0,UART1RXSync1;

    always @(posedge clk or posedge SoCReset)
    begin
        if(SoCReset)
        begin
            UART0RXSync0 <= 1'b1;
            UART0RXSync1 <= 1'b1;
            UART1RXSync0 <= 1'b1;
            UART1RXSync1 <= 1'b1;
        end
        else
        begin
            UART0RXSync0 <= UART0RX;
            UART0RXSync1 <= UART0RXSync0;
            UART1RXSync0 <= UART1RX;
            UART1RXSync1 <= UART1RXSync0;
        end
    end

    wire [15:0] GPIOInput,GPIOOutput,GPIODirection;
    assign GPIOInput = GPIO;

    // El triestado solo existe en los pads. No reserva bits para LED o DAC.
    // GPIOModule ya incorpora los dos registros de sincronizacion de entrada.
    genvar Pin;
    generate
        for(Pin=0;Pin<16;Pin=Pin+1)
        begin : GPIOPins
            assign GPIO[Pin] = GPIODirection[Pin] ? GPIOOutput[Pin] : 1'bz;
        end
    endgenerate

    // Diagnostico interno para instrumentacion, sin imponer pines adicionales.
    wire [31:0] TrapCause,TrapPC,TrapValue;
    wire CommitValid,CommitValidSecond;
    wire [31:0] CommitPC,CommitInstruction;
    wire [31:0] CommitPCSecond,CommitInstructionSecond;
    wire SPIMOSIInternal;

    RoSoC_V7 #(
        .SysClk(SysClk),
        .EnableM(EnableM),
        .PhysicalLanes(PhysicalLanes),
        .EnableZbb(EnableZbb),.ZbbSecondLane(ZbbSecondLane),
        .EnableZba(EnableZba),.ZbaSecondLane(ZbaSecondLane),
        .InstructionDepth(4096),
        .DataDepth(8192),
        .InstructionFileEven("program/instructions_even.mem"),
        .InstructionFileOdd("program/instructions_odd.mem"),
        .DataFile0("program/data0.mem"),
        .DataFile1("program/data1.mem"),
        .DataFile2("program/data2.mem"),
        .DataFile3("program/data3.mem")
    ) SoC
    (
        .clk(clk),.reset(SoCReset),
        .GPIOInput(GPIOInput),.GPIOOutput(GPIOOutput),
        .GPIODirection(GPIODirection),
        .UART0RX(UART0RXSync1),.UART0TX(UART0TX),
        .UART1RX(UART1RXSync1),.UART1TX(UART1TX),
        .DOUT(DOUT),.CS_n(CS_n),.SCLK(SCLK),.DIN(DIN),
        .PWMOut(PWMOut),
        .SPIMISO(SPIMISO),.SPIMOSI(SPIMOSIInternal),
        .SPICS(SPICS),.SPISCLK(SPISCLK),
        .I2CSCLInput(I2CSCL),.I2CSDAInput(I2CSDA),
        .I2CSCLDriveLow(I2CSCLDriveLow),.I2CSDADriveLow(I2CSDADriveLow),
        .TrapValid(TrapValid),.TrapCause(TrapCause),
        .TrapPC(TrapPC),.TrapValue(TrapValue),
        .CommitValid(CommitValid),.CommitPC(CommitPC),
        .CommitInstruction(CommitInstruction),
        .CommitValidSecond(CommitValidSecond),
        .CommitPCSecond(CommitPCSecond),
        .CommitInstructionSecond(CommitInstructionSecond)
    );

    assign SPIMOSI = SPIMOSIInternal;

endmodule
