`timescale 1ns / 1ps

module PC #(parameter Width=32)(clk, reset, Stall, NextPC, CurrentPC);

input clk, reset, Stall;
input [Width-1:0] NextPC;
output reg [Width-1:0] CurrentPC;

always@(posedge clk or posedge reset) 
begin
    if (reset) 
    begin
        CurrentPC <= 32'b0;
    end 
    else if(~Stall)
    begin
        CurrentPC <= NextPC;
    end
end

endmodule

