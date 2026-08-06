module MACModule #(parameter CTRLADDR=16'h0411, STATUSADDR=16'h0412, AAddr=16'h414, 
BAddr=16'h415, ResultAddr=16'h416)
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr);

    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output reg [31:0] ResponseData;
    output reg RespReady;

    reg [31:0] MACControl,MACStatus,OperandA,OperandB,MACResult;
    reg MACBusy;

    localparam Idle = 4'b0000,
                WrControl = 4'b0001,
                RdControl = 4'b0010,
                RdStatus = 4'b0100,
                WrA = 4'b0101,
                RdA = 4'b0110,
                WrB = 4'b0111,
                RdB = 4'b1000,
                WrResult = 4'b1001,
                RdResult = 4'b1010,
                Retrun0 = 4'b1011,
                Retrun1 = 4'b1100,
                Retrun2 = 4'b1101;

    reg [3:0] CS,NS;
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
                if(Busy && !RdWr && Address == CTRLADDR)
                    NS = RdControl;
                else if(Busy && RdWr && Address == CTRLADDR)
                    NS = WrControl;
                else if(Busy && !RdWr && Address == STATUSADDR)
                    NS = RdStatus;
                else if(Busy && !RdWr && Address == AAddr)
                    NS = RdA;
                else if(Busy && RdWr && Address == AAddr)
                    NS = WrA;
                else if(Busy && !RdWr && Address == BAddr)
                    NS = RdB;
                else if(Busy && RdWr && Address == BAddr)
                    NS = WrB;
                else if(Busy && !RdWr && Address == ResultAddr)
                    NS = RdResult;
                else if(Busy && RdWr && Address == ResultAddr)
                    NS = WrResult;
                else
                    NS = Idle;
            end
            RdControl: 
                NS = Retrun0;
            WrControl: 
                NS = Retrun0;
            RdStatus: 
                NS = Retrun0;
            RdA: 
                NS = Retrun0;
            WrA: 
                NS = Retrun0;
            RdB: 
                NS = Retrun0;
            WrB: 
                NS = Retrun0;
            RdResult: 
                NS = Retrun0;
            WrResult: 
                NS = Retrun0;
            Retrun0: 
                if(MACBusy)
                    NS = Retrun0;
                else
                    NS = Retrun1;
            Retrun1:
                NS = Retrun2;
            Retrun2:
                NS = Idle;
            default: 
                NS = Idle;
        endcase
    end

    always@(*)
    begin
        case(CS)
            Retrun2:
                RespReady = 1'b1;
            default: 
                RespReady = 1'b0;
        endcase
    end
    
    always@(posedge clk)
    begin
        if (reset)
        begin
            MACControl <= 32'b0;
            OperandA <= 32'b0;
            OperandB <= 32'b0;
        end
        else if (CS == WrControl)
            MACControl <= ReceivedData;
        else if (CS == WrA)
            OperandA <= ReceivedData;
        else if (CS == WrB)
            OperandB <= ReceivedData; 
    end

    always@(posedge clk)
    begin
        if(CS == RdControl)
            ResponseData <= MACControl;
        else if(CS == RdStatus)
            ResponseData <= MACStatus;
        else if(CS == RdA)
            ResponseData <= OperandA;
        else if(CS == RdB)
            ResponseData <= OperandB;
        else if(CS == RdResult)
            ResponseData <= MACResult;
    end

    /* MAC Control bits Logic 
    bit 0 → START
    bit 1 → CLEAR_ACC
    bit 2 → MODE (0: MUL, 1: MAC)
    bit 3 → SIGNED (0: unsigned, 1: signed)

    MAC Status bits Logic
    bit 0 → DONE
    */

    reg start_d;
    always @(posedge clk)
        start_d <= MACControl[0];

    wire start_pulse = MACControl[0] & ~start_d;
    
    wire clear_acc = MACControl[1];
    wire signed_mode = MACControl[3];
    wire mac_mode    = MACControl[2];

    wire [31:0] mult_unsigned = $unsigned(OperandA) * $unsigned(OperandB);
    wire signed [31:0] mult_signed = $signed(OperandA) * $signed(OperandB);

    wire [31:0] mult = signed_mode ? mult_signed : mult_unsigned;

    always@(posedge clk)
    begin
        if(reset)
        begin
            MACStatus <= 32'b0;
            MACResult <= 32'b0;
            MACBusy <= 1'b0;
        end
        else if (CS == WrResult)
            MACResult <= ReceivedData;
        else
        begin
            if(clear_acc)
            begin
                MACResult <= 32'b0;
                MACStatus[0] <= 1'b0;
                MACBusy <= 1'b0;
            end
            else if(start_pulse && !MACBusy)
            begin
                MACStatus[0] <= 1'b0; // limpiar DONE
                MACBusy <= 1'b1;
                if(mac_mode)
                    MACResult <= MACResult + mult;
                else
                    MACResult <= mult;
            end
            else if(MACBusy)
            begin
                MACBusy <= 1'b0;
                MACStatus[0] <= 1'b1; // DONE
            end
        end
    end

endmodule