// SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
// © 2025 Rosnnel Moncada

module SCLKGenerator
(clk,reset,ClockDivider,CPHA,CPOL,EnSCLK,SCLK,ShiftEdge,SampleEdge);

    input clk,reset,CPHA,CPOL;
    input EnSCLK;
    input [31:0] ClockDivider;
    output ShiftEdge;
    output SampleEdge;
    output SCLK;
    
    reg Flg;
    reg [31:0]Count;
    wire [31:0] EffectiveDivider =
        (ClockDivider == 0) ? 32'd1 : ClockDivider;
    
    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            Count <= 32'b0;
            Flg <= 1'b0;
        end
        else if(EnSCLK)
        begin            
            if(Count>=EffectiveDivider-1'b1)
            begin
                Flg <= ~Flg;
                Count <= 32'b0;
            end
            else
            begin
                Count <= Count+1;
            end
        end 
        else
        begin
            Count<=32'b0;
            Flg <= 1'b0;
        end
    end
    
    assign SCLK = (CPOL) ? ~Flg:Flg;
    
    reg R0,R1;
    
    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            /* Asynchronous controls require constant reset values in Cyclone IV. */
            R0 <= 1'b0;
            R1 <= 1'b0;
        end
        else if(!EnSCLK)
        begin
            R0 <= SCLK;
            R1 <= SCLK;
        end
        else
        begin
            R0<=SCLK;
            R1<=R0;
        end
    end
    wire RsgnEdge, FllEdge;
    assign RsgnEdge = EnSCLK && R0 && ~R1,
           FllEdge  = EnSCLK && ~R0 && R1;

    wire leadigngEdge, trailingEdge;
    assign leadigngEdge = (~CPOL) ? RsgnEdge : FllEdge,
           trailingEdge = (~CPOL) ? FllEdge : RsgnEdge;

    assign ShiftEdge = (~CPHA) ? trailingEdge : leadigngEdge;
    assign SampleEdge = (CPHA) ? trailingEdge : leadigngEdge;

endmodule
