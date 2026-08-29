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
     * AD7928 control register followed by the four unused transfer bits:
     *
     *   WRITE SEQ DC ADD[2:0] PM[1:0] SHADOW DC RANGE CODING 0000
     *
     * The DE0-Nano connects this converter in normal, single-channel mode.
     * RANGE=1 selects 0 V..REFIN and CODING=1 selects straight binary data.
     */
    assign SendData = {1'b1,1'b0,1'b0,ChannelSelect,2'b11,1'b0,1'b0,
                       1'b1,1'b1,4'b0000};
	 
    Generic_MasterSPI #(.SysClk(SysClk), .SPIClkFreq(SPIClkFreq), .WordLen(16)) 
    GenericSPI
    /*
     * CPOL=1/CPHA=0 keeps DIN stable before every falling edge, exactly when
     * the AD7928 captures it. The same falling edge advances DOUT; the SPI
     * receiver samples it through the registered edge detector.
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
