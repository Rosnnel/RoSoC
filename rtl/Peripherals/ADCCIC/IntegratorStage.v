module IntegratorStage #(parameter WIN = 16, WOUT = 20)(clk,reset,En,Xn,Yn);


    localparam DiffW = WOUT - WIN;

    input clk,reset,En;
    input signed [WIN-1:0] Xn;
    output signed [WOUT-1:0] Yn;

    reg signed [WOUT-1:0] AccReg;

    wire signed [WOUT-1:0] SignedXn = {{DiffW{Xn[WIN-1]}}, Xn};
    wire signed [WOUT-1:0] SUM;
    assign SUM = AccReg + SignedXn;

    always @(posedge clk or posedge reset) 
    begin
        if (reset) 
        begin
            AccReg <= 0;
        end 
        else if (En)
        begin
            AccReg <= SUM;
        end
    end

     
    assign Yn = AccReg;
     

endmodule
