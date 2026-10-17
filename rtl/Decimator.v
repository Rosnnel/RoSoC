module Decimator #(parameter MaxRate=256, W=16)
(clk,reset,En,Rate,Xn,Yn,SampleFlg);

    input clk,reset,En;
    input [15:0] Rate;
    input signed [W-1:0] Xn;
    output reg signed [W-1:0] Yn;
    output reg SampleFlg;

    reg [15:0] SampleCount;
    wire [15:0] EffectiveRate = (Rate == 0) ? 16'd1 :
                                (Rate > MaxRate) ? MaxRate : Rate;
    
    always @(posedge clk or posedge reset) 
    begin
        if (reset) 
        begin
            SampleCount <= 0;
            Yn <= 0;
            SampleFlg <= 1'b0;
        end 
        else
        begin
            SampleFlg <= 1'b0;
            if(En)
            begin
                if (SampleCount >= EffectiveRate-1'b1)
                begin
                    SampleCount <= 0;
                    Yn <= Xn;
                    SampleFlg <= 1'b1;
                end
                else
                    SampleCount <= SampleCount + 1'b1;
            end
        end
    end

endmodule
