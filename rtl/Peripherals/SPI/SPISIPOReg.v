// SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
// © 2025 Rosnnel Moncada

module SPISIPOReg #(parameter WordLen=8)
(clk,reset,SampleEdge,EnSIPO,BitOrder,MISO,ReceivedData);

    input clk,reset,SampleEdge,EnSIPO,BitOrder;
    input MISO;
    output [WordLen-1:0] ReceivedData;

    reg [WordLen-1:0] Reg;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            Reg <= {WordLen{1'b0}};
        else if(EnSIPO)
        begin
            if(SampleEdge)
            begin
                if(BitOrder)      //Little Endian
                    Reg <= {MISO,Reg[WordLen-1:1]};
                else                //Big Endian
                    Reg <= {Reg[WordLen-2:0],MISO};
            end
        end
    end

    assign ReceivedData = Reg;

endmodule
