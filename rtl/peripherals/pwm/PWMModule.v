`timescale 1ns / 1ps
`default_nettype none

module PWMModule #(parameter Resolution = 8)
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr,PWMOut);

    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output [5:0] PWMOut;
    output reg [31:0] ResponseData;
    output reg RespReady;

    localparam CONTROLADDR    = 16'h0500,
               PRESCALERADDR = 16'h0504,
               PWM0ADDR      = 16'h0508,
               PWM1ADDR      = 16'h050C,
               PWM2ADDR      = 16'h0510,
               PWM3ADDR      = 16'h0514,
               PWM4ADDR      = 16'h0518,
               PWM5ADDR      = 16'h051C;

    reg PWMEnable;
    reg [31:0] PWMControl,PWMPrescaler;
    reg [Resolution-1:0] PWM0DC,PWM1DC,PWM2DC;
    reg [Resolution-1:0] PWM3DC,PWM4DC,PWM5DC;
    wire [(6*Resolution)-1:0] DC_bus;

    localparam Idle        = 5'b00000,
               WrControl   = 5'b00001,
               RdControl   = 5'b00010,
               WrPrescaler = 5'b00011,
               RdPrescaler = 5'b00100,
               WrPWM0      = 5'b00101,
               RdPWM0      = 5'b00110,
               WrPWM1      = 5'b00111,
               RdPWM1      = 5'b01000,
               WrPWM2      = 5'b01001,
               RdPWM2      = 5'b01010,
               WrPWM3      = 5'b01011,
               RdPWM3      = 5'b01100,
               WrPWM4      = 5'b01101,
               RdPWM4      = 5'b01110,
               WrPWM5      = 5'b01111,
               RdPWM5      = 5'b10000,
               Return      = 5'b10001;

    reg [4:0] CS,NS;

    assign DC_bus = {PWM5DC,PWM4DC,PWM3DC,PWM2DC,PWM1DC,PWM0DC};

    GenericPWM #(.NPWM(6),.Resolution(Resolution)) PWMGenerator
    (.clk(clk),.reset(reset),.Enable(PWMEnable),
    .Prescaler(PWMPrescaler),.DC_bus(DC_bus),.PWMOut(PWMOut));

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
                else if(Busy && RdWr && Address==PRESCALERADDR) NS=WrPrescaler;
                else if(Busy && !RdWr && Address==PRESCALERADDR) NS=RdPrescaler;
                else if(Busy && RdWr && Address==PWM0ADDR) NS=WrPWM0;
                else if(Busy && !RdWr && Address==PWM0ADDR) NS=RdPWM0;
                else if(Busy && RdWr && Address==PWM1ADDR) NS=WrPWM1;
                else if(Busy && !RdWr && Address==PWM1ADDR) NS=RdPWM1;
                else if(Busy && RdWr && Address==PWM2ADDR) NS=WrPWM2;
                else if(Busy && !RdWr && Address==PWM2ADDR) NS=RdPWM2;
                else if(Busy && RdWr && Address==PWM3ADDR) NS=WrPWM3;
                else if(Busy && !RdWr && Address==PWM3ADDR) NS=RdPWM3;
                else if(Busy && RdWr && Address==PWM4ADDR) NS=WrPWM4;
                else if(Busy && !RdWr && Address==PWM4ADDR) NS=RdPWM4;
                else if(Busy && RdWr && Address==PWM5ADDR) NS=WrPWM5;
                else if(Busy && !RdWr && Address==PWM5ADDR) NS=RdPWM5;
                else NS=Idle;
            end
            WrControl,RdControl,WrPrescaler,RdPrescaler,
            WrPWM0,RdPWM0,WrPWM1,RdPWM1,WrPWM2,RdPWM2,
            WrPWM3,RdPWM3,WrPWM4,RdPWM4,WrPWM5,RdPWM5:
                NS = Return;
            Return: NS = Idle;
            default: NS = Idle;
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
            PWMControl <= 32'b0;
            PWMPrescaler <= 32'd1000;
            PWM0DC <= {Resolution{1'b0}};
            PWM1DC <= {Resolution{1'b0}};
            PWM2DC <= {Resolution{1'b0}};
            PWM3DC <= {Resolution{1'b0}};
            PWM4DC <= {Resolution{1'b0}};
            PWM5DC <= {Resolution{1'b0}};
            PWMEnable <= 1'b0;
        end
        else
        begin
            if(CS == WrControl)
            begin
                PWMControl <= ReceivedData;
                PWMEnable <= ReceivedData[0];
            end
            else if(CS == WrPrescaler) PWMPrescaler <= ReceivedData;
            else if(CS == WrPWM0) PWM0DC <= ReceivedData[Resolution-1:0];
            else if(CS == WrPWM1) PWM1DC <= ReceivedData[Resolution-1:0];
            else if(CS == WrPWM2) PWM2DC <= ReceivedData[Resolution-1:0];
            else if(CS == WrPWM3) PWM3DC <= ReceivedData[Resolution-1:0];
            else if(CS == WrPWM4) PWM4DC <= ReceivedData[Resolution-1:0];
            else if(CS == WrPWM5) PWM5DC <= ReceivedData[Resolution-1:0];
        end
    end

    always@(*)
    begin
        case(Address)
            CONTROLADDR: ResponseData = PWMControl;
            PRESCALERADDR: ResponseData = PWMPrescaler;
            PWM0ADDR: ResponseData = {{(32-Resolution){1'b0}},PWM0DC};
            PWM1ADDR: ResponseData = {{(32-Resolution){1'b0}},PWM1DC};
            PWM2ADDR: ResponseData = {{(32-Resolution){1'b0}},PWM2DC};
            PWM3ADDR: ResponseData = {{(32-Resolution){1'b0}},PWM3DC};
            PWM4ADDR: ResponseData = {{(32-Resolution){1'b0}},PWM4DC};
            PWM5ADDR: ResponseData = {{(32-Resolution){1'b0}},PWM5DC};
            default: ResponseData = 32'b0;
        endcase
    end

endmodule

`default_nettype wire
