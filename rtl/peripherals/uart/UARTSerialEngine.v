`timescale 1ns / 1ps
`default_nettype none

module UARTSerialEngine
(clk,reset,RX,TX,StartTX,TXData,BaudDivider,TXEnable,RXEnable,
 ParityEnable,OddParity,ClearRXValid,ClearErrors,TXBusy,RXBusy,RXData,
 RXValid,RXOverrun,RXFramingError,RXParityError);

    input clk,reset,RX,StartTX,TXEnable,RXEnable;
    input ParityEnable,OddParity,ClearRXValid,ClearErrors;
    input [7:0] TXData;
    input [31:0] BaudDivider;
    output reg TX,TXBusy,RXBusy,RXValid,RXOverrun;
    output reg RXFramingError,RXParityError;
    output reg [7:0] RXData;

    reg [7:0] TXShift,RXShift;
    reg [3:0] TXPhase,RXPhase;
    reg [31:0] TXClock,RXClock;
    reg RXMeta,RXSync,RXPrevious;
    wire TXParity;

    assign TXParity = OddParity ? ~(^TXShift) : ^TXShift;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            TX <= 1'b1;
            TXBusy <= 1'b0;
            TXShift <= 8'b0;
            TXPhase <= 4'b0;
            TXClock <= 32'b0;
            RXMeta <= 1'b1;
            RXSync <= 1'b1;
            RXPrevious <= 1'b1;
            RXBusy <= 1'b0;
            RXShift <= 8'b0;
            RXData <= 8'b0;
            RXPhase <= 4'b0;
            RXClock <= 32'b0;
            RXValid <= 1'b0;
            RXOverrun <= 1'b0;
            RXFramingError <= 1'b0;
            RXParityError <= 1'b0;
        end
        else
        begin
            RXMeta <= RX;
            RXSync <= RXMeta;
            RXPrevious <= RXSync;

            if(StartTX && TXEnable && !TXBusy)
            begin
                TXShift <= TXData;
                TXBusy <= 1'b1;
                TXPhase <= 4'b0;
                TXClock <= 32'b0;
                TX <= 1'b0;
            end
            else if(TXBusy)
            begin
                if(TXClock >= BaudDivider)
                begin
                    TXClock <= 32'b0;
                    if(TXPhase < 4'd8)
                    begin
                        TX <= TXShift[TXPhase[2:0]];
                        TXPhase <= TXPhase + 1'b1;
                    end
                    else if((TXPhase == 4'd8) && ParityEnable)
                    begin
                        TX <= TXParity;
                        TXPhase <= 4'd9;
                    end
                    else if((TXPhase == 4'd8) || (TXPhase == 4'd9))
                    begin
                        TX <= 1'b1;
                        TXPhase <= 4'd10;
                    end
                    else
                    begin
                        TXBusy <= 1'b0;
                        TX <= 1'b1;
                    end
                end
                else TXClock <= TXClock + 1'b1;
            end

            if(RXEnable)
            begin
                if(!RXBusy && RXPrevious && !RXSync)
                begin
                    RXBusy <= 1'b1;
                    RXPhase <= 4'b0;
                    RXClock <= 32'b0;
                end
                else if(RXBusy)
                begin
                    if(RXClock >= ((RXPhase == 0) ?
                       (BaudDivider >> 1) : BaudDivider))
                    begin
                        RXClock <= 32'b0;
                        if(RXPhase == 0)
                        begin
                            if(RXSync) RXBusy <= 1'b0;
                            else RXPhase <= 4'd1;
                        end
                        else if(RXPhase <= 4'd8)
                        begin
                            RXShift[RXPhase[2:0]-1'b1] <= RXSync;
                            RXPhase <= RXPhase + 1'b1;
                        end
                        else if((RXPhase == 4'd9) && ParityEnable)
                        begin
                            RXParityError <= (RXSync !=
                                (OddParity ? ~(^RXShift) : ^RXShift));
                            RXPhase <= 4'd10;
                        end
                        else
                        begin
                            RXFramingError <= !RXSync;
                            if(RXValid) RXOverrun <= 1'b1;
                            RXData <= RXShift;
                            RXValid <= 1'b1;
                            RXBusy <= 1'b0;
                        end
                    end
                    else RXClock <= RXClock + 1'b1;
                end
            end
            else RXBusy <= 1'b0;

            if(ClearRXValid) RXValid <= 1'b0;
            if(ClearErrors)
            begin
                RXOverrun <= 1'b0;
                RXFramingError <= 1'b0;
                RXParityError <= 1'b0;
            end
        end
    end

endmodule

`default_nettype wire
