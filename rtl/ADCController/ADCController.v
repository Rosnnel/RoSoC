`timescale 1ns / 1ns

module ADCController #(parameter SysClk = 50000000, SPIClkFreq = 2000000)
(clk,reset,ChannelSelect,ADCData,ADCBusy,EnADC,ADCReady,CS_n,SCLK,DIN,DOUT);

    input clk,reset,EnADC,DOUT;
    input [2:0] ChannelSelect;
    output reg ADCReady;
    output CS_n,SCLK,DIN,ADCBusy;
    output [15:0] ADCData;

    /////////SPI Master Instance/////////
    reg SPIGo;
    wire RxBusy,WordFlg;
    wire [15:0] SendData;    
    assign SendData = {2'b00,ChannelSelect,11'b0};
	 
    Generic_MasterSPI #(.SysClk(SysClk), .SPIClkFreq(SPIClkFreq), .WordLen(16)) 
    GenericSPI
    (.clk(clk),.reset(reset),.CPOL(1'b1),.CPHA(1'b1),.SPIGo(SPIGo),.SPIMode(1'b0),
    .RxBusy(RxBusy),.SS(CS_n),.TxBusy(ADCBusy),.SendData(SendData),.MOSI(DIN),
    .ReceivedData(ADCData),.MISO(DOUT),.BitOrder(1'b0),.WordFlg(WordFlg),
    .SCLK(SCLK));
    ////////////////////////////////////

    /////////ADC Controller FSM/////////
    localparam Idle =2'b00,
                Start =2'b01,
                Sample =2'b10;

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
                if(WordFlg&&~EnADC)
                    NS = Idle;
                else if (WordFlg&&EnADC)
                    NS = Start;
					 else
						  NS = Sample;
            end
            default: NS = Idle;
        endcase
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                ADCReady = 1'b1;             
                SPIGo = 1'b0;
            end
            Start:
            begin
                ADCReady = 1'b0;
                SPIGo = 1'b1;
            end
            Sample:
            begin
                ADCReady = 1'b0;
                SPIGo = 1'b0;
            end
            default:
            begin
                ADCReady = 1'b1;
                SPIGo = 1'b0;
            end
        endcase
    end
    ////////////////////////////////////

endmodule