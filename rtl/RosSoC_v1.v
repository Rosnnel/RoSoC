module RosSoC_v1(clk,reset,GPIOINOUT);

    input clk,reset;
	 
    inout [15:0] GPIOINOUT;

    wire PWRITE,PENABLE,
         Busy1,RdWr1,
         Busy2,RdWr2,
         Busy3,RdWr3,
         RespReady1,RespReady2,RespReady3,
         GPIOPREADY,TimerPREADY,MACPREADY;
    wire [31:0] PWDATA,
                ResponseData1,ReceivedData1,
                ResponseData2,ReceivedData2,
                ResponseData3,ReceivedData3,
                GPIOPRDATA,TimerPRDATA,MACPRDATA;
    wire [15:0] PADDR,
                Address1,Address2,Address3;
    wire [3:0] PSTRB;
    wire [2:0] PSELx;

    reg[31:0] PRDATA,PREADY;

    RoSCore_V1 RoSCore_V1(.clk(clk),.reset(reset),.PREADY(PREADY),.PRDATA(PRDATA),.PSELx(PSELx),
    .PENABLE(PENABLE),.PWRITE(PWRITE),.PADDR(PADDR),.PWDATA(PWDATA),.PSTRB(PSTRB));

    // Peripheral 1 (GPIO)
    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter1
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[0]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady1),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(GPIOPRDATA),.PREADY(GPIOPREADY),
    .Address(Address1),.ReceivedData(ReceivedData1),.ResponseData(ResponseData1),.Busy(Busy1),.RdWr(RdWr1));

    GPIOModule #(.DIRADDR(16'h0409),.DATADDR(16'h040a)) GPIOModule
    (.clk(clk),.reset(reset),.RespReady(RespReady1),.Address(Address1),.ReceivedData(ReceivedData1),
    .ResponseData(ResponseData1),.Busy(Busy1),.RdWr(RdWr1),.GPIOINOUT(GPIOINOUT));
  
    // Peripheral 2 (Timer)
    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter2
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[1]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady2),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(TimerPRDATA),.PREADY(TimerPREADY),
    .Address(Address2),.ReceivedData(ReceivedData2),.ResponseData(ResponseData2),.Busy(Busy2),.RdWr(RdWr2));

    TimerModule #(.CONTROLADDR(16'h040c),.VALUEADDR(16'h040d),.LIMITADDR(16'h0410)) TimerModule
    (.clk(clk),.reset(reset),.RespReady(RespReady2),.Address(Address2),.ReceivedData(ReceivedData2),
    .ResponseData(ResponseData2),.Busy(Busy2),.RdWr(RdWr2));

    // Peripheral 3 (MAC)
    APBCompleter #(.DataWidth(32),.AddrWidth(16)) APBCompleter3
    (.PCLK(clk),.reset(reset),.PSEL(PSELx[2]),.PWRITE(PWRITE),.PENABLE(PENABLE),.RespReady(RespReady3),
    .PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),.PRDATA(MACPRDATA),.PREADY(MACPREADY),
    .Address(Address3),.ReceivedData(ReceivedData3),.ResponseData(ResponseData3),.Busy(Busy3),.RdWr(RdWr3));

    MACModule #(.CTRLADDR(16'h0411),.STATUSADDR(16'h0412),.AAddr(16'h413),
    .BAddr(16'h414),.ResultAddr(16'h415)) MACModule
    (.clk(clk),.reset(reset),.RespReady(RespReady3),.Address(Address3),.ReceivedData(ReceivedData3),
     .ResponseData(ResponseData3),.Busy(Busy3),.RdWr(RdWr3));
    

    // APB Slave Mux
    always@(posedge clk)  
    begin
        case (PSELx)
            3'b001: 
            begin
                PRDATA = GPIOPRDATA;
                PREADY = GPIOPREADY;
            end
            3'b010:
            begin
                PRDATA = TimerPRDATA;
                PREADY = TimerPREADY;
            end
            3'b100:
            begin
                PRDATA = MACPRDATA;
                PREADY = MACPREADY;
            end
            default:
            begin
                PRDATA = GPIOPRDATA;
                PREADY = GPIOPREADY;
            end
        endcase
    end

endmodule