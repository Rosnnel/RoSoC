`timescale 1ns / 1ps
`default_nettype none

// Reusable 1-to-16-bit, mode 0/1/2/3 SPI master. ClockDivider specifies the
// number of PCLK cycles minus one between SCLK edges.
module SPIMasterEngine
(PCLK,PRESET,Start,TxData,BitCount,ClockDivider,CPOL,CPHA,MISO,MOSI,SCLK,
 CSN,Busy,Done,RxData);

    input PCLK,PRESET,Start,CPOL,CPHA,MISO;
    input [15:0] TxData,ClockDivider;
    input [4:0] BitCount;
    output reg MOSI,SCLK,CSN,Busy,Done;
    output reg [15:0] RxData;

    reg [15:0] TxShift, RxShift;
    reg [15:0] DividerCounter;
    reg [4:0] EdgeCount, LatchedBitCount;
    reg LatchedCPOL, LatchedCPHA;

    wire [4:0] LastEdge = (LatchedBitCount << 1) - 1'b1;
    wire LeadingEdge = !EdgeCount[0];

    always@(posedge PCLK or posedge PRESET)
    begin
        if(PRESET)
        begin
            MOSI <= 1'b0;
            SCLK <= 1'b0;
            CSN <= 1'b1;
            Busy <= 1'b0;
            Done <= 1'b0;
            RxData <= 16'b0;
            TxShift <= 16'b0;
            RxShift <= 16'b0;
            DividerCounter <= 16'b0;
            EdgeCount <= 5'b0;
            LatchedBitCount <= 5'b0;
            LatchedCPOL <= 1'b0;
            LatchedCPHA <= 1'b0;
        end
        else
        begin
            Done <= 1'b0;
            if(!Busy)
            begin
                CSN <= 1'b1;
                SCLK <= CPOL;
                if(Start && (BitCount >= 1) && (BitCount <= 16))
                begin
                    Busy <= 1'b1;
                    CSN <= 1'b0;
                    SCLK <= CPOL;
                    TxShift <= TxData << (16-BitCount);
                    RxShift <= 16'b0;
                    DividerCounter <= 16'b0;
                    EdgeCount <= 5'b0;
                    LatchedBitCount <= BitCount;
                    LatchedCPOL <= CPOL;
                    LatchedCPHA <= CPHA;
                    if(!CPHA)
                        MOSI <= TxData[BitCount[3:0]-1'b1];
                    else
                        MOSI <= 1'b0;
                end
            end
            else if(DividerCounter >= ClockDivider)
            begin
                DividerCounter <= 16'b0;
                SCLK <= ~SCLK;

                if(!LatchedCPHA)
                begin
                    if(LeadingEdge)
                        RxShift <= {RxShift[14:0], MISO};
                    else if(EdgeCount != LastEdge)
                    begin
                        TxShift <= {TxShift[14:0], 1'b0};
                        MOSI <= TxShift[14];
                    end
                end
                else
                begin
                    if(LeadingEdge)
                        MOSI <= TxShift[15];
                    else
                    begin
                        RxShift <= {RxShift[14:0], MISO};
                        if(EdgeCount != LastEdge)
                            TxShift <= {TxShift[14:0], 1'b0};
                    end
                end

                if(EdgeCount == LastEdge)
                begin
                    Busy <= 1'b0;
                    Done <= 1'b1;
                    CSN <= 1'b1;
                    SCLK <= LatchedCPOL;
                    if(LatchedCPHA)
                        RxData <= {RxShift[14:0], MISO};
                    else
                        RxData <= RxShift;
                end
                else EdgeCount <= EdgeCount + 1'b1;
            end
            else DividerCounter <= DividerCounter + 1'b1;
        end
    end

endmodule

`default_nettype wire
