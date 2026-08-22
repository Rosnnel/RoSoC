`timescale 1ns / 1ps
`default_nettype none

module GenericPWM #(parameter NPWM = 6,
                    parameter Resolution = 8)
(clk,reset,Enable,Prescaler,DC_bus,PWMOut);

    input clk,reset,Enable;
    input [31:0] Prescaler;
    input [(NPWM*Resolution)-1:0] DC_bus;
    output [NPWM-1:0] PWMOut;

    reg [31:0] PrescalerCnt;
    reg [Resolution-1:0] PWMCounter;
    reg PWMTick;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            PrescalerCnt <= 32'b0;
            PWMTick <= 1'b0;
        end
        else if(Enable)
        begin
            if(PrescalerCnt >= Prescaler)
            begin
                PrescalerCnt <= 32'b0;
                PWMTick <= 1'b1;
            end
            else
            begin
                PrescalerCnt <= PrescalerCnt + 1'b1;
                PWMTick <= 1'b0;
            end
        end
        else
        begin
            PrescalerCnt <= 32'b0;
            PWMTick <= 1'b0;
        end
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            PWMCounter <= {Resolution{1'b0}};
        else if(!Enable)
            PWMCounter <= {Resolution{1'b0}};
        else if(PWMTick)
            PWMCounter <= PWMCounter + 1'b1;
    end

    genvar Channel;
    generate
        for(Channel=0; Channel<NPWM; Channel=Channel+1)
        begin : PWM_CHANNEL
            assign PWMOut[Channel] = Enable &&
                (DC_bus[Channel*Resolution +: Resolution] > PWMCounter);
        end
    endgenerate

endmodule

`default_nettype wire
