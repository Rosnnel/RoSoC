module Decimator #(parameter R=2, W=16)(clk,reset,En,Xn,Yn,SampleFlg);

    localparam SampleW = $clog2(R);

    input clk,reset,En;
    input signed [W-1:0] Xn;
    output reg signed [W-1:0] Yn;
    output SampleFlg;

    reg [SampleW-1:0] SampleCount;
    
    always @(posedge clk or posedge reset) 
    begin
        if (reset) 
        begin
            SampleCount <= 0;
            Yn <= 0;
        end 
        else if (En)
        begin
            if (SampleCount == R-1) 
            begin
                SampleCount <= 0;
                Yn <= Xn;
            end 
            else 
            begin
                SampleCount <= SampleCount + 1;
            end
        end
    end

    assign SampleFlg = (SampleCount == R-1) ? 1'b1: 1'b0;

endmodule
