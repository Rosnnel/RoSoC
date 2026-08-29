module CombFilter #(parameter W=16)(clk,reset,en,Xn,Yn);

    input clk,reset,en;
    input signed [W-1:0] Xn;
    output reg signed [W-1:0]Yn;

    reg signed [W-1:0]Reg;

    
    always @(posedge clk or posedge reset) 
    begin
        if (reset) 
        begin
            Reg <= 0;
            Yn <= 0;
        end 
        else if (en) 
        begin
            Yn <= Xn - Reg;  
            Reg <= Xn;       
        end
    end

endmodule
