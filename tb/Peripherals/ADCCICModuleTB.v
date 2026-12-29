`timescale 1ns / 1ps

module ADCCICModuleTB;

    reg clk,reset,DOUT;
    reg PSEL,PWRITE,PENABLE;
    reg [3:0] PSTRB;
    reg [31:0] PWDATA;
    reg [15:0] PADDR;
    wire [31:0] PRDATA;
    wire PREADY;

    wire RespReady,Busy,RdWr;
    wire [15:0] Address;
    wire [31:0] ReceivedData,ResponseData;
    wire [3:0] WriteStrobes;
    wire CS_n,SCLK,DIN;

    reg [15:0] ADCResponse;
    integer ResponseIndex,Errors,Checks,Timeout;
    integer ConversionCount;
    time PreviousSCLKTime;
    reg CheckSCLKPeriod;

    APBCompleter APBCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(PRDATA),.PREADY(PREADY),
    .Address(Address),.ReceivedData(ReceivedData),
    .WriteStrobes(WriteStrobes),.ResponseData(ResponseData),
    .Busy(Busy),.RdWr(RdWr));

    ADCCICModule #(.SysClk(1000000),.ADCClkFreq(250000),
    .WADC(12),.CICStages(4),.MaxCICRate(256)) UUT
    (.clk(clk),.reset(reset),.DOUT(DOUT),.CS_n(CS_n),.SCLK(SCLK),
    .DIN(DIN),.RespReady(RespReady),.Address(Address),
    .ReceivedData(ReceivedData),.WriteStrobes(WriteStrobes),
    .ResponseData(ResponseData),.Busy(Busy),.RdWr(RdWr));

    always #5 clk=!clk;

    task Check;
        input Condition;
        input [8*96-1:0] Message;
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
        input [3:0] AccessStrobes;
        output [31:0] ReadData;
        begin
            @(negedge clk);
            PSEL=1'b1;
            PWRITE=AccessWrite;
            PENABLE=1'b0;
            PADDR=AccessAddress;
            PWDATA=AccessData;
            PSTRB=AccessStrobes;
            @(negedge clk);
            PENABLE=1'b1;
            Timeout=0;
            while(!PREADY && Timeout<80)
            begin
                @(posedge clk);
                Timeout=Timeout+1;
            end
            Check(Timeout<80,"APB access completes");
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

    task WriteRegister;
        input [15:0] RegisterAddress;
        input [31:0] RegisterData;
        reg [31:0] IgnoredReadData;
        begin
            APBAccess(1'b1,RegisterAddress,RegisterData,4'b1111,
                      IgnoredReadData);
        end
    endtask

    task ReadRegister;
        input [15:0] RegisterAddress;
        output [31:0] RegisterData;
        begin
            APBAccess(1'b0,RegisterAddress,32'b0,4'b1111,RegisterData);
        end
    endtask

    always@(negedge CS_n)
        ResponseIndex=15;

    always@(negedge SCLK)
    begin
        if(!CS_n && ResponseIndex>=0)
        begin
            DOUT = ADCResponse[ResponseIndex];
            ResponseIndex = ResponseIndex-1;
        end
    end

    always@(posedge CS_n)
    begin
        if(!reset)
        begin
            ConversionCount=ConversionCount+1;
            ADCResponse=16'h0100+ConversionCount;
        end
    end

    always@(negedge SCLK)
    begin
        if(!CS_n && CheckSCLKPeriod)
        begin
            if(PreviousSCLKTime!=0)
                Check(($time-PreviousSCLKTime)==40,
                      "programmed ADC divider controls the complete SCLK period");
            PreviousSCLKTime=$time;
        end
    end

    reg [31:0] ReadValue;
    integer ExpectedSamples,StartFilterCount;

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        DOUT=1'b0;
        PSEL=1'b0;
        PWRITE=1'b0;
        PENABLE=1'b0;
        PSTRB=4'b0;
        PWDATA=32'b0;
        PADDR=16'b0;
        ADCResponse=16'h0100;
        ResponseIndex=15;
        ConversionCount=0;
        Errors=0;
        Checks=0;
        PreviousSCLKTime=0;
        CheckSCLKPeriod=1'b0;

        repeat(4) @(posedge clk);
        @(negedge clk);
        reset=1'b0;

        WriteRegister(16'h0466,32'd2);
        ReadRegister(16'h0466,ReadValue);
        Check(ReadValue==32'd2,"ADC SCLK divider is software programmable");

        WriteRegister(16'h0467,32'd120);
        ReadRegister(16'h0467,ReadValue);
        Check(ReadValue==32'd120,"automatic sample period is software programmable");

        WriteRegister(16'h0468,32'd2);
        ReadRegister(16'h0468,ReadValue);
        Check(ReadValue==32'd2,"CIC decimation rate is software programmable");

        CheckSCLKPeriod=1'b1;
        WriteRegister(16'h0460,32'h0000_0047);
        Timeout=0;
        while(UUT.SampleCount<1 && Timeout<300)
        begin
            @(posedge clk);
            Timeout=Timeout+1;
        end
        Check(Timeout<300,"manual ADC request produces a sample");
        CheckSCLKPeriod=1'b0;
        ReadRegister(16'h0463,ReadValue);
        Check(ReadValue[11:0]==12'h100,"raw register preserves the ADC response");

        for(ExpectedSamples=2; ExpectedSamples<=12; ExpectedSamples=ExpectedSamples+1)
        begin
            WriteRegister(16'h0460,32'h0000_0041);
            Timeout=0;
            while(UUT.SampleCount<ExpectedSamples && Timeout<300)
            begin
                @(posedge clk);
                Timeout=Timeout+1;
            end
            Check(Timeout<300,"repeated manual ADC request completes");
        end
        Check(UUT.FilterCount>=1,
              "CIC produces valid filtered data after its structural latency");

        WriteRegister(16'h0460,32'h0000_0060);
        ReadRegister(16'h0462,ReadValue);
        Check(ReadValue==UUT.FilteredData[31:0],
              "selected output switches from raw data to CIC data");

        WriteRegister(16'h0468,32'd0);
        ReadRegister(16'h0468,ReadValue);
        Check(ReadValue==32'd1,"zero CIC rate is clamped to one");
        Check(UUT.FilterCount==0,"changing CIC rate clears prior filter history");

        WriteRegister(16'h0468,32'd4);
        WriteRegister(16'h0467,32'd100);
        StartFilterCount=UUT.SampleCount;
        WriteRegister(16'h0460,32'h0000_00D0);
        Timeout=0;
        while(UUT.SampleCount<StartFilterCount+3 && Timeout<800)
        begin
            @(posedge clk);
            Timeout=Timeout+1;
        end
        Check(Timeout<800,"automatic scheduler launches repeated ADC conversions");

        WriteRegister(16'h0460,32'h0000_0040);
        ReadRegister(16'h0469,ReadValue);
        Check(ReadValue==UUT.SampleCount,"sample counter is visible to software");

        ReadRegister(16'h0461,ReadValue);
        Check(ReadValue[6] && ReadValue[5:4]==2'b10,
              "status reports ready, CIC enable and raw selection");

        if(Errors==0)
            $display("PASS: ADCCICModuleTB completed %0d checks",Checks);
        else
            $display("FAIL: ADCCICModuleTB found %0d errors in %0d checks",
                     Errors,Checks);
        #30;
        $finish;
    end

endmodule

