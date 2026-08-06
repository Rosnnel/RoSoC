module CombNStage #(parameter N=4, W=16)(clk,reset,en,Xn,Yn);

    input clk,reset,en;
    input signed [W-1:0] Xn;
    output signed [W-1:0] Yn;

    wire signed [W-1:0] STAGEBUS [0:N];

    assign STAGEBUS[0] = Xn;
    assign Yn = STAGEBUS[N];
    
    genvar i;
    generate
        for(i=0; i<N; i=i+1)
        begin : comb_stage
            CombFilter #(W) 
            CombFilter_Xnst 
            (
                .clk(clk),
                .reset(reset),
                .en(en),
                .Xn(STAGEBUS[i]),
                .Yn(STAGEBUS[i+1])
            );           
        end
    endgenerate


endmodule 