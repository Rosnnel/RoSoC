module IntegratorNStage #(parameter N = 4, R = 2, WADC = 12)(clk,reset,En,Xn,Yn);

    localparam G = $clog2(R),
                Tgrowth = N*G;

    input clk,reset,En;
    input signed [WADC-1:0] Xn;
    output signed [WADC+Tgrowth-1:0] Yn;

    wire signed [WADC+Tgrowth-1:0] STAGEBUS [0:N];
    assign STAGEBUS[0] = Xn;
    assign Yn = STAGEBUS[N];

    genvar i;
    generate
        for(i=0; i<N; i=i+1)
        begin : stage
            localparam WXn  = WADC + i*G;
            localparam WYn = WADC + (i+1)*G;
            
            IntegratorStage #(WXn, WYn) 
            IntegratorStage 
            (
                .clk(clk),
                .reset(reset),
                .En(En),
                .Xn(STAGEBUS[i][WXn-1:0]),
                .Yn(STAGEBUS[i+1][WYn-1:0])
            );
        end
    endgenerate

endmodule
