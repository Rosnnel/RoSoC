module TimerModule #(parameter CONTROLADDR = 16'h040b, VALUEADDR = 16'h040c, LIMITADDR = 16'h040d)
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr);

    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output reg [31:0] ResponseData;
    output reg RespReady;

    reg [31:0] TimerControl,TimerValue,TimerLimit;

    localparam Idle = 3'b000,
                WrControl = 3'b001,
                RdControl = 3'b010,
                WrValue = 3'b011,
                RdValue = 3'b100,
                WrLimit = 3'b101,
                RdLimit = 3'b110,
                Return = 3'b111;
    
    reg [2:0] CS,NS;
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
                else if(Busy && !RdWr && Address == VALUEADDR)
                    NS = RdValue;
                else if(Busy && RdWr && Address == VALUEADDR)
                    NS = WrValue;
                else if(Busy && !RdWr && Address == LIMITADDR)
                    NS = RdLimit;
                else if(Busy && RdWr && Address == LIMITADDR)
                    NS = WrLimit;
                else
                    NS = Idle;
            end
            RdControl:
                NS = Return;
            WrControl:
                NS = Return;
            RdValue:
                NS = Return;
            WrValue:
                NS = Return;
            RdLimit:
                NS = Return;
            WrLimit:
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
            Idle:
                RespReady = 1'b0;
            RdControl:
                RespReady = 1'b0;
            WrControl:
                RespReady = 1'b0;
            RdValue:
                RespReady = 1'b0;
            WrValue:
                RespReady = 1'b0;
            RdLimit:
                RespReady = 1'b0;
            WrLimit:
                RespReady = 1'b0;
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
            TimerControl <= 32'b0;
            TimerValue <= 32'b0;
            TimerLimit <= 32'b0;
        end
        else if(CS == WrControl)
            TimerControl <= ReceivedData;
        else if(CS == WrValue)
            TimerValue <= ReceivedData;
        else if(CS == WrLimit)
            TimerLimit <= ReceivedData;
        else 
        begin
            if(TimerControl == 32'h00000001)
            begin
                if(TimerValue < TimerLimit)
                    TimerValue <= TimerValue + 1;
                else
                    TimerValue <= TimerValue;
            end
        end
    end

    always@(*)
    begin
        case(CS)
            RdControl:
                ResponseData = TimerControl;
            RdValue:
                ResponseData = TimerValue;
            RdLimit:
                ResponseData = TimerLimit;
            default:
                ResponseData = TimerValue;
        endcase
    end
endmodule
