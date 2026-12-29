`timescale 1ns / 1ps
// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
// Pruebas privadas de integracion. No forma parte de la entrega estudiantil.
module I2C_APB_BackToBack_TB;
    reg clk=0;
    always #10 clk=~clk;
    reg reset=1;
    reg PSEL=0,PWRITE=0,PENABLE=0;
    reg [15:0] PADDR=0;
    reg [31:0] PWDATA=0;
    reg [3:0] PSTRB=0;
    wire [31:0] PRDATA,ReceivedData,ResponseData;
    wire [15:0] Address;
    wire [3:0] WriteStrobes;
    wire PREADY,Busy,RdWr,RespReady,SCLLow,SDALow;
    tri1 SCL,SDA;
    reg TargetSCLLow=0,TargetSDALow=0;
    assign SCL=SCLLow ? 1'b0 : 1'bz;
    assign SDA=SDALow ? 1'b0 : 1'bz;
    assign SCL=TargetSCLLow ? 1'b0 : 1'bz;
    assign SDA=TargetSDALow ? 1'b0 : 1'bz;
    APBCompleter Port
    (.PCLK(clk),.reset(reset),.PSEL(PSEL),.PWRITE(PWRITE),.PENABLE(PENABLE),
    .RespReady(RespReady),.PSTRB(PSTRB),.PWDATA(PWDATA),.PADDR(PADDR),
    .PRDATA(PRDATA),.PREADY(PREADY),.Address(Address),.ReceivedData(ReceivedData),
    .WriteStrobes(WriteStrobes),.ResponseData(ResponseData),.Busy(Busy),.RdWr(RdWr));
    I2CModule DUT
    (.clk(clk),.reset(reset),.RespReady(RespReady),.Address(Address),
    .ReceivedData(ReceivedData),.WriteStrobes(WriteStrobes),
    .ResponseData(ResponseData),.Busy(Busy),.RdWr(RdWr),.SCLInput(SCL),
    .SDAInput(SDA),.SCLDriveLow(SCLLow),.SDADriveLow(SDALow));

    integer Checks=0,Starts=0,Stops=0,Rises=0,Launches=0;
    integer TimingEnabled=0,ProtocolEnabled=1;
    integer FastMode=0;
    time LastRise=0,LastFall=0;
    reg [31:0] Status,Value;
    reg [7:0] TargetReceived;
    reg TargetAck;
    integer Prior,Index;

    task Check;
        input Condition;
        input [1023:0] Message;
        begin
            Checks=Checks+1;
            if(Condition !== 1'b1)
            begin
                $display("FAIL: %0s at %0t CS=%0d STATUS=%08h",Message,$time,DUT.Controller.CS,ResponseData);
                $fatal(1);
            end
        end
    endtask
    always @(posedge clk)
        if(!reset && DUT.EngineRequest)
        begin
            if(DUT.TimingBusy || DUT.TimingRequest)
                $fatal(1,"command accepted before timing is valid");
            Launches=Launches+1;
        end
    always @(posedge SCL)
    begin
        Rises=Rises+1;
        if(TimingEnabled && LastFall!=0)
            Check($time-LastFall >= (FastMode ? 1300 : 4700),"minimum SCL low");
        if(TimingEnabled && LastRise!=0)
            Check($time-LastRise >= (FastMode ? 2500 : 10000),"maximum SCL frequency");
        LastRise=$time;
    end
    always @(negedge SCL)
    begin
        if(TimingEnabled && LastRise!=0)
            Check($time-LastRise >= (FastMode ? 600 : 4000),"minimum SCL high");
        LastFall=$time;
    end
    always @(SDALow)
        if(TimingEnabled && SCL===1'b0)
            Check($time-LastFall >= 300,"master SDA hold after SCL fall");
    always @(negedge SDA)
        if(SCL===1'b1)
        begin
            Starts=Starts+1;
            if(ProtocolEnabled && !reset)
                Check(DUT.Controller.CS==7,"SDA falling high only START");
        end
    always @(posedge SDA)
        if(SCL===1'b1)
        begin
            Stops=Stops+1;
            if(ProtocolEnabled && !reset)
                Check(DUT.Controller.CS==20,"SDA rising high only STOP");
        end

    task Access;
        input Write;
        input [15:0] Addr;
        input [31:0] Data;
        input [3:0] Strb;
        output [31:0] Result;
        integer Guard;
        begin
            @(negedge clk);
            PSEL=1;PENABLE=0;PWRITE=Write;PADDR=Addr;PWDATA=Data;PSTRB=Strb;
            @(negedge clk);PENABLE=1;
            Guard=0;
            while(!PREADY)
            begin
                @(negedge clk);
                Guard=Guard+1;
                if(Guard>20) $fatal(1,"APB stalled");
            end
            Result=PRDATA;
            @(negedge clk);PSEL=0;PENABLE=0;
            // Siguiente acceso sin ciclos ociosos adicionales.
        end
    endtask
    task Write;
        input [15:0] Addr;
        input [31:0] Data;
        reg [31:0] Unused;
        begin Access(1,Addr,Data,4'hF,Unused); end
    endtask
    task Read;
        input [15:0] Addr;
        output [31:0] Data;
        begin Access(0,Addr,0,0,Data); end
    endtask
    task Command;
        input [7:0] Code;
        integer Guard;
        begin
            Write(16'h4094,{24'b0,Code});
            Read(16'h4091,Status);
            Guard=0;
            while(Code!=8'h20 && (Status[0] || !Status[1]))
            begin
                Read(16'h4091,Status);
                Guard=Guard+1;
                if(Guard>20000) $fatal(1,"Command timeout code=%02h",Code);
            end
        end
    endtask
    task TargetReceive;
        input Ack;
        integer Bit;
        begin
            TargetReceived=0;
            for(Bit=7;Bit>=0;Bit=Bit-1)
            begin
                @(posedge SCL);TargetReceived[Bit]=SDA;
                @(negedge SCL);
            end
            #40;TargetSDALow=Ack;
            @(posedge SCL);
            @(negedge SCL);#40;TargetSDALow=0;
        end
    endtask
    task TargetTransmit;
        input [7:0] Data;
        integer Bit;
        begin
            #40;TargetSDALow=!Data[7];
            for(Bit=7;Bit>=0;Bit=Bit-1)
            begin
                @(posedge SCL);
                @(negedge SCL);#40;
                if(Bit!=0) TargetSDALow=!Data[Bit-1];
                else TargetSDALow=0;
            end
            @(posedge SCL);TargetAck=!SDA;
            @(negedge SCL);#40;TargetSDALow=0;
        end
    endtask
    task Send;
        input [7:0] Data;
        input Ack;
        begin
            Write(16'h4092,Data);
            fork
                TargetReceive(Ack);
                Command(8'h04);
            join
            Check(TargetReceived==Data,"wire byte matches TXDATA");
            Check(Status[7] && !Status[6:4] && Status[3]==!Ack,"write status and ACK/NACK");
        end
    endtask
    task Receive;
        input [7:0] Data;
        input Nack;
        begin
            fork
                TargetTransmit(Data);
                Command(Nack ? 8'h18 : 8'h08);
            join
            Check(TargetAck==!Nack,"master ACK/NACK ninth clock");
            Check(Status[2] && !Status[6:3],"read valid without errors");
            Read(16'h4093,Value);
            Check(Value==Data,"RXDATA matches wire byte");
            Read(16'h4093,Value);
            Check(Value==Data,"RXDATA has no read side effect");
        end
    endtask
    task Reinitialize;
        begin
            TimingEnabled=0;ProtocolEnabled=0;
            reset=1;TargetSCLLow=0;TargetSDALow=0;
            repeat(8) @(negedge clk);
            reset=0;
            repeat(15) @(negedge clk);
            ProtocolEnabled=1;FastMode=0;
            Write(16'h4090,1);
        end
    endtask

    initial
    begin
        #20000000;$fatal(1,"global timeout");
    end
    initial
    begin
        Reinitialize;
        Read(16'h4095,Value);Check(Value==300,"default low 300 clocks");
        Read(16'h4096,Value);Check(Value==200,"default high 200 clocks");
        Read(16'h4097,Value);Check(Value==500000,"default 10 ms timeout");
        Check(SCL===1'b1 && SDA===1'b1 && !SCLLow && !SDALow,"idle open drain released");
        Access(1,16'h4095,32'h0000AB00,4'h2,Value);
        Access(1,16'h4095,32'h000000CD,4'h1,Value);
        Read(16'h4095,Value);Check(Value==32'hABCD,"count merge respects byte lanes");
        Write(16'h4095,300);
        Write(16'h4097,32'h12345678);
        Access(1,16'h4097,32'h0000AA00,4'h2,Value);
        Read(16'h4097,Value);Check(Value==32'h1234AA78,"timeout merge respects byte lanes");
        Write(16'h4097,500000);
        // Una escritura en una lane que no contiene COMMAND[7:0] no lanza.
        Prior=Launches;
        Access(1,16'h4094,1,4'h2,Value);
        Check(Launches==Prior,"command respects byte strobes");
        Command(8'h04);Check(Status[6] && !Status[0],"write without START rejected");
        Command(8'h03);Check(Status[6],"combined START STOP rejected");
        Command(8'h20);Check(!Status[6:1],"clear flags");
        Prior=Starts;
        Command(8'h01);
        Check(Status[7] && Starts==Prior+1,"single START and ownership");
        TimingEnabled=1;
        Send(8'hA0,1);Send(8'h12,1);Send(8'h34,1);
        Receive(8'hA5,0);Receive(8'h3C,1);
        Prior=Starts;
        Command(8'h01);Check(Starts==Prior+1,"repeated START");
        Send(8'hA1,1);Receive(8'h81,1);
        Command(8'h02);TimingEnabled=0;
        Check(!Status[7] && SCL && SDA,"STOP releases ownership and pins");
        // NACK no cancela ownership: software aun puede generar STOP.
        Command(8'h01);Send(8'hFE,0);Command(8'h02);
        $display("PASS byte write/read, repeated START, ACK/NACK, Standard timing");

        Write(16'h4090,3);FastMode=1;
        Write(16'h4095,75);Write(16'h4096,50);
        Command(8'h01);TimingEnabled=1;
        Send(8'h00,1);Send(8'hFF,1);
        Command(8'h02);TimingEnabled=0;
        // Los minimos se aplican incluso si software solicita cero.
        Write(16'h4095,0);Write(16'h4096,0);
        Read(16'h4095,Value);Check(Value==65,"Fast minimum low clamp");
        Read(16'h4096,Value);Check(Value==60,"Fast high clamp also enforces minimum period");
        Command(8'h01);TimingEnabled=1;Send(8'h55,1);Command(8'h02);TimingEnabled=0;
        $display("PASS Fast timing and minimum clamp");

        // Stretch: sostener SCL aun cuando el controlador lo libere.
        Command(8'h01);
        Write(16'h4092,8'h96);
        fork
            TargetReceive(1);
            Command(8'h04);
            begin
                wait(DUT.Controller.CS==10);
                TargetSCLLow=1;
                wait(DUT.Controller.CS==11);
                repeat(200) @(negedge clk);
                Check(DUT.EngineBusy && !DUT.Controller.SCLLevel,"stretch waits physical SCL");
                TargetSCLLow=0;
            end
        join
        Check(TargetReceived==8'h96 && !Status[6:3],"stretch preserves byte");
        Command(8'h02);
        // Glitch de 40 ns: no cambia el nivel filtrado ni genera actividad.
        ProtocolEnabled=0;
        @(negedge clk);TargetSDALow=1;
        #40;TargetSDALow=0;
        repeat(20) @(negedge clk);
        Check(DUT.Controller.SDALevel && !DUT.Controller.BusActive,"filter suppresses 40 ns SDA spike");
        ProtocolEnabled=1;
        $display("PASS clock stretching and spike filter");

        // Bus permanentemente bajo: APB sigue respondiendo y timeout libera.
        Write(16'h4097,500);
        ProtocolEnabled=0;TargetSCLLow=1;
        repeat(20) @(negedge clk);
        Command(8'h01);
        Check(Status[5] && !Status[7] && !SCLLow && !SDALow,"stuck SCL timeout releases both drivers");
        TargetSCLLow=0;
        repeat(30) @(negedge clk);
        TargetSDALow=1;
        repeat(20) @(negedge clk);
        Command(8'h01);Check(Status[5] && !Status[7],"stuck SDA START timeout");
        TargetSDALow=0;repeat(30) @(negedge clk);
        ProtocolEnabled=1;

        // Recuperacion: un target libera SDA despues del noveno pulso.
        ProtocolEnabled=0;TargetSDALow=1;
        repeat(20) @(negedge clk);
        Prior=Rises;
        fork
            Command(8'h40);
            begin
                repeat(9) @(posedge SCL);
                @(negedge SCL);#40;TargetSDALow=0;
            end
        join
        Check(Rises-Prior==10,"nine bus-clear clocks followed by STOP clock");
        Check(!Status[11] && !Status[7] && !Status[5] && SCL && SDA,"bus clear completes STOP");
        TargetSDALow=1;repeat(20) @(negedge clk);
        Prior=Rises;Command(8'h40);
        // Nueve pulsos completos y el flanco de liberacion de SCL al abortar.
        Check(Status[11] && Rises-Prior==10 && !SCLLow && !SDALow,"failed bus clear releases after nine complete clocks");
        TargetSDALow=0;repeat(30) @(negedge clk);
        $display("PASS timeouts and nine-clock recovery");

        Reinitialize;
        ProtocolEnabled=0;
        Command(8'h01);Write(16'h4092,8'hFF);
        Prior=Stops;
        fork
            Command(8'h04);
            begin
                wait(DUT.Controller.CS==10);TargetSDALow=1;
                wait(DUT.ArbitrationFlag);repeat(20) @(negedge clk);
                Check(!SCLLow && !SDALow,"arbitration loss releases drivers");
                Check(Stops==Prior,"arbitration loss does not generate STOP");
                TargetSDALow=0;
            end
        join
        Check(Status[4] && !Status[7],"arbitration diagnostic");
        repeat(30) @(negedge clk);
        Command(8'h01);
        Write(16'h4095,999);
        Read(16'h4091,Value);Check(Value[6],"timing locked during owned transaction");
        Read(16'h4095,Value);Check(Value==300,"rejected timing update unchanged");
        Command(8'h80);Check(!Status[7] && !SCLLow && !SDALow,"ABORT releases bus");
        repeat(30) @(negedge clk);
        Command(8'h40);
        Command(8'h01);Write(16'h4090,0);
        repeat(20) @(negedge clk);
        Check(!SCLLow && !SDALow && !DUT.EngineOwned,"disable releases bus");
        Write(16'h4090,1);Command(8'h40);Command(8'h01);
        Write(16'h4092,8'hA5);
        Write(16'h4094,8'h04);
        wait(DUT.Controller.CS==12);
        Write(16'h4094,8'h80);
        repeat(20) @(negedge clk);
        Check(!SCLLow && !SDALow && !DUT.EngineBusy,"ABORT during byte releases bus");
        Command(8'h40);Command(8'h01);
        Write(16'h4094,8'h04);
        wait(DUT.Controller.CS==12);
        reset=1;#1;Check(!SCLLow && !SDALow,"asynchronous reset DURING byte releases bus");
        $display("PASS collision, configuration lock, abort, disable, reset");
        $display("I2C_APB_BACKTOBACK_PASS checks=%0d launches=%0d",Checks,Launches);
        $finish;
    end
endmodule
