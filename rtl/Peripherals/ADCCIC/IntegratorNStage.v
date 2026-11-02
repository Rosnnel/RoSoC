module IntegratorNStage #(parameter N = 4, R = 2, WADC = 12)(clk,reset,En,Xn,Yn);

    localparam G = $clog2(R),
                Tgrowth = N*G;

    input clk,reset,En;
    input signed [WADC-1:0] Xn;
    output signed [WADC+Tgrowth-1:0] Yn;

    wire signed [WADC+Tgrowth-1:0] STAGEBUS [0:N];
    assign STAGEBUS[0] = {{Tgrowth{Xn[WADC-1]}},Xn};
    assign Yn = STAGEBUS[N];

    genvar i;
    generate
        for(i=0; i<N; i=i+1)
        begin : stage
            /*
             * Every integrator uses the complete CIC word length. Using a
             * progressively wider accumulator truncates at different modulo
             * boundaries in every stage. A sustained step then creates large
             * false comb transients whenever an early stage wraps. Equal
             * widths preserve the modulo arithmetic required by a CIC.
             */
            IntegratorStage #(.WIN(WADC+Tgrowth),
                              .WOUT(WADC+Tgrowth))
            IntegratorStage 
            (
                .clk(clk),
                .reset(reset),
                .En(En),
                .Xn(STAGEBUS[i]),
                .Yn(STAGEBUS[i+1])
            );
        end
    endgenerate

endmodule
