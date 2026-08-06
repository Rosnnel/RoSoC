module CICFilter #(parameter N = 4, R = 2, WADC = 12)(clk,reset,En,Xn,Yn,SampleFlg);

    localparam G = $clog2(R),
                Tgrowth = N*G,
                TotalW = WADC + Tgrowth;

    input clk,reset,En;
    input signed [WADC-1:0] Xn;
    output signed [TotalW-1:0] Yn;
    output SampleFlg;

    wire signed [TotalW-1:0] CICOut;

    IntegratorNStage #(.N(N), .R(R), .WADC(WADC)) IntegratorNStage
    (.clk(clk),.reset(reset),.En(En),.Xn(Xn),.Yn(CICOut));
    

    wire signed [TotalW-1:0] DecOut;

    Decimator #(.R(R), .W(TotalW)) Decimator
    (.clk(clk),.reset(reset),.En(En),.Xn(CICOut),.Yn(DecOut),.SampleFlg(SampleFlg));

    CombNStage #(.N(N), .W(TotalW)) CombNStage
    (.clk(clk),.reset(reset),.en(SampleFlg),.Xn(DecOut),.Yn(Yn));

endmodule
