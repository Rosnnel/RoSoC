`timescale 1ns / 1ps
`default_nettype none

module ADCModule
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr,DOUT,
 DIN,SCLK,CS_n,IRQ,ADCBusy);

    input clk,reset,RdWr,Busy,DOUT;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output DIN,SCLK,CS_n,IRQ,ADCBusy;
    output reg [31:0] ResponseData;
    output reg RespReady;

    localparam CONTROLADDR = 16'h0600,
               STATUSADDR  = 16'h0604,
               DATAADDR    = 16'h0608,
               DIVIDERADDR = 16'h060C;

    reg [31:0] ADCControl;
    reg [15:0] ADCClockDivider;
    wire [15:0] ADCData;
    reg ADCRequest,DonePending;
    wire ADCReady,ADCDone;

    localparam Idle        = 4'b0000,
               WrControl   = 4'b0001,
               RdControl   = 4'b0010,
               WrStatus    = 4'b0011,
               RdStatus    = 4'b0100,
               RdData      = 4'b0101,
               WrDivider   = 4'b0110,
               RdDivider   = 4'b0111,
               Return      = 4'b1000;

    reg [3:0] CS,NS;

    assign IRQ = DonePending && ADCControl[8];

    ADCController Controller
    (.clk(clk),.reset(reset),.Start(ADCRequest),
    .ChannelSelect(ADCControl[3:1]),.ClockDivider(ADCClockDivider),
    .ADCData(ADCData),.ADCBusy(ADCBusy),.ADCReady(ADCReady),
    .ADCDone(ADCDone),.CS_n(CS_n),.SCLK(SCLK),.DIN(DIN),.DOUT(DOUT));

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
                if(Busy && RdWr && Address==CONTROLADDR) NS=WrControl;
                else if(Busy && !RdWr && Address==CONTROLADDR) NS=RdControl;
                else if(Busy && RdWr && Address==STATUSADDR) NS=WrStatus;
                else if(Busy && !RdWr && Address==STATUSADDR) NS=RdStatus;
                else if(Busy && !RdWr && Address==DATAADDR) NS=RdData;
                else if(Busy && RdWr && Address==DIVIDERADDR) NS=WrDivider;
                else if(Busy && !RdWr && Address==DIVIDERADDR) NS=RdDivider;
                else NS=Idle;
            end
            WrControl,RdControl,WrStatus,RdStatus,RdData,
            WrDivider,RdDivider:
                NS=Return;
            Return:
                NS=Idle;
            default:
                NS=Idle;
        endcase
    end

    always@(*)
    begin
        case(CS)
            Return: RespReady = 1'b1;
            default: RespReady = 1'b0;
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            ADCControl <= 32'b0;
            ADCClockDivider <= 16'd24;
            ADCRequest <= 1'b0;
            DonePending <= 1'b0;
        end
        else
        begin
            if(CS == WrControl)
            begin
                ADCControl <= {ReceivedData[31:1],1'b0};
                if(ReceivedData[0])
                begin
                    ADCRequest <= 1'b1;
                    DonePending <= 1'b0;
                end
            end
            else if(CS == WrDivider)
                ADCClockDivider <= ReceivedData[15:0];
            else if(CS == WrStatus && ReceivedData[1])
                DonePending <= 1'b0;

            if(ADCBusy) ADCRequest <= 1'b0;
            if(ADCDone) DonePending <= 1'b1;
        end
    end

    always@(*)
    begin
        case(Address)
            CONTROLADDR: ResponseData = ADCControl;
            STATUSADDR: ResponseData = {30'b0,DonePending,ADCBusy};
            DATAADDR: ResponseData = {16'b0,ADCData};
            DIVIDERADDR: ResponseData = {16'b0,ADCClockDivider};
            default: ResponseData = 32'b0;
        endcase
    end

endmodule

`default_nettype wire
