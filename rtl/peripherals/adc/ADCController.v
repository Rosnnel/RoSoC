`timescale 1ns / 1ps
`default_nettype none

module ADCController
(clk,reset,Start,ChannelSelect,ClockDivider,ADCData,ADCBusy,ADCReady,
 ADCDone,CS_n,SCLK,DIN,DOUT);

    input clk,reset,Start,DOUT;
    input [2:0] ChannelSelect;
    input [15:0] ClockDivider;
    output CS_n,SCLK,DIN,ADCBusy;
    output reg ADCReady,ADCDone;
    output reg [15:0] ADCData;

    wire EngineBusy,EngineDone;
    wire [15:0] EngineData;
    wire [15:0] SendData;
    reg SPIGo;

    localparam Idle   = 2'b00,
               Launch = 2'b01,
               Sample = 2'b10;

    reg [1:0] CS,NS;

    assign SendData = {2'b00,ChannelSelect,11'b0};
    assign ADCBusy = (CS != Idle);

    SPIMasterEngine Engine
    (.PCLK(clk),.PRESET(reset),.Start(SPIGo),.TxData(SendData),
    .BitCount(5'd16),.ClockDivider(ClockDivider),.CPOL(1'b1),
    .CPHA(1'b1),.MISO(DOUT),.MOSI(DIN),.SCLK(SCLK),.CSN(CS_n),
    .Busy(EngineBusy),.Done(EngineDone),.RxData(EngineData));

    always@(posedge clk or posedge reset)
    begin
        if(reset) CS <= Idle;
        else CS <= NS;
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                if(Start) NS=Launch;
                else NS=Idle;
            end
            Launch:
            begin
                if(EngineBusy) NS=Sample;
                else NS=Launch;
            end
            Sample:
            begin
                if(EngineDone) NS=Idle;
                else NS=Sample;
            end
            default: NS=Idle;
        endcase
    end

    always@(*)
    begin
        SPIGo = 1'b0;
        ADCReady = 1'b0;
        ADCDone = 1'b0;
        case(CS)
            Idle: ADCReady = 1'b1;
            Launch: SPIGo = 1'b1;
            Sample: ADCDone = EngineDone;
            default: ADCReady = 1'b1;
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            ADCData <= 16'b0;
        else if(EngineDone)
            ADCData <= EngineData;
    end

endmodule

`default_nettype wire
