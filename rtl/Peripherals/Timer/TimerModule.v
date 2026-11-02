module TimerModule #(parameter TIMER1CONTROLADDR = 16'h040c,
                     TIMER1VALUEADDR   = 16'h040d,
                     TIMER1LIMITADDR   = 16'h040e,
                     TIMER2CONTROLADDR = 16'h040f,
                     TIMER2VALUEADDR   = 16'h0410,
                     TIMER2LIMITADDR   = 16'h0411)
(clk,reset,RespReady,Address,ReceivedData,WriteStrobes,ResponseData,Busy,RdWr);

    /*
    Este periférico implementa dos Timers independientes accesibles mediante
    transacciones APB/MMIO.

    Cada Timer posee 3 registros:
    
    CONTROL:
        Bit[0] = Enable Timer
        1 -> Timer comienza a contar
        0 -> Timer detenido

    VALUE:
        Valor actual del contador.
        Puede escribirse para reiniciar el conteo.

    LIMIT:
        Valor máximo hasta donde cuenta el Timer. al llegar al maximo se enclava 
        el contador y se detiene.

    TIMER 1
    0x040B -> CONTROL
    0x040C -> VALUE
    0x040D -> LIMIT

    TIMER 2
    0x040E -> CONTROL
    0x040F -> VALUE
    0x0410 -> LIMIT

    */

    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [3:0] WriteStrobes;
    input [15:0] Address;

    output reg [31:0] ResponseData;
    output reg RespReady;

    reg [31:0] Timer1Control,Timer1Value,Timer1Limit;
    reg [31:0] Timer2Control,Timer2Value,Timer2Limit;

    function [31:0] MergeWrite;
        input [31:0] CurrentValue,NewValue;
        input [3:0] Strobes;
        begin
            MergeWrite = CurrentValue;
            if(Strobes[0]) MergeWrite[7:0] = NewValue[7:0];
            if(Strobes[1]) MergeWrite[15:8] = NewValue[15:8];
            if(Strobes[2]) MergeWrite[23:16] = NewValue[23:16];
            if(Strobes[3]) MergeWrite[31:24] = NewValue[31:24];
        end
    endfunction

    localparam Idle           = 4'b0000,
               WrT1Control    = 4'b0001,
               RdT1Control    = 4'b0010,
               WrT1Value      = 4'b0011,
               RdT1Value      = 4'b0100,
               WrT1Limit      = 4'b0101,
               RdT1Limit      = 4'b0110,
               WrT2Control    = 4'b0111,
               RdT2Control    = 4'b1000,
               WrT2Value      = 4'b1001,
               RdT2Value      = 4'b1010,
               WrT2Limit      = 4'b1011,
               RdT2Limit      = 4'b1100,
               Return         = 4'b1101;

    reg [3:0] CS,NS;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            CS <= Idle;
        else
            CS <= NS;
    end

    always@(*)
    begin
        case(CS)

            Idle:
            begin
                // TIMER 1
                if(Busy && !RdWr && Address == TIMER1CONTROLADDR)
                    NS = RdT1Control;
                else if(Busy && RdWr && Address == TIMER1CONTROLADDR)
                    NS = WrT1Control;

                else if(Busy && !RdWr && Address == TIMER1VALUEADDR)
                    NS = RdT1Value;
                else if(Busy && RdWr && Address == TIMER1VALUEADDR)
                    NS = WrT1Value;

                else if(Busy && !RdWr && Address == TIMER1LIMITADDR)
                    NS = RdT1Limit;
                else if(Busy && RdWr && Address == TIMER1LIMITADDR)
                    NS = WrT1Limit;

                // TIMER 2
                else if(Busy && !RdWr && Address == TIMER2CONTROLADDR)
                    NS = RdT2Control;
                else if(Busy && RdWr && Address == TIMER2CONTROLADDR)
                    NS = WrT2Control;

                else if(Busy && !RdWr && Address == TIMER2VALUEADDR)
                    NS = RdT2Value;
                else if(Busy && RdWr && Address == TIMER2VALUEADDR)
                    NS = WrT2Value;

                else if(Busy && !RdWr && Address == TIMER2LIMITADDR)
                    NS = RdT2Limit;
                else if(Busy && RdWr && Address == TIMER2LIMITADDR)
                    NS = WrT2Limit;

                else
                    NS = Idle;
            end

            WrT1Control:
                NS = Return;

            RdT1Control:
                NS = Return;

            WrT1Value:
                NS = Return;

            RdT1Value:
                NS = Return;

            WrT1Limit:
                NS = Return;

            RdT1Limit:
                NS = Return;

            WrT2Control:
                NS = Return;

            RdT2Control:
                NS = Return;

            WrT2Value:
                NS = Return;

            RdT2Value:
                NS = Return;

            WrT2Limit:
                NS = Return;

            RdT2Limit:
                NS = Return;

            Return:
                NS = Idle;

            default:
                NS = Idle;

        endcase
    end

    always@(*)
    begin
        case(CS)

            Idle:
                RespReady = 1'b0;

            Return:
                RespReady = 1'b1;

            default:
                RespReady = 1'b0;

        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Timer1Control <= 32'b0;
            Timer1Value <= 32'b0;
            Timer1Limit <= 32'b0;

            Timer2Control <= 32'b0;
            Timer2Value <= 32'b0;
            Timer2Limit <= 32'b0;
        end
        else
        begin

            if(CS == WrT1Control)
                Timer1Control <= MergeWrite(Timer1Control,ReceivedData,
                                            WriteStrobes);

            if(CS == WrT1Limit)
                Timer1Limit <= MergeWrite(Timer1Limit,ReceivedData,
                                          WriteStrobes);

            if(CS == WrT2Control)
                Timer2Control <= MergeWrite(Timer2Control,ReceivedData,
                                            WriteStrobes);

            if(CS == WrT2Limit)
                Timer2Limit <= MergeWrite(Timer2Limit,ReceivedData,
                                          WriteStrobes);

            if(CS == WrT1Value)
                Timer1Value <= MergeWrite(Timer1Value,ReceivedData,
                                          WriteStrobes);
            else if(Timer1Control[0] && CS != WrT1Control)
            begin
                if(Timer1Value < Timer1Limit)
                    Timer1Value <= Timer1Value + 1;
            end

            if(CS == WrT2Value)
                Timer2Value <= MergeWrite(Timer2Value,ReceivedData,
                                          WriteStrobes);
            else if(Timer2Control[0] && CS != WrT2Control)
            begin
                if(Timer2Value < Timer2Limit)
                    Timer2Value <= Timer2Value + 1;
            end

        end
    end

    always@(*)
    begin
        case(Address)

            // TIMER 1
            TIMER1CONTROLADDR:
                ResponseData = Timer1Control;

            TIMER1VALUEADDR:
                ResponseData = Timer1Value;

            TIMER1LIMITADDR:
                ResponseData = Timer1Limit;

            // TIMER 2
            TIMER2CONTROLADDR:
                ResponseData = Timer2Control;

            TIMER2VALUEADDR:
                ResponseData = Timer2Value;

            TIMER2LIMITADDR:
                ResponseData = Timer2Limit;

            default:
                ResponseData = 32'b0;

        endcase
    end

endmodule
