module CICFilter #(parameter N = 4, MaxRate = 256, WADC = 12)
(clk,reset,Clear,En,Rate,Xn,Yn,SampleFlg,OutputValid);

    localparam G = $clog2(MaxRate),
                Tgrowth = N*G,
                TotalW = WADC + Tgrowth;

    input clk,reset,Clear,En;
    input [15:0] Rate;
    input signed [WADC-1:0] Xn;
    output signed [TotalW-1:0] Yn;
    output SampleFlg;
    output reg OutputValid;

    wire FilterReset = reset || Clear;

    wire signed [TotalW-1:0] CICOut;

    IntegratorNStage #(.N(N), .R(MaxRate), .WADC(WADC)) IntegratorNStage
    (.clk(clk),.reset(FilterReset),.En(En),.Xn(Xn),.Yn(CICOut));
    

    wire signed [TotalW-1:0] DecOut;

    Decimator #(.MaxRate(MaxRate), .W(TotalW)) Decimator
    (.clk(clk),.reset(FilterReset),.En(En),.Rate(Rate),.Xn(CICOut),
    .Yn(DecOut),.SampleFlg(SampleFlg));

    CombNStage #(.N(N), .W(TotalW)) CombNStage
    (.clk(clk),.reset(FilterReset),.en(SampleFlg),.Xn(DecOut),.Yn(Yn));

    reg [N-1:0] ValidStages;

    always@(posedge clk or posedge FilterReset)
    begin
        if(FilterReset)
        begin
            ValidStages <= {N{1'b0}};
            OutputValid <= 1'b0;
        end
        else
        begin
            OutputValid <= 1'b0;
            if(SampleFlg)
            begin
                ValidStages <= {ValidStages[N-2:0],1'b1};
                OutputValid <= ValidStages[N-1];
            end
        end
    end

endmodule
