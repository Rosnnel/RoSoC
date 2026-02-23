`timescale 1ns / 1ps

module EnReg#(parameter Width=8)(clk,En,IN,OUT);

    input clk,En;
    input[Width-1:0]IN;
    output reg [Width-1:0]OUT;
    
    always@(posedge clk)
    begin
        if(En)
            OUT <= IN;
    end

endmodule
