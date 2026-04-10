module GPIOModule #(parameter DIRADDR = 16'h0409, DATADDR = 16'h040a)
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr,GPIOINOUT);

    inout  [15:0] GPIOINOUT;
    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output reg RespReady;
    output reg [31:0] ResponseData;

    reg [15:0] GPIODir,GPIOData,GPIOINOUTSync1,GPIOINOUTSync2;

    always@(posedge clk)
    begin
        GPIOINOUTSync1 <= GPIOINOUT;
        GPIOINOUTSync2 <= GPIOINOUTSync1;
    end

    localparam Idle = 3'b00,
                WrDir = 3'b001,
                RdDir = 3'b010,
                WrData = 3'b011,
                RdData = 3'b100,
                Return = 3'b101;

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
                if(Busy && !RdWr && Address == DIRADDR)
                    NS = RdDir;
                else if(Busy && RdWr && Address == DIRADDR)
                    NS = WrDir;
                else if(Busy && !RdWr && Address == DATADDR)
                    NS = RdData;
                else if(Busy && RdWr && Address == DATADDR)
                    NS = WrData;
                else
                    NS = Idle;
            end
            RdDir:
                NS = Return;
            WrDir:
                NS = Return;
            RdData:
                NS = Return;
            WrData:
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
            RdDir:
                RespReady = 1'b0;
            WrDir:
                RespReady = 1'b0;
            RdData:
                RespReady = 1'b0;
            WrData:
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
            GPIODir <= 16'h0000;
            GPIOData <= 16'h0000;
        end
        else if(CS == WrDir)
            GPIODir <= ReceivedData[15:0];
        else if(CS == WrData)
            GPIOData <= (GPIOData & ~GPIODir) | (ReceivedData[15:0] & GPIODir);
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            ResponseData <= 32'h00000000;
        else if(CS == RdDir)
            ResponseData <= {16'h0000,GPIODir};
        else if(CS == RdData)
				ResponseData <= {16'h0000,(GPIOData & GPIODir)|(GPIOINOUTSync2 & ~GPIODir)};
    end


    genvar i;
    generate
        for(i=0; i<16; i=i+1)
        begin : GPIO_TRISTATE
            assign GPIOINOUT[i] = (GPIODir[i]) ? GPIOData[i] : 1'bz;
        end
    endgenerate
endmodule
