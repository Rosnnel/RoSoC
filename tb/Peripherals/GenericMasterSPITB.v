`timescale 1ns / 1ps

module GenericMasterSPITB;

    reg clk,reset,CPOL,CPHA,SPIGo,MISO;
    reg [7:0] SendData,SlaveResponse;
    wire MOSI,SS,TxBusy,RxBusy,WordFlg,SCLK;
    wire [7:0] ReceivedData;
    reg [7:0] SlaveCaptured;
    integer ResponseIndex,CaptureCount,Errors,Timeout;

    Generic_MasterSPI #(.SysClk(1000000),.SPIClkFreq(250000),.WordLen(8)) UUT
    (.clk(clk),.reset(reset),.ClockDivider(32'd2),.CPOL(CPOL),.CPHA(CPHA),
    .SPIGo(SPIGo),.SPIMode(1'b0),.RxBusy(RxBusy),.SS(SS),
    .TxBusy(TxBusy),.SendData(SendData),.MOSI(MOSI),
    .ReceivedData(ReceivedData),.MISO(MISO),.BitOrder(1'b0),
    .WordFlg(WordFlg),.SCLK(SCLK));

    always #5 clk=!clk;

    task Check;
        input Condition;
        input [8*80-1:0] Message;
        begin
            if(!Condition)
            begin
                Errors=Errors+1;
                $display("ERROR: %0s",Message);
            end
        end
    endtask

    always@(negedge SS)
    begin
        ResponseIndex=7;
        SlaveCaptured=8'b0;
        CaptureCount=0;
        if(!CPHA)
        begin
            MISO=SlaveResponse[7];
            ResponseIndex=6;
        end
    end

    always@(posedge clk)
    begin
        if(!SS && UUT.ShiftEdge && CPHA)
        begin
            MISO <= SlaveResponse[ResponseIndex];
            ResponseIndex <= ResponseIndex-1;
        end
        else if(!SS && UUT.ShiftEdge && !CPHA && ResponseIndex >= 0)
        begin
            MISO <= SlaveResponse[ResponseIndex];
            ResponseIndex <= ResponseIndex-1;
        end

        if(!SS && UUT.SampleEdge && CaptureCount < 8)
        begin
            SlaveCaptured <= {SlaveCaptured[6:0],MOSI};
            CaptureCount <= CaptureCount+1;
        end
    end

    task Transfer;
        input ModeCPOL,ModeCPHA;
        input [7:0] MasterWord,ReturnWord;
        begin
            CPOL=ModeCPOL;
            CPHA=ModeCPHA;
            SendData=MasterWord;
            SlaveResponse=ReturnWord;
            @(negedge clk);
            SPIGo=1'b1;
            @(negedge clk);
            SPIGo=1'b0;
            Timeout=0;
            while(!WordFlg && Timeout<300)
            begin
                @(posedge clk);
                #1;
                Timeout=Timeout+1;
            end
            Check(Timeout<300,"SPI transfer completes");
            repeat(3) @(posedge clk);
            #1;
            $display("SPI mode %0d internal=%0d: TX expected=%02h captured=%02h, RX expected=%02h received=%02h samples=%0d",
                     {ModeCPOL,ModeCPHA},{UUT.CPOLR,UUT.CPHAR},
                     MasterWord,SlaveCaptured,ReturnWord,
                     ReceivedData,CaptureCount);
            Check(ReceivedData==ReturnWord,"SPI receives all eight bits in order");
            Check(SlaveCaptured==MasterWord,"SPI transmits all eight bits in order");
            Check(SS && !TxBusy && !RxBusy,"SPI returns to idle after a word");
        end
    endtask

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        CPOL=1'b0;
        CPHA=1'b0;
        SPIGo=1'b0;
        MISO=1'b0;
        SendData=8'b0;
        SlaveResponse=8'b0;
        Errors=0;
        repeat(3) @(posedge clk);
        @(negedge clk);
        reset=1'b0;

        Transfer(1'b0,1'b0,8'h3C,8'hA5);
        Transfer(1'b1,1'b1,8'h96,8'h5A);

        if(Errors==0)
            $display("PASS: GenericMasterSPITB");
        else
            $display("FAIL: GenericMasterSPITB found %0d errors",Errors);
        #20;
        $finish;
    end

endmodule

