module RoSoC_V1(clk,reset,GPIOINOUT);

    input clk,reset;
	 
    inout [15:0] GPIOINOUT;

    wire PWRITE,PENABLE,Busy1,RdWr1,Busy2,RdWr2,RespReady1,RespReady2,GPIOPREADY,TimerPREADY;
    wire [31:0] PWDATA,ResponseData1,ReceivedData1,ResponseData2,ReceivedData2,
                GPIOPRDATA,TimerPRDATA;
    wire [15:0] PADDR,Address1,Address2;
    wire [3:0] PSTRB;
    wire [1:0] PSELx;

    reg[31:0] PRDATA,PREADY;

    RoSCore_V1 CORE(.clk(clk),.reset(reset),.PREADY(PREADY),.PRDATA(PRDATA),.PSELx(PSELx),
    .PENABLE(PENABLE),.PWRITE(PWRITE),.PADDR(PADDR),.PWDATA(PWDATA),.PSTRB(PSTRB));

    //Peripheral 1
    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter1
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[0]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady1),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(GPIOPRDATA),.PREADY(GPIOPREADY),
    .Address(Address1),.ReceivedData(ReceivedData1),.ResponseData(ResponseData1),.Busy(Busy1),.RdWr(RdWr1));

     GPIOModule #(.DIRADDR(16'h0409),.DATADDR(16'h040a)) GPIOModule
     (.clk(clk),.reset(reset),.RespReady(RespReady1),.Address(Address1),.ReceivedData(ReceivedData1),
     .ResponseData(ResponseData1),.Busy(Busy1),.RdWr(RdWr1),.GPIOINOUT(GPIOINOUT));
  
    //Peripheral 2
    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter2
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[1]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady2),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(TimerPRDATA),.PREADY(TimerPREADY),
    .Address(Address2),.ReceivedData(ReceivedData2),.ResponseData(ResponseData2),.Busy(Busy2),.RdWr(RdWr2));

    TimerModule #(.CONTROLADDR(16'h040c),.VALUEADDR(16'h040d),.LIMITADDR(16'h0410)) TimerModule
    (.clk(clk),.reset(reset),.RespReady(RespReady2),.Address(Address2),.ReceivedData(ReceivedData2),
    .ResponseData(ResponseData2),.Busy(Busy2),.RdWr(RdWr2));

    //Response Mux
    always@(*)  
    begin
        case (PSELx)
            2'b01: 
            begin
                PRDATA = GPIOPRDATA;
                PREADY = GPIOPREADY;
            end
            2'b10:
            begin
                PRDATA = TimerPRDATA;
                PREADY = TimerPREADY;
            end
            default:
            begin
                PRDATA = GPIOPRDATA;
                PREADY = GPIOPREADY;
            end
        endcase
    end

endmodule