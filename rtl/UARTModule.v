module UARTModule #(parameter CONTROLADDR = 16'h0412,
                     STATUSADDR  = 16'h0413,
                     TXDATAADDR  = 16'h0414,
                     RXDATAADDR  = 16'h0415,
                     FreqClk = 50000000)
(clk,reset,RX,TX,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr);

    /*
    Este periférico implementa una interfaz UART accesible mediante MMIO/APB.
    
    El módulo permite:
    
    - Configurar BaudRate y Paridad
    - Transmitir datos seriales
    - Recibir datos seriales
    - Consultar estados internos de la UART
    
    -------------------------------------------------------------------------
    REGISTRO CONTROL
    -------------------------------------------------------------------------
    
    Bits [2:0] -> BaudSelect
    Bits [4:3] -> ParitySelect
    
    BaudSelect:
    000 -> 9600
    001 -> 19200
    010 -> 38400
    011 -> 57600
    100 -> 115200
    
    ParitySelect:
    00 -> Sin Paridad
    01 -> Paridad Par
    10 -> Paridad Impar
    
    -------------------------------------------------------------------------
    REGISTRO STATUS
    -------------------------------------------------------------------------
    
    Bit [0] -> TXBusy
        1 = UART transmitiendo
        0 = UART libre
    
    Bit [1] -> RXBusy
        1 = UART recibiendo
        0 = UART libre
    -------------------------------------------------------------------------
    REGISTRO TXDATA
    -------------------------------------------------------------------------
    
    Escritura:
    Enviar un dato UART.
    
    Solo se usan los 8 bits menos significativos.    
    -------------------------------------------------------------------------
    REGISTRO RXDATA
    -------------------------------------------------------------------------
    
    Lectura:
    Último dato recibido por UART.
    
    Solo los 8 bits menos significativos contienen información válida.    
    */
    input clk,reset,RX,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;

    output TX;
    output reg [31:0] ResponseData;
    output reg RespReady;

    wire RXBusy,Valid,TXBusy;
    wire [7:0] UARTReceivedData;

    reg StartTX;
    reg TXRequest;
    reg RXBusyPrev;

    reg [31:0] UARTControl;
    reg [31:0] UARTTXData;
    reg [31:0] UARTRXData;

    wire [31:0] UARTStatus;

    assign UARTStatus = {
    30'b0,
    (RXBusy == 1'b1),
    (TXBusy == 1'b1)
    };

    localparam Idle          = 4'b0000,
               WrControl     = 4'b0001,
               RdControl     = 4'b0010,
               RdStatus      = 4'b0011,
               WrTXData      = 4'b0100,
               WrTXWaitBusy  = 4'b0101,
               RdTXData      = 4'b0110,
               RdRXData      = 4'b0111,
               Return        = 4'b1000;

    reg [3:0] CS,NS;

    UART #(FreqClk) UART0(
    .clk(clk),
    .reset(reset),
    .RX(RX),
    .ParitySelect(UARTControl[4:3]),
    .BaudSelect(UARTControl[2:0]),
    .StartTX(StartTX),
    .DataIn(UARTTXData[7:0]),
    .RXBusy(RXBusy),
    .ReceivedData(UARTReceivedData),
    .Valid(Valid),
    .TX(TX),
    .TXBusy(TXBusy)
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
                NS = WrTXWaitBusy;

            WrTXWaitBusy:
            begin
                if(TXBusy)
                    NS = Return;
                else
                    NS = WrTXWaitBusy;
            end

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
            StartTX <= 1'b0;
            TXRequest <= 1'b0;

            UARTControl <= 32'b0;
            UARTTXData <= 32'b0;
        end
        else
        begin

            StartTX <= 1'b0;

            if(CS == WrControl)
                UARTControl <= ReceivedData;

            else if(CS == WrTXData)
            begin
                UARTTXData <= ReceivedData;
                TXRequest <= 1'b1;
            end
            else if(TXRequest)
            begin
                StartTX <= 1'b1;
                TXRequest <= 1'b0;
            end

        end
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            UARTRXData <= 32'b0;
            RXBusyPrev <= 1'b0;
        end
        else
        begin

            if(!RXBusy && RXBusyPrev)
                UARTRXData <= {24'b0,UARTReceivedData};

            RXBusyPrev <= RXBusy;

        end
    end

    always@(*)
    begin
        case(CS)

            RdControl:
                ResponseData = UARTControl;

            RdStatus:
                ResponseData = UARTStatus;

            RdTXData:
                ResponseData = UARTTXData;

            RdRXData:
                ResponseData = UARTRXData;

            default:
                ResponseData = 32'b0;

        endcase
    end
endmodule