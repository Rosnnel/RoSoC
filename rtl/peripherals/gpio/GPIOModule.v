`timescale 1ns / 1ps
`default_nettype none

module GPIOModule #(parameter Width = 16,
                    parameter DIRADDR = 16'h0100,
                    parameter DATADDR = 16'h0104,
                    parameter INADDR  = 16'h0108)
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr,
 GPIOINOUT);

    inout [Width-1:0] GPIOINOUT;
    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output reg RespReady;
    output reg [31:0] ResponseData;

    reg [Width-1:0] GPIODir,GPIOData,GPIOINOUTSync1,GPIOINOUTSync2;

    localparam Idle    = 3'b000,
               WrDir   = 3'b001,
               RdDir   = 3'b010,
               WrData  = 3'b011,
               RdData  = 3'b100,
               RdInput = 3'b101,
               Return  = 3'b110;

    reg [2:0] CS,NS;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            GPIOINOUTSync1 <= {Width{1'b0}};
            GPIOINOUTSync2 <= {Width{1'b0}};
        end
        else
        begin
            GPIOINOUTSync1 <= GPIOINOUT;
            GPIOINOUTSync2 <= GPIOINOUTSync1;
        end
    end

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
                if(Busy && !RdWr && Address == DIRADDR)
                    NS = RdDir;
                else if(Busy && RdWr && Address == DIRADDR)
                    NS = WrDir;
                else if(Busy && !RdWr && Address == DATADDR)
                    NS = RdData;
                else if(Busy && RdWr && Address == DATADDR)
                    NS = WrData;
                else if(Busy && !RdWr && Address == INADDR)
                    NS = RdInput;
                else
                    NS = Idle;
            end
            WrDir,RdDir,WrData,RdData,RdInput:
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
            GPIODir <= {Width{1'b0}};
            GPIOData <= {Width{1'b0}};
        end
        else if(CS == WrDir)
            GPIODir <= ReceivedData[Width-1:0];
        else if(CS == WrData)
            GPIOData <= (GPIOData & ~GPIODir) |
                        (ReceivedData[Width-1:0] & GPIODir);
    end

    always@(*)
    begin
        case(Address)
            DIRADDR:
                ResponseData = {{(32-Width){1'b0}},GPIODir};
            DATADDR:
                ResponseData = {{(32-Width){1'b0}},
                    (GPIOData & GPIODir) | (GPIOINOUTSync2 & ~GPIODir)};
            INADDR:
                ResponseData = {{(32-Width){1'b0}},GPIOINOUTSync2};
            default:
                ResponseData = 32'b0;
        endcase
    end

    genvar PinIndex;
    generate
        for(PinIndex=0; PinIndex<Width; PinIndex=PinIndex+1)
        begin : GPIO_TRISTATE
            assign GPIOINOUT[PinIndex] = GPIODir[PinIndex] ?
                                         GPIOData[PinIndex] : 1'bz;
        end
    endgenerate

endmodule

`default_nettype wire
