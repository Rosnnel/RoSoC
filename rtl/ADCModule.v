module ADCModule #(parameter CONTROLADDR = 16'h0420,
                               STATUSADDR  = 16'h0421,
                               DATAADDR    = 16'h0422,
                               SysClk      = 50000000,
                               SPIClkFreq  = 20000000)
(clk,reset,RespReady,Address,ReceivedData,ResponseData,
 Busy,RdWr,CS_n,SCLK,DIN,DOUT);

    /*
    Este periférico implementa una interfaz MMIO/APB para el controlador ADC.
    El ADC utiliza comunicación SPI para conectarse con el ADC incluido en la FPGA DE0 nano.

    REGISTRO CONTROL
    Bit [0]     -> Enable ADC (Este bit funciona como un pulso, por lo que cada conversion requiere de ponerlo en alto)
    Bits [3:1]  -> Channel Select

    ChannelSelect:
    000 -> CH0
    001 -> CH1
    010 -> CH2
    011 -> CH3
    100 -> CH4
    101 -> CH5
    110 -> CH6
    111 -> CH7

    REGISTRO STATUS
    -------------------------------------------------------------------------
    Bit [0] -> ADCBusy
    1 -> ADC ocupado
    0 -> ADC Libre

    REGISTRO DATA
    Contiene el último valor convertido por el ADC.
    */

    input clk,reset,RdWr,Busy,DOUT;
    input [31:0] ReceivedData;
    input [15:0] Address;

    output CS_n,SCLK,DIN;

    output reg [31:0] ResponseData;
    output reg RespReady;

    wire ADCReady,ADCBusy;
    wire [15:0] ADCData;

    reg [31:0] ADCControl;
    reg [31:0] ADCStatus;
    reg [31:0] ADCDataReg;

    reg EnADCPulse;

    localparam Idle       = 3'b000,
               WrControl  = 3'b001,
               RdControl  = 3'b010,
               RdStatus   = 3'b011,
               RdData     = 3'b100,
               Return     = 3'b101;

    reg [2:0] CS,NS;

    ADCController #(
    .SysClk(SysClk),
    .SPIClkFreq(SPIClkFreq)
    )
    ADC0(
    .clk(clk),
    .reset(reset),
    .ChannelSelect(ADCControl[3:1]),
    .ADCData(ADCData),
    .EnADC(EnADCPulse),
    .ADCReady(ADCReady),
    .CS_n(CS_n),
    .SCLK(SCLK),
    .DIN(DIN),
    .DOUT(DOUT),
    .ADCBusy(ADCBusy)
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

                else if(Busy && !RdWr && Address == STATUSADDR)
                    NS = RdStatus;

                else if(Busy && !RdWr && Address == DATAADDR)
                    NS = RdData;

                else
                    NS = Idle;

            end

            WrControl:
                NS = Return;

            RdControl:
                NS = Return;

            RdStatus:
                NS = Return;

            RdData:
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
            ADCControl <= 32'b0;
            ADCStatus <= 32'b0;
            ADCDataReg <= 32'b0;
            EnADCPulse <= 1'b0;
        end
        else
        begin

            EnADCPulse <= 1'b0;

            if(CS == WrControl)
            begin
                ADCControl <= ReceivedData;

                if(ReceivedData[0])
                    EnADCPulse <= 1'b1;
            end

            ADCDataReg <= {16'b0,ADCData};

            ADCStatus[0] <= ADCBusy;

        end
    end

    always@(*)
    begin
        case(CS)

            RdControl:
                ResponseData = ADCControl;

            RdStatus:
                ResponseData = ADCStatus;

            RdData:
                ResponseData = ADCDataReg;

            default:
                ResponseData = ADCStatus;

        endcase
    end

endmodule