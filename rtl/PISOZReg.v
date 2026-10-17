// SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
// © 2025 Rosnnel Moncada

module PISOZReg #(parameter WordLen=8)
(clk,reset,CPHA,ShiftEdge,EnPISO,LoadPISO,WordFlg,TristateMode,BitOrder,DataIN,MOSI,
HBReceviedData);

    input TristateMode;
    input clk,reset,CPHA,ShiftEdge,EnPISO,LoadPISO,WordFlg,BitOrder;
    input [WordLen-1:0] DataIN;
    output [WordLen-1:0]HBReceviedData;
    inout MOSI;

    reg [WordLen-1:0] TXReg,RXReg;
    reg FirstShift;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            TXReg <= {WordLen{1'b0}};
            RXReg <= {WordLen{1'b0}};
            FirstShift <= 1'b0;
        end
        else if(EnPISO)
        begin
            if(TristateMode) //Transmitting Data
            begin
                if(LoadPISO)
                begin
                    TXReg <= DataIN;
                    FirstShift <= 1'b1;
                end
                else if(ShiftEdge && ~WordFlg)
                begin
                    if(CPHA && FirstShift)
                        FirstShift <= 1'b0;
                    else
                    begin
                        FirstShift <= 1'b0;
                        if(BitOrder)      //Little Endian
                            TXReg <= {1'b0,TXReg[WordLen-1:1]};
                        else                //Big Endian
                            TXReg <= {TXReg[WordLen-2:0],1'b0};
                    end
                end
            end
            else if(~TristateMode) //Receiving Data
            begin
                if(ShiftEdge && ~WordFlg)
                begin
                    if(~BitOrder)      //Little Endian
                        RXReg <= {MOSI,RXReg[WordLen-1:1]};
                    else                //Big Endian
                        RXReg <= {RXReg[WordLen-2:0],MOSI};
                end
            end
        end
    end

    assign MOSI = (TristateMode) ? ((BitOrder) ? TXReg[0] : TXReg[WordLen-1]) : 1'bz;
    assign HBReceviedData = RXReg;

endmodule
