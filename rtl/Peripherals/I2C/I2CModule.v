`timescale 1ns / 1ps

// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
// Extension I2C master: acceso APB corto, transferencia serial independiente.
// Revision 2026-11-02: FSM distribuida para preparar tiempos registrados.

module I2CModule #(
    parameter SysClk = 50000000,
    parameter CONTROLADDR = 16'h4090,
    parameter STATUSADDR = 16'h4091,
    parameter TXDATAADDR = 16'h4092,
    parameter RXDATAADDR = 16'h4093,
    parameter COMMANDADDR = 16'h4094,
    parameter LOWADDR = 16'h4095,
    parameter HIGHADDR = 16'h4096,
    parameter TIMEOUTADDR = 16'h4097
)
(clk,reset,RespReady,Address,ReceivedData,WriteStrobes,ResponseData,Busy,
 RdWr,SCLInput,SDAInput,SCLDriveLow,SDADriveLow);

    input clk,reset,Busy,RdWr,SCLInput,SDAInput;
    input [15:0] Address;
    input [31:0] ReceivedData;
    input [3:0] WriteStrobes;
    output reg RespReady;
    output reg [31:0] ResponseData;
    output SCLDriveLow,SDADriveLow;

    localparam Idle = 3'd0,
               Access = 3'd1,
               Return = 3'd2,
               WaitRelease = 3'd3,
               Configure = 3'd4;
    function [15:0] NanosToCycles;
        input [31:0] Nanoseconds;
        reg [63:0] RoundedCycles;
        begin
            RoundedCycles = (64'd1*Nanoseconds*SysClk+999999999)/1000000000;
            if(RoundedCycles > 65535)
                NanosToCycles = 16'hFFFF;
            else
                NanosToCycles = RoundedCycles[15:0];
        end
    endfunction
    localparam [15:0] StandardHigh = NanosToCycles(4000);
    localparam [15:0] DefaultLow = NanosToCycles(6000);
    localparam [15:0] DefaultHigh = StandardHigh;

    reg [2:0] CS,NS;
    reg [1:0] Control;
    reg [15:0] LowCount,HighCount;
    reg [31:0] TimeoutCount;
    reg [7:0] TransmitData,ReceiveData;
    reg EngineRequest,EngineAbort,ReadNack,PendingRead;
    reg [2:0] EngineCommand;
    reg [7:0] EngineTransmit;
    reg DoneFlag,ReceiveValid,NackFlag,ArbitrationFlag,TimeoutFlag;
    reg CommandError,BusErrorFlag;
    wire EngineBusy,EngineDone,EngineOwned,SCLLevel,SDALevel,BusActive;
    wire EngineNack,EngineArbitration,EngineTimeout,EngineBusError;
    wire [7:0] EngineReceive;
    wire [15:0] LowCycles,HighCycles;
    reg TimingRequest;
    wire TimingBusy,TimingDone,TimingWriteAccepted;
    wire TransferBusy,ConfigurationLocked;
    wire [15:0] MergedLow,MergedHigh;
    wire [31:0] MergedTimeout;

    function [15:0] MergeCount;
        input [15:0] CurrentValue,NewValue;
        input [1:0] Strobes;
        reg [15:0] Value;
        begin
            Value = CurrentValue;
            if(Strobes[0]) Value[7:0] = NewValue[7:0];
            if(Strobes[1]) Value[15:8] = NewValue[15:8];
            MergeCount = Value;
        end
    endfunction

    function [31:0] MergeWrite;
        input [31:0] CurrentValue,NewValue;
        input [3:0] Strobes;
        reg [31:0] Value;
        begin
            Value = CurrentValue;
            if(Strobes[0]) Value[7:0] = NewValue[7:0];
            if(Strobes[1]) Value[15:8] = NewValue[15:8];
            if(Strobes[2]) Value[23:16] = NewValue[23:16];
            if(Strobes[3]) Value[31:24] = NewValue[31:24];
            MergeWrite = Value;
        end
    endfunction

    assign TransferBusy = EngineBusy || EngineRequest || EngineAbort;
    assign ConfigurationLocked = TransferBusy || EngineOwned || TimingBusy || TimingRequest;
    // La respuesta APB de configuracion espera el calculo completo. No puede
    // aceptarse un comando serial con tiempos antiguos o parcialmente nuevos.
    assign TimingWriteAccepted = RdWr &&
        (((Address == LOWADDR || Address == HIGHADDR) &&
          (|WriteStrobes) && !ConfigurationLocked) ||
         (Address == CONTROLADDR && WriteStrobes[0] &&
          (!ReceivedData[0] || !ConfigurationLocked ||
           ReceivedData[1:0] == Control)));
    assign MergedLow = MergeCount(LowCount,ReceivedData[15:0],WriteStrobes[1:0]);
    assign MergedHigh = MergeCount(HighCount,ReceivedData[15:0],WriteStrobes[1:0]);
    assign MergedTimeout = MergeWrite(TimeoutCount,ReceivedData,WriteStrobes);

    I2CTimingSetup #(.SysClk(SysClk)) TimingSetup
    (.clk(clk),.reset(reset),.Start(TimingRequest),.FastMode(Control[1]),
    .LowCount(LowCount),.HighCount(HighCount),.LowCycles(LowCycles),
    .HighCycles(HighCycles),.Busy(TimingBusy),.Done(TimingDone));

    I2CController #(.SysClk(SysClk)) Controller
    (.clk(clk),.reset(reset),.Enable(Control[0]),.Request(EngineRequest),
    .Command(EngineCommand),.TransmitByte(EngineTransmit),.SendNack(ReadNack),
    .LowCycles(LowCycles),.HighCycles(HighCycles),.TimeoutCycles(TimeoutCount),
    .Abort(EngineAbort),.SCLInput(SCLInput),.SDAInput(SDAInput),
    .SCLDriveLow(SCLDriveLow),.SDADriveLow(SDADriveLow),.Busy(EngineBusy),
    .Done(EngineDone),.ReceivedByte(EngineReceive),.NackReceived(EngineNack),
    .ArbitrationLost(EngineArbitration),.TimedOut(EngineTimeout),
    .BusError(EngineBusError),.BusOwned(EngineOwned),.SCLLevel(SCLLevel),
    .SDALevel(SDALevel),.BusActive(BusActive));

    // Proceso 1: registro de estado del acceso al banco de registros.
    always @(posedge clk or posedge reset)
    begin
        if(reset)
            CS <= Idle;
        else
            CS <= NS;
    end

    // Proceso 2: esperar la liberacion evita repetir un comando si el
    // APBCompleter mantiene Busy mientras termina su handshake.
    always @(*)
    begin
        NS = CS;
        case(CS)
            Idle: if(Busy) NS = Access;
            Access: NS = TimingWriteAccepted ? Configure : Return;
            Configure: if(TimingDone) NS = Return;
            Return: NS = WaitRelease;
            WaitRelease: if(!Busy) NS = Idle;
            default: NS = Idle;
        endcase
    end

    // Proceso 3: respuesta del acceso. El bit BUSY es del motor I2C,
    // no del APB: consultar STATUS nunca espera a que termine el byte.
    always @(*)
    begin
        RespReady = CS == Return;
        ResponseData = 0;
        case(Address)
            CONTROLADDR: ResponseData = {30'b0,Control};
            STATUSADDR: ResponseData = {18'b0,SDADriveLow,SCLDriveLow,
                BusErrorFlag,BusActive,SDALevel,SCLLevel,EngineOwned,
                CommandError,TimeoutFlag,ArbitrationFlag,NackFlag,
                ReceiveValid,DoneFlag,TransferBusy};
            TXDATAADDR: ResponseData = {24'b0,TransmitData};
            RXDATAADDR: ResponseData = {24'b0,ReceiveData};
            COMMANDADDR: ResponseData = 0;
            LOWADDR: ResponseData = {16'b0,LowCycles};
            HIGHADDR: ResponseData = {16'b0,HighCycles};
            TIMEOUTADDR: ResponseData = TimeoutCount;
            default: ResponseData = 0;
        endcase
    end

    // Proceso 4: configuracion, datos y pulsos de lanzamiento/aborto.
    // START/STOP y bytes son comandos separados: el software construye
    // direcciones de 7/10 bits y conserva SCL bajo entre comandos propios.
    always @(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Control <= 0;
            LowCount <= DefaultLow;
            HighCount <= DefaultHigh;
            TimeoutCount <= SysClk/100;
            TransmitData <= 0;
            ReceiveData <= 0;
            EngineRequest <= 1'b0;
            EngineAbort <= 1'b0;
            TimingRequest <= 1'b0;
            EngineCommand <= 0;
            EngineTransmit <= 0;
            ReadNack <= 1'b0;
            PendingRead <= 1'b0;
            DoneFlag <= 1'b0;
            ReceiveValid <= 1'b0;
            NackFlag <= 1'b0;
            ArbitrationFlag <= 1'b0;
            TimeoutFlag <= 1'b0;
            CommandError <= 1'b0;
            BusErrorFlag <= 1'b0;
        end
        else
        begin
            EngineRequest <= 1'b0;
            EngineAbort <= 1'b0;
            TimingRequest <= 1'b0;
            if(EngineDone)
            begin
                DoneFlag <= 1'b1;
                NackFlag <= EngineNack;
                ArbitrationFlag <= EngineArbitration;
                TimeoutFlag <= EngineTimeout;
                BusErrorFlag <= EngineBusError;
                if(PendingRead && !EngineArbitration && !EngineTimeout &&
                   !EngineBusError)
                begin
                    ReceiveData <= EngineReceive;
                    ReceiveValid <= 1'b1;
                end
            end

            if(CS == Access && RdWr)
            begin
                if(TimingWriteAccepted)
                    TimingRequest <= 1'b1;
                case(Address)
                    CONTROLADDR:
                    begin
                        if(WriteStrobes[0])
                        begin
                            if(!ReceivedData[0])
                            begin
                                Control <= ReceivedData[1:0];
                                EngineAbort <= 1'b1;
                                DoneFlag <= 1'b0;
                                ReceiveValid <= 1'b0;
                                NackFlag <= 1'b0;
                                ArbitrationFlag <= 1'b0;
                                TimeoutFlag <= 1'b0;
                                CommandError <= 1'b0;
                                BusErrorFlag <= 1'b0;
                            end
                            else if(!ConfigurationLocked ||
                                    ReceivedData[1:0] == Control)
                                Control <= ReceivedData[1:0];
                            else
                                CommandError <= 1'b1;
                        end
                    end
                    TXDATAADDR:
                    begin
                        if(WriteStrobes[0])
                        begin
                            if(!TransferBusy)
                                TransmitData <= ReceivedData[7:0];
                            else
                                CommandError <= 1'b1;
                        end
                    end
                    LOWADDR,HIGHADDR,TIMEOUTADDR:
                    begin
                        if(|WriteStrobes)
                        begin
                            if(!ConfigurationLocked)
                                case(Address)
                                    LOWADDR: LowCount <= MergedLow[15:0];
                                    HIGHADDR: HighCount <= MergedHigh[15:0];
                                    TIMEOUTADDR: TimeoutCount <= MergedTimeout;
                                    default: TimeoutCount <= TimeoutCount;
                                endcase
                            else
                                CommandError <= 1'b1;
                        end
                    end
                    COMMANDADDR:
                    begin
                        if(WriteStrobes[0])
                        begin
                            if(ReceivedData[7:0] == 8'h20 ||
                               ReceivedData[7:0] == 8'h80)
                            begin
                                DoneFlag <= ReceivedData[7:0] == 8'h80;
                                ReceiveValid <= 1'b0;
                                NackFlag <= 1'b0;
                                ArbitrationFlag <= 1'b0;
                                TimeoutFlag <= 1'b0;
                                CommandError <= 1'b0;
                                BusErrorFlag <= 1'b0;
                                if(ReceivedData[7:0] == 8'h80)
                                    EngineAbort <= 1'b1;
                            end
                            else if(!TransferBusy && !TimingBusy && !TimingRequest && Control[0] &&
                                (ReceivedData[7:0] == 8'h01 ||
                                 (ReceivedData[7:0] == 8'h02 && EngineOwned) ||
                                 (ReceivedData[7:0] == 8'h04 && EngineOwned) ||
                                 (ReceivedData[7:0] == 8'h08 && EngineOwned) ||
                                 (ReceivedData[7:0] == 8'h18 && EngineOwned) ||
                                 (ReceivedData[7:0] == 8'h40 && !EngineOwned)))
                            begin
                                EngineRequest <= 1'b1;
                                EngineTransmit <= TransmitData;
                                ReadNack <= ReceivedData[7:0] == 8'h18;
                                PendingRead <= ReceivedData[7:0] == 8'h08 ||
                                               ReceivedData[7:0] == 8'h18;
                                case(ReceivedData[7:0])
                                    8'h01: EngineCommand <= 3'd1;
                                    8'h02: EngineCommand <= 3'd2;
                                    8'h04: EngineCommand <= 3'd3;
                                    8'h08,8'h18: EngineCommand <= 3'd4;
                                    8'h40: EngineCommand <= 3'd5;
                                    default: EngineCommand <= 3'd0;
                                endcase
                                DoneFlag <= 1'b0;
                                NackFlag <= 1'b0;
                                ArbitrationFlag <= 1'b0;
                                TimeoutFlag <= 1'b0;
                                CommandError <= 1'b0;
                                BusErrorFlag <= 1'b0;
                                if(ReceivedData[7:0] == 8'h08 ||
                                   ReceivedData[7:0] == 8'h18)
                                    ReceiveValid <= 1'b0;
                            end
                            else
                            begin
                                CommandError <= 1'b1;
                                if(!TransferBusy)
                                    DoneFlag <= 1'b1;
                            end
                        end
                    end
                    default: CommandError <= 1'b1;
                endcase
            end
        end
    end

endmodule
