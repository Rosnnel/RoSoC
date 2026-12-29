`timescale 1ns / 1ps

module UARTLoopbackTB;

    reg clk,reset,PSEL,PWRITE,PENABLE;
    reg [3:0] PSTRB;
    reg [31:0] PWDATA;
    reg [15:0] PADDR;
    wire [31:0] PRDATA;
    wire PREADY;
    wire RespReady,Busy,RdWr,TX;
    wire [15:0] Address;
    wire [31:0] ReceivedData,ResponseData;
    wire [3:0] WriteStrobes;
    integer Errors,Checks,Timeout;

    APBCompleter APBCompleter
    (.PCLK(clk),.reset(reset),.PSEL(PSEL),.PWRITE(PWRITE),
    .PENABLE(PENABLE),.RespReady(RespReady),.PSTRB(PSTRB),
    .PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(PRDATA),.PREADY(PREADY),
    .Address(Address),.ReceivedData(ReceivedData),
    .WriteStrobes(WriteStrobes),.ResponseData(ResponseData),
    .Busy(Busy),.RdWr(RdWr));

    UARTModule #(.CONTROLADDR(16'h0430),.STATUSADDR(16'h0431),
    .TXDATAADDR(16'h0432),.RXDATAADDR(16'h0433),.FreqClk(1000000)) UUT
    (.clk(clk),.reset(reset),.RX(TX),.TX(TX),.RespReady(RespReady),
    .Address(Address),.ReceivedData(ReceivedData),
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
            while(!PREADY && Timeout<2000)
            begin
                @(posedge clk);
                Timeout=Timeout+1;
            end
            Check(Timeout<2000,"UART APB access completes");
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

    task SendAndCheck;
        input [31:0] ControlValue;
        input [7:0] ByteValue;
        reg [31:0] ReadValue;
        begin
            APBAccess(1'b1,16'h0430,ControlValue,ReadValue);
            APBAccess(1'b1,16'h0432,{24'b0,ByteValue},ReadValue);
            Timeout=0;
            while(!UUT.RXDataValid && Timeout<2500)
            begin
                @(posedge clk);
                Timeout=Timeout+1;
            end
            Check(Timeout<2500,"UART loopback frame is received");
            APBAccess(1'b0,16'h0433,32'b0,ReadValue);
            Check(ReadValue[7:0]==ByteValue,
                  "UART loopback preserves the transmitted byte");
            repeat(3) @(posedge clk);
            Check(!UUT.RXDataValid,"reading RXDATA clears the data-valid flag");
        end
    endtask

    reg [31:0] ReadValue;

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
        Errors=0;
        Checks=0;

        repeat(4) @(posedge clk);
        @(negedge clk);
        reset=1'b0;

        SendAndCheck(32'h0000_0004,8'hA5);
        SendAndCheck(32'h0000_000C,8'h3C);
        SendAndCheck(32'h0000_0014,8'h96);

        APBAccess(1'b0,16'h0431,32'b0,ReadValue);
        Check(ReadValue[1:0]==2'b00,"UART is idle after loopback frames");

        if(Errors==0)
            $display("PASS: UARTLoopbackTB completed %0d checks",Checks);
        else
            $display("FAIL: UARTLoopbackTB found %0d errors in %0d checks",
                     Errors,Checks);
        #30;
        $finish;
    end

endmodule

