module GPIOModule #(parameter DIRADDR = 16'h0409, DATADDR = 16'h040a)
(clk,reset,RespReady,Address,ReceivedData,WriteStrobes,ResponseData,Busy,RdWr,
GPIOInput,GPIOOutput,GPIODirection);

    input clk,reset,RdWr,Busy;
    input [15:0] GPIOInput;
    // GPIO is intentionally 16-bit while its APB interface remains 32-bit.
    /* verilator lint_off UNUSEDSIGNAL */
    input [31:0] ReceivedData;
    input [3:0] WriteStrobes;
    /* verilator lint_on UNUSEDSIGNAL */
    input [15:0] Address;
    output [15:0] GPIOOutput,GPIODirection;
    output reg RespReady;
    output reg [31:0] ResponseData;

    reg [15:0] GPIODir,GPIOData,GPIOInputSync1,GPIOInputSync2;

    assign GPIOOutput = GPIOData;
    assign GPIODirection = GPIODir;

    function [15:0] MergeWrite16;
        input [15:0] CurrentValue;
        input [15:0] NewValue;
        input [1:0] Strobes;
        begin
            MergeWrite16 = CurrentValue;
            if(Strobes[0]) MergeWrite16[7:0] = NewValue[7:0];
            if(Strobes[1]) MergeWrite16[15:8] = NewValue[15:8];
        end
    endfunction

    wire [15:0] MergedGPIODir =
        MergeWrite16(GPIODir,ReceivedData[15:0],WriteStrobes[1:0]);
    wire [15:0] MergedGPIOData =
        MergeWrite16(GPIOData,ReceivedData[15:0],WriteStrobes[1:0]);

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            GPIOInputSync1 <= 16'b0;
            GPIOInputSync2 <= 16'b0;
        end
        else
        begin
            GPIOInputSync1 <= GPIOInput;
            GPIOInputSync2 <= GPIOInputSync1;
        end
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
            GPIODir <= MergedGPIODir;
        else if(CS == WrData)
            GPIOData <= (GPIOData & ~GPIODir) |
                        (MergedGPIOData & GPIODir);
    end

    always@(*)
    begin
        case(Address)
            DIRADDR:
                ResponseData={16'h0000,GPIODir};
            DATADDR:
                ResponseData={16'h0000,(GPIOData & GPIODir)|
                              (GPIOInputSync2 & ~GPIODir)};
            default:
                ResponseData=32'b0;
        endcase
    end
endmodule
