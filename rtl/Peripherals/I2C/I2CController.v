`timescale 1ns / 1ps

// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
// Extension I2C master de RoSoC V7, octubre de 2026.
// Revision 2026-11-02: limites de fase registrados al aceptar cada comando.

module I2CController #(
    parameter SysClk = 50000000
)
(clk,reset,Enable,Request,Command,TransmitByte,SendNack,LowCycles,
 HighCycles,TimeoutCycles,Abort,SCLInput,SDAInput,SCLDriveLow,SDADriveLow,
 Busy,Done,ReceivedByte,NackReceived,ArbitrationLost,TimedOut,BusError,
 BusOwned,SCLLevel,SDALevel,BusActive);

    input clk,reset,Enable,Request,SendNack,Abort,SCLInput,SDAInput;
    input [2:0] Command;
    input [7:0] TransmitByte;
    input [15:0] LowCycles,HighCycles;
    input [31:0] TimeoutCycles;
    output reg SCLDriveLow,SDADriveLow,Busy,Done;
    output [7:0] ReceivedByte;
    output reg NackReceived,ArbitrationLost,TimedOut,BusError,BusOwned;
    output reg SCLLevel,SDALevel,BusActive;

    localparam StartCommand = 3'd1,
               StopCommand = 3'd2,
               WriteCommand = 3'd3,
               ReadCommand = 3'd4,
               ClearBusCommand = 3'd5;

    localparam Idle = 6'd0,
               StartWait = 6'd1,
               RestartHold = 6'd2,
               RestartSetup = 6'd3,
               StartRise = 6'd4,
               StartSetup = 6'd5,
               StartEdge = 6'd6,
               StartHold = 6'd7,
               StartFall = 6'd8,
               BitHold = 6'd9,
               BitSetup = 6'd10,
               BitRise = 6'd11,
               BitHigh = 6'd12,
               BitEnd = 6'd13,
               FinishHold = 6'd14,
               StopHold = 6'd15,
               StopSetup = 6'd16,
               StopRise = 6'd17,
               StopHigh = 6'd18,
               StopEdge = 6'd19,
               StopWait = 6'd20,
               RecoveryCheck = 6'd21,
               ArbitrationFault = 6'd22,
               TimeoutFault = 6'd23,
               BusFault = 6'd24,
               Finish = 6'd25;

    // Un filtro de muestras estables se aplica DESPUES de los dos registros
    // de sincronizacion. A 50 MHz exige cuatro muestras: rechaza pulsos <=50 ns.
    function [31:0] NanosToCycles;
        input [31:0] Nanoseconds;
        reg [63:0] RoundedCycles;
        begin
            RoundedCycles = (64'd1*Nanoseconds*SysClk+999999999)/1000000000;
            if(RoundedCycles > 64'hFFFFFFFF)
                NanosToCycles = 32'hFFFFFFFF;
            else
                NanosToCycles = RoundedCycles[31:0];
        end
    endfunction
    localparam [31:0] FilterCycles = NanosToCycles(50)+1;
    localparam [31:0] HoldCycles = NanosToCycles(300);

    (* async_reg = "true" *) reg SCLSync0,SCLSync1,SDASync0,SDASync1;
    reg [31:0] SCLFilterCount,SDAFilterCount;
    reg PreviousSDA;

    always @(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            SCLSync0 <= 1'b1;
            SCLSync1 <= 1'b1;
            SDASync0 <= 1'b1;
            SDASync1 <= 1'b1;
            SCLLevel <= 1'b1;
            SDALevel <= 1'b1;
            SCLFilterCount <= 0;
            SDAFilterCount <= 0;
            PreviousSDA <= 1'b1;
            BusActive <= 1'b0;
        end
        else
        begin
            SCLSync0 <= SCLInput;
            SCLSync1 <= SCLSync0;
            SDASync0 <= SDAInput;
            SDASync1 <= SDASync0;
            if(SCLSync1 == SCLLevel)
                SCLFilterCount <= 0;
            else if(SCLFilterCount >= FilterCycles-1)
            begin
                SCLLevel <= SCLSync1;
                SCLFilterCount <= 0;
            end
            else
                SCLFilterCount <= SCLFilterCount+1'b1;
            if(SDASync1 == SDALevel)
                SDAFilterCount <= 0;
            else if(SDAFilterCount >= FilterCycles-1)
            begin
                SDALevel <= SDASync1;
                SDAFilterCount <= 0;
            end
            else
                SDAFilterCount <= SDAFilterCount+1'b1;
            PreviousSDA <= SDALevel;
            if(SCLLevel && PreviousSDA && !SDALevel)
                BusActive <= 1'b1;
            else if(SCLLevel && !PreviousSDA && SDALevel)
                BusActive <= 1'b0;
        end
    end

    reg [5:0] CS,NS;
    reg SCLLowControl,SDALowControl;
    reg [31:0] TimeCount,WaitCount;
    reg [31:0] SetupLimit,HighLimit,FreeLimit,TimeoutLimit;
    reg TimeoutEnabled;
    reg [7:0] ShiftData;
    reg [3:0] BitIndex;
    reg ReadTransfer,RecoveryTransfer,AckPhase,ReadNack;
    wire BusFree,HoldDone,SetupDone,HighDone,FreeDone,RecoveryDone;
    wire Waiting,WaitExpired,LostArbitration;

    assign ReceivedByte = ShiftData;
    assign BusFree = SCLLevel && SDALevel && !BusActive;
    assign HoldDone = TimeCount >= HoldCycles-1;
    assign SetupDone = TimeCount >= SetupLimit;
    assign HighDone = TimeCount >= HighLimit;
    assign FreeDone = TimeCount >= FreeLimit;
    assign RecoveryDone = TimeCount >= HoldCycles+FilterCycles+4;
    assign Waiting = ((CS == StartWait || CS == StopWait) && !BusFree) ||
                     ((CS == StartRise || CS == BitRise || CS == StopRise) &&
                      !SCLLevel);
    assign WaitExpired = Waiting && TimeoutEnabled && WaitCount >= TimeoutLimit;
    assign LostArbitration = SCLLevel && !SDALevel &&
        ((CS == StartSetup) ||
         (CS == BitHigh && !RecoveryTransfer &&
          ((!ReadTransfer && !AckPhase && ShiftData[7]) ||
           (ReadTransfer && AckPhase && ReadNack))));

    // Proceso 1: registro de estado. Deshabilitar o abortar libera el bus.
    always @(posedge clk or posedge reset)
    begin
        if(reset)
            CS <= Idle;
        else if(Abort || !Enable)
            CS <= Idle;
        else
            CS <= NS;
    end

    // Proceso 2: el flanco alto se mide solo despues de OBSERVAR SCL alto.
    // Por eso un target puede extender el nivel bajo (clock stretching).
    always @(*)
    begin
        NS = CS;
        case(CS)
            Idle:
            begin
                if(Request)
                    case(Command)
                        StartCommand: NS = BusOwned ? RestartHold : StartWait;
                        StopCommand: NS = StopHold;
                        WriteCommand,ReadCommand,ClearBusCommand: NS = BitHold;
                        default: NS = BusFault;
                    endcase
            end
            StartWait: if(BusFree && FreeDone) NS = StartEdge;
            RestartHold: if(HoldDone) NS = RestartSetup;
            RestartSetup: if(SetupDone) NS = StartRise;
            StartRise: if(SCLLevel) NS = StartSetup;
            StartSetup: if(FreeDone) NS = StartEdge;
            StartEdge: NS = StartHold;
            StartHold: if(HighDone) NS = StartFall;
            StartFall: NS = FinishHold;
            BitHold: if(HoldDone) NS = BitSetup;
            BitSetup: if(SetupDone) NS = BitRise;
            BitRise: if(SCLLevel) NS = BitHigh;
            BitHigh:
            begin
                if(!SCLLevel)
                    NS = BitRise;
                else if(HighDone)
                    NS = BitEnd;
            end
            BitEnd:
            begin
                if(RecoveryTransfer && BitIndex == 0)
                    NS = RecoveryCheck;
                else if(AckPhase)
                    NS = FinishHold;
                else
                    NS = BitHold;
            end
            FinishHold: if(HoldDone) NS = Finish;
            RecoveryCheck:
            begin
                if(RecoveryDone)
                    NS = SDALevel ? StopHold : BusFault;
            end
            StopHold: if(HoldDone) NS = StopSetup;
            StopSetup: if(SetupDone) NS = StopRise;
            StopRise: if(SCLLevel) NS = StopHigh;
            StopHigh:
            begin
                if(!SCLLevel)
                    NS = StopRise;
                else if(HighDone)
                    NS = StopEdge;
            end
            StopEdge: NS = StopWait;
            StopWait: if(BusFree && FreeDone) NS = Finish;
            ArbitrationFault,TimeoutFault,BusFault: NS = Finish;
            Finish: NS = Idle;
            default: NS = BusFault;
        endcase
        if(WaitExpired)
            NS = TimeoutFault;
        else if(LostArbitration)
            NS = ArbitrationFault;
    end

    // Proceso 3: intenciones de salida. Se registran en el proceso 4 para
    // que la decodificacion de estados NO produzca glitches en los pads.
    always @(*)
    begin
        Busy = CS != Idle;
        Done = CS == Finish;
        SCLLowControl = SCLDriveLow;
        SDALowControl = SDADriveLow;
        case(CS)
            Idle,Finish:
            begin
                SCLLowControl = BusOwned;
                SDALowControl = 1'b0;
            end
            StartWait:
            begin
                SCLLowControl = 1'b0;
                SDALowControl = 1'b0;
            end
            RestartHold,BitHold,FinishHold,StopHold,RecoveryCheck:
            begin
                SCLLowControl = 1'b1;
                if(CS == FinishHold && HoldDone)
                    SDALowControl = 1'b0;
            end
            RestartSetup:
            begin
                SCLLowControl = 1'b1;
                SDALowControl = 1'b0;
            end
            StartRise,StartSetup:
            begin
                SCLLowControl = 1'b0;
                SDALowControl = 1'b0;
            end
            StartEdge,StartHold:
            begin
                SCLLowControl = 1'b0;
                SDALowControl = 1'b1;
            end
            StartFall,BitEnd:
                SCLLowControl = 1'b1;
            BitSetup,BitRise,BitHigh:
            begin
                SCLLowControl = CS == BitSetup;
                if(RecoveryTransfer)
                    SDALowControl = 1'b0;
                else if(AckPhase)
                    SDALowControl = ReadTransfer && !ReadNack;
                else
                    SDALowControl = !ReadTransfer && !ShiftData[7];
            end
            StopSetup,StopRise,StopHigh:
            begin
                SCLLowControl = CS == StopSetup;
                SDALowControl = 1'b1;
            end
            StopEdge,StopWait,ArbitrationFault,TimeoutFault,BusFault:
            begin
                SCLLowControl = 1'b0;
                SDALowControl = 1'b0;
            end
            default:
            begin
                SCLLowControl = 1'b0;
                SDALowControl = 1'b0;
            end
        endcase
    end

    // Proceso 4: registros del datapath, temporizadores y drivers open-drain.
    always @(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            SCLDriveLow <= 1'b0;
            SDADriveLow <= 1'b0;
            BusOwned <= 1'b0;
            TimeCount <= 0;
            WaitCount <= 0;
            SetupLimit <= 0;
            HighLimit <= 0;
            FreeLimit <= 0;
            TimeoutLimit <= 0;
            TimeoutEnabled <= 1'b0;
            ShiftData <= 0;
            BitIndex <= 0;
            ReadTransfer <= 1'b0;
            RecoveryTransfer <= 1'b0;
            AckPhase <= 1'b0;
            ReadNack <= 1'b0;
            NackReceived <= 1'b0;
            ArbitrationLost <= 1'b0;
            TimedOut <= 1'b0;
            BusError <= 1'b0;
        end
        else
        begin
            SCLDriveLow <= SCLLowControl;
            SDADriveLow <= SDALowControl;
            if(CS != NS || ((CS == StartWait || CS == StopWait) && !BusFree))
                TimeCount <= 0;
            else if(TimeCount != 32'hFFFFFFFF)
                TimeCount <= TimeCount+1'b1;
            if(!Waiting)
                WaitCount <= 0;
            else if(WaitCount != 32'hFFFFFFFF)
                WaitCount <= WaitCount+1'b1;

            if(CS == Idle && Request)
            begin
                // El banco de configuracion ya termino sus etapas. Estas
                // restas solo alimentan registros, no la logica NS del motor.
                SetupLimit <= {16'b0,LowCycles}-HoldCycles-1;
                HighLimit <= {16'b0,HighCycles}-1;
                FreeLimit <= {16'b0,LowCycles}-1;
                TimeoutLimit <= TimeoutCycles-1;
                TimeoutEnabled <= TimeoutCycles != 0;
                ShiftData <= TransmitByte;
                BitIndex <= Command == ClearBusCommand ? 4'd8 : 4'd7;
                ReadTransfer <= Command == ReadCommand;
                RecoveryTransfer <= Command == ClearBusCommand;
                ReadNack <= SendNack;
                AckPhase <= 1'b0;
                NackReceived <= 1'b0;
                ArbitrationLost <= 1'b0;
                TimedOut <= 1'b0;
                BusError <= 1'b0;
            end
            if(CS == StartEdge)
                BusOwned <= 1'b1;
            if(CS == StopEdge)
                BusOwned <= 1'b0;
            if(CS == BitHigh && NS == BitEnd)
            begin
                if(ReadTransfer && !AckPhase)
                    ShiftData <= {ShiftData[6:0],SDALevel};
                else if(!ReadTransfer && !RecoveryTransfer && AckPhase)
                    NackReceived <= SDALevel;
            end
            if(CS == BitEnd && !AckPhase)
            begin
                if(BitIndex == 0)
                    AckPhase <= !RecoveryTransfer;
                else
                    BitIndex <= BitIndex-1'b1;
                if(!ReadTransfer)
                    ShiftData <= {ShiftData[6:0],1'b0};
            end
            if(CS == ArbitrationFault || CS == TimeoutFault || CS == BusFault)
            begin
                BusOwned <= 1'b0;
                if(CS == ArbitrationFault) ArbitrationLost <= 1'b1;
                if(CS == TimeoutFault) TimedOut <= 1'b1;
                if(CS == BusFault) BusError <= 1'b1;
            end
            if(Abort || !Enable)
            begin
                SCLDriveLow <= 1'b0;
                SDADriveLow <= 1'b0;
                BusOwned <= 1'b0;
                TimeCount <= 0;
                WaitCount <= 0;
            end
        end
    end

endmodule
