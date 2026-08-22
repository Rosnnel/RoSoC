`timescale 1ns / 1ps
`default_nettype none

module UARTModule #(parameter DefaultBaudDivider = 32'd434,
                    parameter [15:0] BaseAddress = 16'h0300)
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr,RX,TX,
 IRQ,TXBusy,RXBusy,RXValid,RXOverrun,RXFramingError,RXParityError);

    input clk,reset,RdWr,Busy,RX;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output TX,IRQ,TXBusy,RXBusy,RXValid,RXOverrun;
    output RXFramingError,RXParityError;
    output reg RespReady;
    output reg [31:0] ResponseData;

    localparam CONTROLADDR = BaseAddress + 16'h0000,
               DIVIDERADDR = BaseAddress + 16'h0004,
               TXDATAADDR = BaseAddress + 16'h0008,
               RXDATAADDR = BaseAddress + 16'h000C,
               STATUSADDR = BaseAddress + 16'h0010;

    reg [31:0] UARTControl,BaudDivider;
    reg [7:0] UARTTXData;
    wire [7:0] UARTRXData;
    reg StartTX,ClearRXValid,ClearErrors;

    localparam Idle         = 4'b0000,
               WrControl    = 4'b0001,
               RdControl    = 4'b0010,
               WrDivider    = 4'b0011,
               RdDivider    = 4'b0100,
               WrTXData     = 4'b0101,
               WrTXWaitBusy = 4'b0110,
               RdTXData     = 4'b0111,
               RdRXData     = 4'b1000,
               WrStatus     = 4'b1001,
               RdStatus     = 4'b1010,
               Return       = 4'b1011;

    reg [3:0] CS,NS;

    assign IRQ = (RXValid && UARTControl[4]) ||
                 ((RXOverrun || RXFramingError || RXParityError) &&
                  UARTControl[5]);

    UARTSerialEngine SerialEngine
    (.clk(clk),.reset(reset),.RX(RX),.TX(TX),.StartTX(StartTX),
    .TXData(UARTTXData),.BaudDivider(BaudDivider),
    .TXEnable(UARTControl[0]),.RXEnable(UARTControl[1]),
    .ParityEnable(UARTControl[2]),.OddParity(UARTControl[3]),
    .ClearRXValid(ClearRXValid),.ClearErrors(ClearErrors),
    .TXBusy(TXBusy),.RXBusy(RXBusy),.RXData(UARTRXData),
    .RXValid(RXValid),.RXOverrun(RXOverrun),
    .RXFramingError(RXFramingError),.RXParityError(RXParityError));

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
                else if(Busy && RdWr && Address==DIVIDERADDR) NS=WrDivider;
                else if(Busy && !RdWr && Address==DIVIDERADDR) NS=RdDivider;
                else if(Busy && RdWr && Address==TXDATAADDR) NS=WrTXData;
                else if(Busy && !RdWr && Address==TXDATAADDR) NS=RdTXData;
                else if(Busy && !RdWr && Address==RXDATAADDR) NS=RdRXData;
                else if(Busy && RdWr && Address==STATUSADDR) NS=WrStatus;
                else if(Busy && !RdWr && Address==STATUSADDR) NS=RdStatus;
                else NS=Idle;
            end
            WrControl,RdControl,WrDivider,RdDivider,RdTXData,RdRXData,
            WrStatus,RdStatus:
                NS = Return;
            WrTXData:
                NS = WrTXWaitBusy;
            WrTXWaitBusy:
            begin
                if(TXBusy) NS=Return;
                else NS=WrTXWaitBusy;
            end
            Return: NS=Idle;
            default: NS=Idle;
        endcase
    end

    always@(*)
    begin
        RespReady = 1'b0;
        StartTX = 1'b0;
        ClearRXValid = 1'b0;
        ClearErrors = 1'b0;
        case(CS)
            WrTXWaitBusy: StartTX = 1'b1;
            RdRXData: ClearRXValid = 1'b1;
            WrStatus:
            begin
                ClearRXValid = ReceivedData[1];
                ClearErrors = |ReceivedData[4:2];
            end
            Return: RespReady = 1'b1;
            default:
            begin
                RespReady = 1'b0;
                StartTX = 1'b0;
            end
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            UARTControl <= 32'h0000_0003;
            BaudDivider <= DefaultBaudDivider;
            UARTTXData <= 8'b0;
        end
        else
        begin
            if(CS == WrControl) UARTControl <= ReceivedData;
            else if(CS == WrDivider) BaudDivider <= ReceivedData;
            else if(CS == WrTXData) UARTTXData <= ReceivedData[7:0];
        end
    end

    always@(*)
    begin
        case(Address)
            CONTROLADDR: ResponseData = UARTControl;
            DIVIDERADDR: ResponseData = BaudDivider;
            TXDATAADDR: ResponseData = {24'b0,UARTTXData};
            RXDATAADDR: ResponseData = {24'b0,UARTRXData};
            STATUSADDR: ResponseData = {27'b0,RXParityError,
                RXFramingError,RXOverrun,RXValid,TXBusy};
            default: ResponseData = 32'b0;
        endcase
    end

endmodule

`default_nettype wire
