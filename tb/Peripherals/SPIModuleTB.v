`timescale 1ns / 1ps

module SPIModuleTB;

    reg clk,reset,MISO,PSEL,PWRITE,PENABLE;
    reg [3:0] PSTRB;
    reg [31:0] PWDATA;
    reg [15:0] PADDR;
    wire [31:0] PRDATA;
    wire PREADY;
    wire MOSI,SS,SCLK,RespReady,Busy,RdWr;
    wire [15:0] Address;
    wire [31:0] ReceivedData,ResponseData;
    wire [3:0] WriteStrobes;
    reg [7:0] SlaveResponse,SlaveCaptured;
    integer ResponseIndex,CaptureCount,Errors,Checks,Timeout;

    APBCompleter APBCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(PRDATA),.PREADY(PREADY),
    .Address(Address),.ReceivedData(ReceivedData),
    .WriteStrobes(WriteStrobes),.ResponseData(ResponseData),
    .Busy(Busy),.RdWr(RdWr));

    SPIModule #(.CONTROLADDR(16'h0470),.STATUSADDR(16'h0471),
    .TXDATAADDR(16'h0472),.RXDATAADDR(16'h0473),.SysClk(1000000),
    .SPIClkFreq(250000),.WordLen(8)) UUT
    (.clk(clk),.reset(reset),.MISO(MISO),.MOSI(MOSI),.SS(SS),.SCLK(SCLK),
    .RespReady(RespReady),.Address(Address),.ReceivedData(ReceivedData),
    .WriteStrobes(WriteStrobes),.ResponseData(ResponseData),
    .Busy(Busy),.RdWr(RdWr));

    always #5 clk=!clk;

    task Check;
        input Condition;
        input [8*80-1:0] Message;
        begin
            Checks=Checks+1;
            if(!Condition)
            begin
                Errors=Errors+1;
                $display("ERROR: %0s at %0t",Message,$time);
            end
        end
    endtask

    task APBAccess;
        input AccessWrite;
        input [15:0] AccessAddress;
        input [31:0] AccessData;
        output [31:0] ReadData;
        begin
            @(negedge clk);
            PSEL=1'b1;
            PWRITE=AccessWrite;
            PENABLE=1'b0;
            PADDR=AccessAddress;
            PWDATA=AccessData;
            PSTRB=4'b1111;
            @(negedge clk);
            PENABLE=1'b1;
            Timeout=0;
            while(!PREADY && Timeout<1000)
            begin
                @(posedge clk);
                Timeout=Timeout+1;
            end
            Check(Timeout<1000,"SPI APB access completes");
            ReadData=PRDATA;
            @(negedge clk);
            PSEL=1'b0;
            PWRITE=1'b0;
            PENABLE=1'b0;
            PADDR=16'b0;
            PWDATA=32'b0;
            PSTRB=4'b0;
        end
    endtask

    always@(negedge SS)
    begin
        ResponseIndex=7;
        SlaveCaptured=8'b0;
        CaptureCount=0;
        if(!UUT.SPIControl[1])
        begin
            MISO=SlaveResponse[7];
            ResponseIndex=6;
        end
    end

    always@(posedge clk)
    begin
        if(!SS && UUT.SPI0.ShiftEdge && ResponseIndex>=0)
        begin
            MISO<=SlaveResponse[ResponseIndex];
            ResponseIndex<=ResponseIndex-1;
        end
        if(!SS && UUT.SPI0.SampleEdge && CaptureCount<8)
        begin
            SlaveCaptured<={SlaveCaptured[6:0],MOSI};
            CaptureCount<=CaptureCount+1;
        end
    end

    task Transfer;
        input [1:0] Mode;
        input [7:0] MasterWord,ReturnWord;
        reg [31:0] ReadValue;
        begin
            SlaveResponse=ReturnWord;
            APBAccess(1'b1,16'h0470,{30'b0,Mode},ReadValue);
            APBAccess(1'b1,16'h0472,{24'b0,MasterWord},ReadValue);
            APBAccess(1'b0,16'h0473,32'b0,ReadValue);
            Check(ReadValue[7:0]==ReturnWord,
                  "SPI MMIO returns the complete slave word");
            Check(SlaveCaptured==MasterWord,
                  "SPI MMIO transmits the complete software word");
            APBAccess(1'b0,16'h0471,32'b0,ReadValue);
            Check(ReadValue[1:0]==2'b00 && SS,
                  "SPI status and chip select return to idle");
        end
    endtask

    reg [31:0] ReadValue;

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        MISO=1'b0;
        PSEL=1'b0;
        PWRITE=1'b0;
        PENABLE=1'b0;
        PSTRB=4'b0;
        PWDATA=32'b0;
        PADDR=16'b0;
        SlaveResponse=8'b0;
        SlaveCaptured=8'b0;
        ResponseIndex=7;
        CaptureCount=0;
        Errors=0;
        Checks=0;

        repeat(4) @(posedge clk);
        @(negedge clk);
        reset=1'b0;

        Transfer(2'b00,8'hC3,8'h5A);
        Transfer(2'b11,8'h96,8'hA5);
        APBAccess(1'b0,16'h0472,32'b0,ReadValue);
        Check(ReadValue[7:0]==8'h96,"SPI TXDATA readback is preserved");

        if(Errors==0)
            $display("PASS: SPIModuleTB completed %0d checks",Checks);
        else
            $display("FAIL: SPIModuleTB found %0d errors in %0d checks",
                     Errors,Checks);
        #30;
        $finish;
    end

endmodule

