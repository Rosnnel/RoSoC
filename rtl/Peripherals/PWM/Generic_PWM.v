//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`default_nettype none

module Generic_PWM #(parameter NPWM = 5,Resolution = 8)
(clk,reset,Enable,Prescaler,DC_bus,PWMOut);

    input clk,reset,Enable;
    input [31:0] Prescaler;
    input [NPWM*Resolution-1:0] DC_bus;

    output [NPWM-1:0] PWMOut;

    reg [31:0] PrescalerCnt;
    reg PWMTick;
    wire [31:0] EffectivePrescaler = (Prescaler == 0) ? 32'd1 : Prescaler;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            PrescalerCnt <= 32'b0;
            PWMTick <= 1'b0;
        end
        else if(Enable)
        begin
            if(PrescalerCnt >= EffectivePrescaler-1'b1)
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

    reg [Resolution-1:0] PWMCounter;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            PWMCounter <= {Resolution{1'b0}};
        else if(PWMTick)
            PWMCounter <= PWMCounter + 1'b1;
    end

    genvar i;
    generate
        for(i=0; i<NPWM; i=i+1)
        begin : PWM
            assign PWMOut[i] = Enable &&
            (DC_bus[i*Resolution +: Resolution] > PWMCounter) ?
            1'b1 : 1'b0;
        end
    endgenerate

endmodule

`default_nettype wire
