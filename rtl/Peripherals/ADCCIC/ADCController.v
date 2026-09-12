`timescale 1ns / 1ns

module ADCController #(parameter SysClk = 50000000, SPIClkFreq = 2000000)
(clk,reset,ClockDivider,ChannelSelect,ADCData,ADCBusy,EnADC,ADCReady,
SampleValid,CS_n,SCLK,DIN,DOUT);

    input clk,reset,EnADC,DOUT;
    input [31:0] ClockDivider;
    input [2:0] ChannelSelect;
    output reg ADCReady,SampleValid;
    output CS_n,SCLK,DIN,ADCBusy;
    output [15:0] ADCData;

    /////////SPI Master Instance/////////
    reg SPIGo;
    wire RxBusy,WordFlg;
    wire [15:0] SendData;

    /*
     * The DE0-Nano contains a TI ADC128S022. Its eight-bit control register
     * is shifted during the first eight rising SCLK edges:
     *
     *   DC DC ADD[2:0] DC DC DC
     *
     * The control byte occupies SendData[15:8]. The selected address affects
     * the following conversion; data arrives as four zeros plus 12 data bits.
     */
    assign SendData = {2'b00,ChannelSelect,3'b000,8'b00000000};
	 
    Generic_MasterSPI #(.SysClk(SysClk), .SPIClkFreq(SPIClkFreq), .WordLen(16)) 
    GenericSPI
    /*
     * CPOL=1/CPHA=0 leaves SCLK high between frames. DIN is stable before the
     * ADC128S022 rising capture edge. DOUT changes at falling edges and is
     * sampled later through the registered edge detector.
     */
    (.clk(clk),.reset(reset),.ClockDivider(ClockDivider),.CPOL(1'b1),
    .CPHA(1'b0),.SPIGo(SPIGo),.SPIMode(1'b0),
    .RxBusy(RxBusy),.SS(CS_n),.TxBusy(ADCBusy),.SendData(SendData),.MOSI(DIN),
    .ReceivedData(ADCData),.MISO(DOUT),.BitOrder(1'b0),.WordFlg(WordFlg),
    .SCLK(SCLK));
    ////////////////////////////////////

    /////////ADC Controller FSM/////////
    localparam Idle    = 2'b00,
               Start   = 2'b01,
               Sample  = 2'b10,
               Capture = 2'b11;

    reg [1:0] CS,NS;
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
                if(EnADC)
                    NS = Start;
                else
                    NS = Idle;
            end
            Start: 
            begin
                if(RxBusy)
                    NS = Sample;
                else
                    NS = Start;
            end
            Sample: 
            begin
                if(WordFlg)
                    NS = Capture;
				else
					NS = Sample;
            end
            Capture:
                NS = Idle;
            default: NS = Idle;
        endcase
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                ADCReady = 1'b1;             
                SampleValid = 1'b0;
                SPIGo = 1'b0;
            end
            Start:
            begin
                ADCReady = 1'b0;
                SampleValid = 1'b0;
                SPIGo = 1'b1;
            end
            Sample:
            begin
                ADCReady = 1'b0;
                SampleValid = 1'b0;
                SPIGo = 1'b0;
            end
            Capture:
            begin
                ADCReady = 1'b0;
                SampleValid = 1'b1;
                SPIGo = 1'b0;
            end
            default:
            begin
                ADCReady = 1'b1;
                SampleValid = 1'b0;
                SPIGo = 1'b0;
            end
        endcase
    end
    ////////////////////////////////////

endmodule
