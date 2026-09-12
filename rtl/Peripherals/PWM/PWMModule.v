module PWMModule #(parameter CONTROLADDR    = 16'h0420,
                               PRESCALERADDR = 16'h0421,
                               PWM0ADDR      = 16'h0422,
                               PWM1ADDR      = 16'h0423,
                               PWM2ADDR      = 16'h0424,
                               PWM3ADDR      = 16'h0425,
                               PWM4ADDR      = 16'h0426,
                               PWM5ADDR      = 16'h0427,
                               Resolution    = 8)
(clk,reset,RespReady,Address,ReceivedData,WriteStrobes,ResponseData,Busy,RdWr,
PWMOut);

    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [3:0] WriteStrobes;
    input [15:0] Address;

    output [5:0] PWMOut;
    output reg [31:0] ResponseData;
    output reg RespReady;

    reg PWMEnable;

    reg [31:0] PWMControl;
    reg [31:0] PWMPrescaler;

    reg [Resolution-1:0] PWM0DC;
    reg [Resolution-1:0] PWM1DC;
    reg [Resolution-1:0] PWM2DC;
    reg [Resolution-1:0] PWM3DC;
    reg [Resolution-1:0] PWM4DC;
    reg [Resolution-1:0] PWM5DC;

    wire [(6*Resolution)-1:0] DC_bus;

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

    function [Resolution-1:0] MergeDuty;
        input [Resolution-1:0] CurrentValue;
        input [31:0] NewValue;
        input [3:0] Strobes;
        integer BitIndex;
        begin
            MergeDuty = CurrentValue;
            for(BitIndex=0; BitIndex<Resolution; BitIndex=BitIndex+1)
            begin
                if(Strobes[BitIndex/8])
                    MergeDuty[BitIndex] = NewValue[BitIndex];
            end
        end
    endfunction

    wire [31:0] MergedPWMControl =
        MergeWrite(PWMControl,ReceivedData,WriteStrobes);
    wire [31:0] MergedPWMPrescaler =
        MergeWrite(PWMPrescaler,ReceivedData,WriteStrobes);
    wire [Resolution-1:0] MergedPWM0 =
        MergeDuty(PWM0DC,ReceivedData,WriteStrobes);
    wire [Resolution-1:0] MergedPWM1 =
        MergeDuty(PWM1DC,ReceivedData,WriteStrobes);
    wire [Resolution-1:0] MergedPWM2 =
        MergeDuty(PWM2DC,ReceivedData,WriteStrobes);
    wire [Resolution-1:0] MergedPWM3 =
        MergeDuty(PWM3DC,ReceivedData,WriteStrobes);
    wire [Resolution-1:0] MergedPWM4 =
        MergeDuty(PWM4DC,ReceivedData,WriteStrobes);
    wire [Resolution-1:0] MergedPWM5 =
        MergeDuty(PWM5DC,ReceivedData,WriteStrobes);

        /*
    Este periférico implementa 6 salidas PWM independientes.

    Todas las PWM comparten:

    - misma frecuencia
    - mismo prescaler

    Cada PWM posee:

    - duty cycle independiente

    -------------------------------------------------------------------------
    REGISTRO CONTROL
    Bit[0] -> PWM Enable

    1 -> PWM habilitada
    0 -> PWM deshabilitada

    -------------------------------------------------------------------------
    REGISTRO PRESCALER
    Controla la frecuencia PWM.

    PWM Frequency ≈ clk / (Prescaler * 2^Resolution)

    Ejemplo:

    clk = 50MHz
    Resolution = 8
    PWM deseada = 1kHz

    Prescaler = 50000000 / (1000 * 256)

    Prescaler ≈ 195

    -------------------------------------------------------------------------
    REGISTROS PWMx DUTY
    Controlan el Duty Cycle de cada salida PWM.

    Para Resolution = 8:

    0   -> 0%
    64  -> 25%
    128 -> 50%
    192 -> 75%
    255 -> 100%

    -------------------------------------------------------------------------
    COMO CALCULAR EL PRESCALER
    -------------------------------------------------------------------------

    La frecuencia PWM se calcula como:
    PWM Frequency ≈ clk / (Prescaler * 2^Resolution)
    Despejando:
    Prescaler ≈ clk / (PWMFreq * 2^Resolution)

    -------------------------------------------------------------------------
    EJEMPLO
    -------------------------------------------------------------------------

    clk = 50MHz
    Resolution = 8
    PWM deseada = 1kHz

    Prescaler = 50000000 / (1000 * 256)

    Prescaler ≈ 195
    -------------------------------------------------------------------------
    */

    assign DC_bus = {
    PWM5DC,
    PWM4DC,
    PWM3DC,
    PWM2DC,
    PWM1DC,
    PWM0DC
    };

    localparam Idle            = 5'b00000,
               WrControl       = 5'b00001,
               RdControl       = 5'b00010,
               WrPrescaler     = 5'b00011,
               RdPrescaler     = 5'b00100,
               WrPWM0          = 5'b00101,
               RdPWM0          = 5'b00110,
               WrPWM1          = 5'b00111,
               RdPWM1          = 5'b01000,
               WrPWM2          = 5'b01001,
               RdPWM2          = 5'b01010,
               WrPWM3          = 5'b01011,
               RdPWM3          = 5'b01100,
               WrPWM4          = 5'b01101,
               RdPWM4          = 5'b01110,
               WrPWM5          = 5'b01111,
               RdPWM5          = 5'b10000,
               Return          = 5'b10001;

    reg [4:0] CS,NS;

    Generic_PWM #(
    .NPWM(6),
    .Resolution(Resolution)
    )
    PWM0(
    .clk(clk),
    .reset(reset),
    .Enable(PWMEnable),
    .Prescaler(PWMPrescaler),
    .DC_bus(DC_bus),
    .PWMOut(PWMOut)
    );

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
                if(Busy && RdWr && Address == CONTROLADDR)
                    NS = WrControl;

                else if(Busy && !RdWr && Address == CONTROLADDR)
                    NS = RdControl;

                else if(Busy && RdWr && Address == PRESCALERADDR)
                    NS = WrPrescaler;

                else if(Busy && !RdWr && Address == PRESCALERADDR)
                    NS = RdPrescaler;

                else if(Busy && RdWr && Address == PWM0ADDR)
                    NS = WrPWM0;

                else if(Busy && !RdWr && Address == PWM0ADDR)
                    NS = RdPWM0;

                else if(Busy && RdWr && Address == PWM1ADDR)
                    NS = WrPWM1;

                else if(Busy && !RdWr && Address == PWM1ADDR)
                    NS = RdPWM1;

                else if(Busy && RdWr && Address == PWM2ADDR)
                    NS = WrPWM2;

                else if(Busy && !RdWr && Address == PWM2ADDR)
                    NS = RdPWM2;

                else if(Busy && RdWr && Address == PWM3ADDR)
                    NS = WrPWM3;

                else if(Busy && !RdWr && Address == PWM3ADDR)
                    NS = RdPWM3;

                else if(Busy && RdWr && Address == PWM4ADDR)
                    NS = WrPWM4;

                else if(Busy && !RdWr && Address == PWM4ADDR)
                    NS = RdPWM4;

                else if(Busy && RdWr && Address == PWM5ADDR)
                    NS = WrPWM5;

                else if(Busy && !RdWr && Address == PWM5ADDR)
                    NS = RdPWM5;

                else
                    NS = Idle;
            end

            WrControl:
                NS = Return;

            RdControl:
                NS = Return;

            WrPrescaler:
                NS = Return;

            RdPrescaler:
                NS = Return;

            WrPWM0:
                NS = Return;

            RdPWM0:
                NS = Return;

            WrPWM1:
                NS = Return;

            RdPWM1:
                NS = Return;

            WrPWM2:
                NS = Return;

            RdPWM2:
                NS = Return;

            WrPWM3:
                NS = Return;

            RdPWM3:
                NS = Return;

            WrPWM4:
                NS = Return;

            RdPWM4:
                NS = Return;

            WrPWM5:
                NS = Return;

            RdPWM5:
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
            PWMControl <= 32'b0;
            PWMPrescaler <= 32'd1000;

            PWM0DC <= 0;
            PWM1DC <= 0;
            PWM2DC <= 0;
            PWM3DC <= 0;
            PWM4DC <= 0;
            PWM5DC <= 0;

            PWMEnable <= 1'b0;
        end
        else
        begin

            if(CS == WrControl)
            begin
                PWMControl <= MergedPWMControl;
                PWMEnable <= MergedPWMControl[0];
            end

            else if(CS == WrPrescaler)
                PWMPrescaler <= MergedPWMPrescaler;

            else if(CS == WrPWM0)
                PWM0DC <= MergedPWM0;

            else if(CS == WrPWM1)
                PWM1DC <= MergedPWM1;

            else if(CS == WrPWM2)
                PWM2DC <= MergedPWM2;

            else if(CS == WrPWM3)
                PWM3DC <= MergedPWM3;

            else if(CS == WrPWM4)
                PWM4DC <= MergedPWM4;

            else if(CS == WrPWM5)
                PWM5DC <= MergedPWM5;

        end
    end

    always@(*)
    begin
        case(Address)

            CONTROLADDR:
                ResponseData = PWMControl;

            PRESCALERADDR:
                ResponseData = PWMPrescaler;

            PWM0ADDR:
                ResponseData = {{(32-Resolution){1'b0}},PWM0DC};

            PWM1ADDR:
                ResponseData = {{(32-Resolution){1'b0}},PWM1DC};

            PWM2ADDR:
                ResponseData = {{(32-Resolution){1'b0}},PWM2DC};

            PWM3ADDR:
                ResponseData = {{(32-Resolution){1'b0}},PWM3DC};

            PWM4ADDR:
                ResponseData = {{(32-Resolution){1'b0}},PWM4DC};

            PWM5ADDR:
                ResponseData = {{(32-Resolution){1'b0}},PWM5DC};

            default:
                ResponseData = 32'b0;

        endcase
    end

endmodule
