`timescale 1ns / 1ps
`default_nettype none

// Original register-oriented FSM with a corrected full-width 32x32->64 MAC.
module MACModule
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr,IRQ);

    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output IRQ;
    output reg RespReady;
    output reg [31:0] ResponseData;

    localparam CONTROLADDR = 16'h0800,
               STATUSADDR  = 16'h0804,
               OPERANDAADDR= 16'h0808,
               OPERANDBADDR= 16'h080C,
               RESULTLOADDR= 16'h0810,
               RESULTHIADDR= 16'h0814;

    reg [31:0] MACControl,OperandA,OperandB;
    reg [63:0] Accumulator;
    reg DonePending;
    wire signed [31:0] SignedA,SignedB;
    wire signed [63:0] SignedProduct;
    wire [63:0] UnsignedProduct,Product;

    localparam Idle       = 4'b0000,
               WrControl  = 4'b0001,
               RdControl  = 4'b0010,
               WrStatus   = 4'b0011,
               RdStatus   = 4'b0100,
               WrOperandA = 4'b0101,
               RdOperandA = 4'b0110,
               WrOperandB = 4'b0111,
               RdOperandB = 4'b1000,
               WrResultLo = 4'b1001,
               RdResultLo = 4'b1010,
               WrResultHi = 4'b1011,
               RdResultHi = 4'b1100,
               Execute    = 4'b1101,
               Return     = 4'b1110;

    reg [3:0] CS,NS;

    assign SignedA = OperandA;
    assign SignedB = OperandB;
    assign SignedProduct = SignedA * SignedB;
    assign UnsignedProduct = OperandA * OperandB;
    assign Product = MACControl[9] ? SignedProduct : UnsignedProduct;
    assign IRQ = DonePending && MACControl[10];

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
                else if(Busy && RdWr && Address==OPERANDAADDR) NS=WrOperandA;
                else if(Busy && !RdWr && Address==OPERANDAADDR) NS=RdOperandA;
                else if(Busy && RdWr && Address==OPERANDBADDR) NS=WrOperandB;
                else if(Busy && !RdWr && Address==OPERANDBADDR) NS=RdOperandB;
                else if(Busy && RdWr && Address==RESULTLOADDR) NS=WrResultLo;
                else if(Busy && !RdWr && Address==RESULTLOADDR) NS=RdResultLo;
                else if(Busy && RdWr && Address==RESULTHIADDR) NS=WrResultHi;
                else if(Busy && !RdWr && Address==RESULTHIADDR) NS=RdResultHi;
                else NS=Idle;
            end
            WrControl:
            begin
                if(ReceivedData[0]) NS=Execute;
                else NS=Return;
            end
            Execute:
                NS=Return;
            RdControl,WrStatus,RdStatus,WrOperandA,RdOperandA,
            WrOperandB,RdOperandB,WrResultLo,RdResultLo,
            WrResultHi,RdResultHi:
                NS=Return;
            Return: NS=Idle;
            default: NS=Idle;
        endcase
    end

    always@(*)
    begin
        case(CS)
            Return: RespReady=1'b1;
            default: RespReady=1'b0;
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            MACControl <= 32'b0;
            OperandA <= 32'b0;
            OperandB <= 32'b0;
            Accumulator <= 64'b0;
            DonePending <= 1'b0;
        end
        else
        begin
            if(CS == WrControl)
            begin
                MACControl <= {ReceivedData[31:1],1'b0};
                if(ReceivedData[1]) Accumulator <= 64'b0;
                if(ReceivedData[0]) DonePending <= 1'b0;
            end
            else if(CS == WrStatus && ReceivedData[1])
                DonePending <= 1'b0;
            else if(CS == WrOperandA)
                OperandA <= ReceivedData;
            else if(CS == WrOperandB)
                OperandB <= ReceivedData;
            else if(CS == WrResultLo)
                Accumulator[31:0] <= ReceivedData;
            else if(CS == WrResultHi)
                Accumulator[63:32] <= ReceivedData;
            else if(CS == Execute)
            begin
                if(MACControl[8]) Accumulator <= Accumulator + Product;
                else Accumulator <= Product;
                DonePending <= 1'b1;
            end
        end
    end

    always@(*)
    begin
        case(Address)
            CONTROLADDR: ResponseData=MACControl;
            STATUSADDR: ResponseData={30'b0,DonePending,(CS==Execute)};
            OPERANDAADDR: ResponseData=OperandA;
            OPERANDBADDR: ResponseData=OperandB;
            RESULTLOADDR: ResponseData=Accumulator[31:0];
            RESULTHIADDR: ResponseData=Accumulator[63:32];
            default: ResponseData=32'b0;
        endcase
    end

endmodule

`default_nettype wire
