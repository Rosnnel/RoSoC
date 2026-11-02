// SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
// © 2025 Rosnnel Moncada

module DataWordCounter #(parameter WordLen=8)
(clk,reset,EnCount,SampleEdge,WordFlg);

    input clk,reset;
    input EnCount;
    input SampleEdge;
    output reg WordFlg;
    
    reg [7:0] Count;
    
    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Count <= 8'b0;
            WordFlg <= 1'b0;
        end
        else if(EnCount)
        begin
            if(SampleEdge)
            begin
                if(Count>=WordLen-1)
                begin
                    Count <= 8'b0;
                    WordFlg <= 1'b1;
                end
                else
                begin
                    Count <= Count+1;
                    WordFlg <= 1'b0;
                end
            end
            else
                WordFlg <= 1'b0;
        end
        else
        begin
            Count <= 8'b0;
            WordFlg <= 1'b0;
        end
    end
endmodule
