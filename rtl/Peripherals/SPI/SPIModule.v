module SPIModule #(parameter CONTROLADDR = 16'h0420,
                   STATUSADDR  = 16'h0421,
                   TXDATAADDR  = 16'h0422,
                   RXDATAADDR  = 16'h0423,
                   SysClk      = 50000000,
                   SPIClkFreq  = 1000000,
                   WordLen     = 8)
(clk,reset,MISO,MOSI,SS,SCLK,
 RespReady,Address,ReceivedData,
 WriteStrobes,ResponseData,Busy,RdWr);

    /*
    Este periférico implementa una interfaz SPI Master
    accesible mediante MMIO/APB.

    El módulo permite:

    - Configurar CPOL y CPHA
    - Transmitir palabras SPI
    - Recibir palabras SPI
    - Consultar estados internos del controlador SPI

    -------------------------------------------------------------------------
    REGISTRO CONTROL
    -------------------------------------------------------------------------

    Bit [0] -> CPOL

        0 = Clock Idle Low
        1 = Clock Idle High

    Bit [1] -> CPHA

        0 = Sample First Edge
        1 = Sample Second Edge

    Modos soportados:

    Modo 0 -> CPOL = 0, CPHA = 0
    Modo 1 -> CPOL = 0, CPHA = 1
    Modo 2 -> CPOL = 1, CPHA = 0
    Modo 3 -> CPOL = 1, CPHA = 1

    El periférico opera siempre en:

    - Full Duplex
    - MSB First

    -------------------------------------------------------------------------
    REGISTRO STATUS
    -------------------------------------------------------------------------

    Bit [0] -> TxBusy

        1 = SPI transmitiendo
        0 = SPI libre

    Bit [1] -> RxBusy

        1 = SPI recibiendo
        0 = SPI libre

    -------------------------------------------------------------------------
    REGISTRO TXDATA
    -------------------------------------------------------------------------

    Escritura:

    Inicia una transferencia SPI enviando el dato
    almacenado en los WordLen bits menos significativos.

    Para WordLen = 8 solamente se usan los 8 LSB.

    -------------------------------------------------------------------------
    REGISTRO RXDATA
    -------------------------------------------------------------------------

    Lectura:

    Último dato recibido durante una transferencia SPI.

    Los datos válidos se encuentran en los WordLen bits
    menos significativos del registro.
    */

    input clk,reset;
    input Busy,RdWr;
    input MISO;

    input [31:0] ReceivedData;
    input [3:0] WriteStrobes;
    input [15:0] Address;

    inout MOSI;

    output SS,SCLK;

    output reg RespReady;
    output reg [31:0] ResponseData;

    wire TxBusy;
    wire RxBusy;
    wire WordFlg;

    wire [WordLen-1:0] SPIReceivedData;

    reg SPIGo;
    reg SPIRequest;

    reg [31:0] SPIControl;
    reg [31:0] SPITXData;
    reg [31:0] SPIRXData;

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

    wire [31:0] MergedSPIControl =
        MergeWrite(SPIControl,ReceivedData,WriteStrobes);
    wire [31:0] MergedSPITXData =
        MergeWrite(SPITXData,ReceivedData,WriteStrobes);
    localparam [31:0] SPIClockDivider =
        (SysClk/(2*SPIClkFreq) < 1) ? 1 : SysClk/(2*SPIClkFreq);

    wire [31:0] SPIStatus;

    assign SPIStatus =
    {
        30'b0,
        (RxBusy == 1'b1),
        (TxBusy == 1'b1)
    };

    localparam Idle           = 4'b0000,
               WrControl      = 4'b0001,
               RdControl      = 4'b0010,
               RdStatus       = 4'b0011,
               WrTXData       = 4'b0100,
               WrTXWaitIdle   = 4'b0101,
               WrTXWaitBusy   = 4'b0110,
               WrTXWaitDone   = 4'b0111,
               WrTXCapture    = 4'b1000,
               RdTXData       = 4'b1001,
               RdRXData       = 4'b1010,
               Return         = 4'b1011;

    reg [3:0] CS,NS;

    Generic_MasterSPI
    #(
        .SysClk(SysClk),
        .SPIClkFreq(SPIClkFreq),
        .WordLen(WordLen)
    )
    SPI0
    (
        .clk(clk),
        .reset(reset),

        .ClockDivider(SPIClockDivider),

        .CPOL(SPIControl[0]),
        .CPHA(SPIControl[1]),

        .SPIGo(SPIGo),

        .SPIMode(1'b0),
        .BitOrder(1'b0),

        .RxBusy(RxBusy),
        .SS(SS),
        .TxBusy(TxBusy),

        .SendData(SPITXData[WordLen-1:0]),

        .MOSI(MOSI),

        .ReceivedData(SPIReceivedData),

        .MISO(MISO),

        .WordFlg(WordFlg),

        .SCLK(SCLK)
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

                if(Busy && !RdWr && Address == CONTROLADDR)
                    NS = RdControl;

                else if(Busy && RdWr && Address == CONTROLADDR)
                    NS = WrControl;

                else if(Busy && !RdWr && Address == STATUSADDR)
                    NS = RdStatus;

                else if(Busy && RdWr && Address == TXDATAADDR)
                    NS = WrTXData;

                else if(Busy && !RdWr && Address == TXDATAADDR)
                    NS = RdTXData;

                else if(Busy && !RdWr && Address == RXDATAADDR)
                    NS = RdRXData;

                else
                    NS = Idle;

            end

            WrControl:
                NS = Return;

            RdControl:
                NS = Return;

            RdStatus:
                NS = Return;

            WrTXData:
                NS = WrTXWaitIdle;

            WrTXWaitIdle:
            begin
                if(!TxBusy)
                    NS = WrTXWaitBusy;
                else
                    NS = WrTXWaitIdle;
            end

            WrTXWaitBusy:
            begin

                if(TxBusy)
                    NS = WrTXWaitDone;
                else
                    NS = WrTXWaitBusy;

            end

            WrTXWaitDone:
            begin

                if(WordFlg)
                    NS = WrTXCapture;
                else
                    NS = WrTXWaitDone;

            end

            WrTXCapture:
                NS = Return;

            RdTXData:
                NS = Return;

            RdRXData:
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

            SPIGo      <= 1'b0;
            SPIRequest <= 1'b0;

            SPIControl <= 32'b0;
            SPITXData  <= 32'b0;

        end
        else
        begin

            SPIGo <= 1'b0;

            if(CS == WrControl)
            begin

                SPIControl <= MergedSPIControl;

            end
            else if(CS == WrTXData)
            begin

                SPITXData  <= MergedSPITXData;
                SPIRequest <= 1'b1;

            end
            else if(SPIRequest && CS == WrTXWaitIdle && !TxBusy)
            begin

                SPIGo      <= 1'b1;
                SPIRequest <= 1'b0;

            end

        end

    end

    always@(posedge clk or posedge reset)
    begin

        if(reset)
        begin

            SPIRXData <= 32'b0;

        end
        else
        begin

            if(CS == WrTXCapture)
                SPIRXData <= {{(32-WordLen){1'b0}},SPIReceivedData};

        end

    end

    always@(*)
    begin

        case(Address)

            CONTROLADDR:
                ResponseData = SPIControl;

            STATUSADDR:
                ResponseData = SPIStatus;

            TXDATAADDR:
                ResponseData = SPITXData;

            RXDATAADDR:
                ResponseData = SPIRXData;

            default:
                ResponseData = 32'b0;

        endcase

    end

endmodule
