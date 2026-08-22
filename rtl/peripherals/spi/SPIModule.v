`timescale 1ns / 1ps
`default_nettype none

module SPIModule
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr,MISO,
 MOSI,SCLK,CSN,IRQ,SPIBusy);

    input clk,reset,RdWr,Busy,MISO;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output MOSI,SCLK,CSN,IRQ,SPIBusy;
    output reg [31:0] ResponseData;
    output reg RespReady;

    localparam CONTROLADDR = 16'h0700,
               STATUSADDR  = 16'h0704,
               TXDATAADDR  = 16'h0708,
               RXDATAADDR  = 16'h070C,
               DIVIDERADDR = 16'h0710;

    reg [31:0] SPIControl;
    reg [15:0] SPIClockDivider,SPITXData,SPIRXData;
    reg DonePending;
    reg StartSPI,ClearDone;
    wire Done;
    wire [15:0] EngineRXData;
    wire [4:0] WordLength;

    localparam Idle          = 4'b0000,
               WrControl     = 4'b0001,
               RdControl     = 4'b0010,
               WrStatus      = 4'b0011,
               RdStatus      = 4'b0100,
               WrTXData      = 4'b0101,
               WrTXWaitBusy  = 4'b0110,
               RdTXData      = 4'b0111,
               RdRXData      = 4'b1000,
               WrDivider     = 4'b1001,
               RdDivider     = 4'b1010,
               Return        = 4'b1011;

    reg [3:0] CS,NS;

    assign WordLength = (SPIControl[7:3] == 0) ? 5'd8 : SPIControl[7:3];
    assign IRQ = DonePending && SPIControl[8];

    SPIMasterEngine Engine
    (.PCLK(clk),.PRESET(reset),.Start(StartSPI),.TxData(SPITXData),
    .BitCount(WordLength),.ClockDivider(SPIClockDivider),
    .CPOL(SPIControl[0]),.CPHA(SPIControl[1]),.MISO(MISO),.MOSI(MOSI),
    .SCLK(SCLK),.CSN(CSN),.Busy(SPIBusy),.Done(Done),
    .RxData(EngineRXData));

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
                if(Busy && RdWr && Address==CONTROLADDR) NS=WrControl;
                else if(Busy && !RdWr && Address==CONTROLADDR) NS=RdControl;
                else if(Busy && RdWr && Address==STATUSADDR) NS=WrStatus;
                else if(Busy && !RdWr && Address==STATUSADDR) NS=RdStatus;
                else if(Busy && RdWr && Address==TXDATAADDR) NS=WrTXData;
                else if(Busy && !RdWr && Address==TXDATAADDR) NS=RdTXData;
                else if(Busy && !RdWr && Address==RXDATAADDR) NS=RdRXData;
                else if(Busy && RdWr && Address==DIVIDERADDR) NS=WrDivider;
                else if(Busy && !RdWr && Address==DIVIDERADDR) NS=RdDivider;
                else NS=Idle;
            end
            WrControl,RdControl,WrStatus,RdStatus,RdTXData,RdRXData,
            WrDivider,RdDivider:
                NS=Return;
            WrTXData:
                NS=WrTXWaitBusy;
            WrTXWaitBusy:
            begin
                if(SPIBusy) NS=Return;
                else NS=WrTXWaitBusy;
            end
            Return: NS=Idle;
            default: NS=Idle;
        endcase
    end

    always@(*)
    begin
        RespReady = 1'b0;
        StartSPI = 1'b0;
        ClearDone = 1'b0;
        case(CS)
            WrTXWaitBusy: StartSPI = 1'b1;
            WrStatus: ClearDone = ReceivedData[1];
            Return: RespReady = 1'b1;
            default:
            begin
                RespReady = 1'b0;
                StartSPI = 1'b0;
            end
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            SPIControl <= 32'h0000_0040;
            SPIClockDivider <= 16'd24;
            SPITXData <= 16'b0;
            SPIRXData <= 16'b0;
            DonePending <= 1'b0;
        end
        else
        begin
            if(CS == WrControl) SPIControl <= ReceivedData;
            else if(CS == WrTXData)
            begin
                SPITXData <= ReceivedData[15:0];
                DonePending <= 1'b0;
            end
            else if(CS == WrDivider)
                SPIClockDivider <= ReceivedData[15:0];
            if(Done)
            begin
                SPIRXData <= EngineRXData;
                DonePending <= 1'b1;
            end
            else if(ClearDone)
                DonePending <= 1'b0;
        end
    end

    always@(*)
    begin
        case(Address)
            CONTROLADDR: ResponseData = SPIControl;
            STATUSADDR: ResponseData = {30'b0,DonePending,SPIBusy};
            TXDATAADDR: ResponseData = {16'b0,SPITXData};
            RXDATAADDR: ResponseData = {16'b0,SPIRXData};
            DIVIDERADDR: ResponseData = {16'b0,SPIClockDivider};
            default: ResponseData = 32'b0;
        endcase
    end

endmodule

`default_nettype wire
