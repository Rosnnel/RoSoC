`timescale 1ns / 1ps

// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
// Revision 2026-11-02: preparacion segmentada de la temporizacion I2C.

module I2CTimingSetup #(
    parameter SysClk = 50000000
)
(clk,reset,Start,FastMode,LowCount,HighCount,LowCycles,HighCycles,Busy,Done);

    input clk,reset,Start,FastMode;
    input [15:0] LowCount,HighCount;
    output reg [15:0] LowCycles,HighCycles;
    output reg Busy,Done;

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

    localparam [15:0] StandardLow = NanosToCycles(4700);
    localparam [15:0] StandardHigh = NanosToCycles(4000);
    localparam [15:0] FastLow = NanosToCycles(1300);
    localparam [15:0] FastHigh = NanosToCycles(600);
    localparam [15:0] StandardPeriod = NanosToCycles(10000);
    localparam [15:0] FastPeriod = NanosToCycles(2500);
    localparam [15:0] DefaultLow = NanosToCycles(6000);
    localparam [15:0] DefaultHigh = StandardHigh;

    localparam Idle = 3'd0,
               ClampLow = 3'd1,
               CompletePeriod = 3'd2,
               ClampHighMinimum = 3'd3,
               ClampHigh = 3'd4,
               Finish = 3'd5;

    reg [2:0] CS,NS;
    reg [15:0] LowValue,HighValue;
    reg [15:0] MinimumLow,MinimumHigh,MinimumPeriod;
    reg [15:0] PreparedLow,RemainingHigh,RequiredHigh;

    // Proceso 1: registro de estado del calculo de configuracion.
    always @(posedge clk or posedge reset)
    begin
        if(reset)
            CS <= Idle;
        else
            CS <= NS;
    end

    // Proceso 2: cada estado termina una operacion antes de usar su resultado.
    always @(*)
    begin
        NS = CS;
        case(CS)
            Idle: if(Start) NS = ClampLow;
            ClampLow: NS = CompletePeriod;
            CompletePeriod: NS = ClampHighMinimum;
            ClampHighMinimum: NS = ClampHigh;
            ClampHigh: NS = Finish;
            Finish: NS = Idle;
            default: NS = Idle;
        endcase
    end

    // Proceso 3: Done solo se activa cuando el par de tiempos ya es valido.
    always @(*)
    begin
        Busy = 1'b1;
        Done = 1'b0;
        case(CS)
            Idle: Busy = 1'b0;
            Finish: Done = 1'b1;
            default:
            begin
                Busy = 1'b1;
                Done = 1'b0;
            end
        endcase
    end

    // Proceso 4: captura coherente, etapas registradas y publicacion atomica.
    // Los tiempos anteriores permanecen disponibles hasta terminar ClampHigh.
    always @(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            LowValue <= 0;
            HighValue <= 0;
            MinimumLow <= StandardLow;
            MinimumHigh <= StandardHigh;
            MinimumPeriod <= StandardPeriod;
            PreparedLow <= DefaultLow;
            RemainingHigh <= 0;
            RequiredHigh <= DefaultHigh;
            LowCycles <= DefaultLow;
            HighCycles <= DefaultHigh;
        end
        else
            case(CS)
                Idle:
                begin
                    if(Start)
                    begin
                        LowValue <= LowCount;
                        HighValue <= HighCount;
                        MinimumLow <= FastMode ? FastLow : StandardLow;
                        MinimumHigh <= FastMode ? FastHigh : StandardHigh;
                        MinimumPeriod <= FastMode ? FastPeriod : StandardPeriod;
                    end
                end
                ClampLow:
                    PreparedLow <= LowValue < MinimumLow ? MinimumLow : LowValue;
                CompletePeriod:
                    RemainingHigh <= PreparedLow < MinimumPeriod ?
                                     MinimumPeriod-PreparedLow : MinimumHigh;
                ClampHighMinimum:
                    RequiredHigh <= RemainingHigh < MinimumHigh ?
                                    MinimumHigh : RemainingHigh;
                ClampHigh:
                begin
                    LowCycles <= PreparedLow;
                    HighCycles <= HighValue < RequiredHigh ? RequiredHigh : HighValue;
                end
                default:
                begin
                    LowCycles <= LowCycles;
                    HighCycles <= HighCycles;
                end
            endcase
    end

endmodule
