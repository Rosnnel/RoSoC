`timescale 1ns / 1ps

module PeripheralRegisterTB;

    reg clk,reset,PSEL,PWRITE,PENABLE;
    reg [3:0] PSTRB;
    reg [31:0] PWDATA;
    reg [15:0] PADDR;
    wire [31:0] PRDATA;
    wire PREADY,Busy,RdWr;
    wire [15:0] Address;
    wire [31:0] ReceivedData;
    wire [3:0] WriteStrobes;

    wire GPIORespReady,TimerRespReady,PWMRespReady,MACRespReady;
    wire [31:0] GPIOResponseData,TimerResponseData,PWMResponseData;
    wire [31:0] MACResponseData;
    wire [5:0] PWMOut;
    reg [15:0] GPIOInput;
    wire [15:0] GPIOOutput,GPIODirection;
    integer Errors,Checks,Timeout;
    reg [31:0] ResponseDataMux;

    wire RespReady = GPIORespReady|TimerRespReady|PWMRespReady|MACRespReady;

    always@(*)
    begin
        if(Address>=16'h0410 && Address<=16'h0411)
            ResponseDataMux=GPIOResponseData;
        else if(Address>=16'h0420 && Address<=16'h0425)
            ResponseDataMux=TimerResponseData;
        else if(Address>=16'h0450 && Address<=16'h0457)
            ResponseDataMux=PWMResponseData;
        else if(Address>=16'h0480 && Address<=16'h0486)
            ResponseDataMux=MACResponseData;
        else
            ResponseDataMux=32'b0;
    end

    APBCompleter APBCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(PRDATA),.PREADY(PREADY),
    .Address(Address),.ReceivedData(ReceivedData),
    .WriteStrobes(WriteStrobes),.ResponseData(ResponseDataMux),
    .Busy(Busy),.RdWr(RdWr));

    GPIOModule #(.DIRADDR(16'h0410),.DATADDR(16'h0411)) GPIO
    (.clk(clk),.reset(reset),.RespReady(GPIORespReady),.Address(Address),
    .ReceivedData(ReceivedData),.WriteStrobes(WriteStrobes),
    .ResponseData(GPIOResponseData),.Busy(Busy),.RdWr(RdWr),
    .GPIOInput(GPIOInput),.GPIOOutput(GPIOOutput),
    .GPIODirection(GPIODirection));

    TimerModule #(.TIMER1CONTROLADDR(16'h0420),.TIMER1VALUEADDR(16'h0421),
    .TIMER1LIMITADDR(16'h0422),.TIMER2CONTROLADDR(16'h0423),
    .TIMER2VALUEADDR(16'h0424),.TIMER2LIMITADDR(16'h0425)) Timer
    (.clk(clk),.reset(reset),.RespReady(TimerRespReady),.Address(Address),
    .ReceivedData(ReceivedData),.WriteStrobes(WriteStrobes),
    .ResponseData(TimerResponseData),.Busy(Busy),.RdWr(RdWr));

    PWMModule #(.CONTROLADDR(16'h0450),.PRESCALERADDR(16'h0451),
    .PWM0ADDR(16'h0452),.PWM1ADDR(16'h0453),.PWM2ADDR(16'h0454),
    .PWM3ADDR(16'h0455),.PWM4ADDR(16'h0456),.PWM5ADDR(16'h0457),
    .Resolution(8)) PWM
    (.clk(clk),.reset(reset),.RespReady(PWMRespReady),.Address(Address),
    .ReceivedData(ReceivedData),.WriteStrobes(WriteStrobes),
    .ResponseData(PWMResponseData),.Busy(Busy),.RdWr(RdWr),
    .PWMOut(PWMOut));

    MACModule MAC
    (.clk(clk),.reset(reset),.RespReady(MACRespReady),.Address(Address),
    .ReceivedData(ReceivedData),.WriteStrobes(WriteStrobes),
    .ResponseData(MACResponseData),.Busy(Busy),.RdWr(RdWr));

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
            while(!PREADY && Timeout<200)
            begin
                @(posedge clk);
                Timeout=Timeout+1;
            end
            Check(Timeout<200,"peripheral APB access completes");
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

    reg [31:0] ReadValue;
    reg PWMObservedHigh,PWMObservedLow;
    integer ObservationCycle;

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        PSEL=1'b0;
        PWRITE=1'b0;
        PENABLE=1'b0;
        PSTRB=4'b0;
        PWDATA=32'b0;
        PADDR=16'b0;
        GPIOInput=16'h5A00;
        Errors=0;
        Checks=0;
        PWMObservedHigh=1'b0;
        PWMObservedLow=1'b0;

        repeat(4) @(posedge clk);
        @(negedge clk);
        reset=1'b0;

        APBAccess(1'b1,16'h0410,32'h0000_00FF,4'b0001,ReadValue);
        APBAccess(1'b1,16'h0411,32'h0000_00A5,4'b0001,ReadValue);
        APBAccess(1'b0,16'h0410,32'b0,4'b1111,ReadValue);
        Check(ReadValue==32'h0000_00FF,
              "GPIO byte write updates only the selected direction byte");
        APBAccess(1'b0,16'h0411,32'b0,4'b1111,ReadValue);
        Check(ReadValue==32'h0000_5AA5,
              "GPIO readback combines driven outputs and synchronized inputs");
        Check(GPIOOutput[7:0]==8'hA5 && GPIODirection==16'h00FF,
              "GPIO split output and direction interfaces expose the register state");

        APBAccess(1'b1,16'h0422,32'd10,4'b1111,ReadValue);
        APBAccess(1'b1,16'h0421,32'd0,4'b1111,ReadValue);
        APBAccess(1'b1,16'h0420,32'd1,4'b0001,ReadValue);
        repeat(20) @(posedge clk);
        APBAccess(1'b0,16'h0421,32'b0,4'b1111,ReadValue);
        Check(ReadValue==32'd10,"timer saturates at its programmed limit");
        APBAccess(1'b1,16'h0420,32'd0,4'b0001,ReadValue);

        APBAccess(1'b1,16'h0451,32'd1,4'b1111,ReadValue);
        APBAccess(1'b1,16'h0452,32'd128,4'b0001,ReadValue);
        APBAccess(1'b1,16'h0450,32'd1,4'b0001,ReadValue);
        for(ObservationCycle=0; ObservationCycle<700; ObservationCycle=ObservationCycle+1)
        begin
            @(posedge clk);
            if(PWMOut[0]) PWMObservedHigh=1'b1;
            else PWMObservedLow=1'b1;
        end
        Check(PWMObservedHigh && PWMObservedLow,
              "PWM datapath produces both phases for a 50 percent duty cycle");
        APBAccess(1'b1,16'h0450,32'd0,4'b0001,ReadValue);
        repeat(2) @(posedge clk);
        Check(PWMOut==6'b0,"disabled PWM drives every output low");

        APBAccess(1'b1,16'h0482,32'hFFFF_FFFF,4'b1111,ReadValue);
        APBAccess(1'b1,16'h0483,32'hFFFF_FFFF,4'b1111,ReadValue);
        APBAccess(1'b1,16'h0480,32'h0000_0001,4'b1111,ReadValue);
        APBAccess(1'b0,16'h0484,32'b0,4'b1111,ReadValue);
        Check(ReadValue==32'h0000_0001,"unsigned MAC preserves the low product word");
        APBAccess(1'b0,16'h0485,32'b0,4'b1111,ReadValue);
        Check(ReadValue==32'hFFFF_FFFE,"unsigned MAC preserves the high product word");

        APBAccess(1'b1,16'h0480,32'h0000_0002,4'b1111,ReadValue);
        APBAccess(1'b1,16'h0482,32'd3,4'b1111,ReadValue);
        APBAccess(1'b1,16'h0483,32'd4,4'b1111,ReadValue);
        APBAccess(1'b1,16'h0480,32'h0000_0005,4'b1111,ReadValue);
        APBAccess(1'b1,16'h0480,32'h0000_0005,4'b1111,ReadValue);
        APBAccess(1'b0,16'h0484,32'b0,4'b1111,ReadValue);
        Check(ReadValue==32'd24,"MAC accumulation mode adds consecutive products");
        APBAccess(1'b0,16'h0486,32'b0,4'b1111,ReadValue);
        Check(ReadValue==32'd3,"MAC operation counter tracks completed requests");

        if(Errors==0)
            $display("PASS: PeripheralRegisterTB completed %0d checks",Checks);
        else
            $display("FAIL: PeripheralRegisterTB found %0d errors in %0d checks",
                     Errors,Checks);
        #30;
        $finish;
    end

endmodule

