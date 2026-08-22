`timescale 1ns / 1ps
`default_nettype none

module TimerModule
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr,
 Timer0IRQ,Timer1IRQ);

    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output reg [31:0] ResponseData;
    output reg RespReady;
    output Timer0IRQ,Timer1IRQ;

    localparam TIMER0CONTROLADDR = 16'h0200,
               TIMER0VALUEADDR   = 16'h0204,
               TIMER0LIMITADDR   = 16'h0208,
               TIMER0STATUSADDR  = 16'h020C,
               TIMER1CONTROLADDR = 16'h0210,
               TIMER1VALUEADDR   = 16'h0214,
               TIMER1LIMITADDR   = 16'h0218,
               TIMER1STATUSADDR  = 16'h021C;

    reg [31:0] Timer0Control,Timer0Value,Timer0Limit;
    reg [31:0] Timer1Control,Timer1Value,Timer1Limit;
    reg Timer0Pending,Timer1Pending;

    localparam Idle         = 5'b00000,
               WrT0Control  = 5'b00001,
               RdT0Control  = 5'b00010,
               WrT0Value    = 5'b00011,
               RdT0Value    = 5'b00100,
               WrT0Limit    = 5'b00101,
               RdT0Limit    = 5'b00110,
               WrT0Status   = 5'b00111,
               RdT0Status   = 5'b01000,
               WrT1Control  = 5'b01001,
               RdT1Control  = 5'b01010,
               WrT1Value    = 5'b01011,
               RdT1Value    = 5'b01100,
               WrT1Limit    = 5'b01101,
               RdT1Limit    = 5'b01110,
               WrT1Status   = 5'b01111,
               RdT1Status   = 5'b10000,
               Return       = 5'b10001;

    reg [4:0] CS,NS;

    assign Timer0IRQ = Timer0Pending && Timer0Control[2];
    assign Timer1IRQ = Timer1Pending && Timer1Control[2];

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
                if(Busy && RdWr && Address == TIMER0CONTROLADDR) NS=WrT0Control;
                else if(Busy && !RdWr && Address == TIMER0CONTROLADDR) NS=RdT0Control;
                else if(Busy && RdWr && Address == TIMER0VALUEADDR) NS=WrT0Value;
                else if(Busy && !RdWr && Address == TIMER0VALUEADDR) NS=RdT0Value;
                else if(Busy && RdWr && Address == TIMER0LIMITADDR) NS=WrT0Limit;
                else if(Busy && !RdWr && Address == TIMER0LIMITADDR) NS=RdT0Limit;
                else if(Busy && RdWr && Address == TIMER0STATUSADDR) NS=WrT0Status;
                else if(Busy && !RdWr && Address == TIMER0STATUSADDR) NS=RdT0Status;
                else if(Busy && RdWr && Address == TIMER1CONTROLADDR) NS=WrT1Control;
                else if(Busy && !RdWr && Address == TIMER1CONTROLADDR) NS=RdT1Control;
                else if(Busy && RdWr && Address == TIMER1VALUEADDR) NS=WrT1Value;
                else if(Busy && !RdWr && Address == TIMER1VALUEADDR) NS=RdT1Value;
                else if(Busy && RdWr && Address == TIMER1LIMITADDR) NS=WrT1Limit;
                else if(Busy && !RdWr && Address == TIMER1LIMITADDR) NS=RdT1Limit;
                else if(Busy && RdWr && Address == TIMER1STATUSADDR) NS=WrT1Status;
                else if(Busy && !RdWr && Address == TIMER1STATUSADDR) NS=RdT1Status;
                else NS=Idle;
            end
            WrT0Control,RdT0Control,WrT0Value,RdT0Value,
            WrT0Limit,RdT0Limit,WrT0Status,RdT0Status,
            WrT1Control,RdT1Control,WrT1Value,RdT1Value,
            WrT1Limit,RdT1Limit,WrT1Status,RdT1Status:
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
            Return: RespReady = 1'b1;
            default: RespReady = 1'b0;
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Timer0Control <= 32'b0;
            Timer0Value <= 32'b0;
            Timer0Limit <= 32'hFFFF_FFFF;
            Timer0Pending <= 1'b0;
        end
        else
        begin
            if(CS == WrT0Control)
                Timer0Control <= ReceivedData;
            else if(CS == WrT0Value)
                Timer0Value <= ReceivedData;
            else if(CS == WrT0Limit)
                Timer0Limit <= ReceivedData;
            else if(CS == WrT0Status && ReceivedData[0])
                Timer0Pending <= 1'b0;
            else if(Timer0Control[0])
            begin
                if(Timer0Value >= Timer0Limit)
                begin
                    Timer0Pending <= 1'b1;
                    if(Timer0Control[1])
                        Timer0Value <= 32'b0;
                    else
                        Timer0Control[0] <= 1'b0;
                end
                else
                    Timer0Value <= Timer0Value + 1'b1;
            end
        end
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Timer1Control <= 32'b0;
            Timer1Value <= 32'b0;
            Timer1Limit <= 32'hFFFF_FFFF;
            Timer1Pending <= 1'b0;
        end
        else
        begin
            if(CS == WrT1Control)
                Timer1Control <= ReceivedData;
            else if(CS == WrT1Value)
                Timer1Value <= ReceivedData;
            else if(CS == WrT1Limit)
                Timer1Limit <= ReceivedData;
            else if(CS == WrT1Status && ReceivedData[0])
                Timer1Pending <= 1'b0;
            else if(Timer1Control[0])
            begin
                if(Timer1Value >= Timer1Limit)
                begin
                    Timer1Pending <= 1'b1;
                    if(Timer1Control[1])
                        Timer1Value <= 32'b0;
                    else
                        Timer1Control[0] <= 1'b0;
                end
                else
                    Timer1Value <= Timer1Value + 1'b1;
            end
        end
    end

    always@(*)
    begin
        case(Address)
            TIMER0CONTROLADDR: ResponseData = Timer0Control;
            TIMER0VALUEADDR: ResponseData = Timer0Value;
            TIMER0LIMITADDR: ResponseData = Timer0Limit;
            TIMER0STATUSADDR: ResponseData = {31'b0,Timer0Pending};
            TIMER1CONTROLADDR: ResponseData = Timer1Control;
            TIMER1VALUEADDR: ResponseData = Timer1Value;
            TIMER1LIMITADDR: ResponseData = Timer1Limit;
            TIMER1STATUSADDR: ResponseData = {31'b0,Timer1Pending};
            default: ResponseData = 32'b0;
        endcase
    end

endmodule

`default_nettype wire
