`timescale 1ns / 1ps

module DataBusCornerCaseTB;

    reg clk,reset;
    reg Request,Write;
    reg [31:0] Address,WriteData;
    reg [3:0] ByteEnable;
    wire [31:0] ReadData;
    wire Ready,Error;

    wire RAMRequest,RAMWrite;
    wire [31:0] RAMAddress,RAMWriteData,RAMReadData;
    wire [3:0] RAMByteEnable;
    wire RAMReady,RAMError;

    wire APBStart,APBRd,APBWr;
    wire [15:0] APBAddress;
    wire [3:0] APBSel;
    wire [31:0] APBWriteData,APBDataReceived;
    wire [3:0] APBStrb;
    wire APBBusy,APBDone,APBError;

    wire [8:0] PSEL;
    wire PENABLE,PWRITE;
    wire [15:0] PADDR;
    wire [31:0] PWDATA;
    wire [3:0] PSTRB;
    wire PREADY,PSLVERR;
    wire [31:0] PRDATA;

    reg [7:0] ConfiguredWait;
    reg [7:0] WaitCounter;
    reg ErrorNext;
    reg [8:0] LastSelect;
    reg [15:0] LastAddress;
    reg [31:0] LastWriteData;
    reg [3:0] LastStrb;
    integer Errors,Checks,TransferCount;

    reg ProtocolActive;
    reg [8:0] ProtocolSelect;
    reg [15:0] ProtocolAddress;
    reg [31:0] ProtocolWriteData;
    reg [3:0] ProtocolStrb;
    reg ProtocolWrite;

    DataBusController DataBusController
    (.clk(clk),.reset(reset),.Request(Request),.Write(Write),
    .Address(Address),.WriteData(WriteData),.ByteEnable(ByteEnable),
    .ReadData(ReadData),.Ready(Ready),.Error(Error),
    .RAMRequest(RAMRequest),.RAMWrite(RAMWrite),.RAMAddress(RAMAddress),
    .RAMWriteData(RAMWriteData),.RAMByteEnable(RAMByteEnable),
    .RAMReadData(RAMReadData),.RAMReady(RAMReady),.RAMError(RAMError),
    .APBStart(APBStart),.APBRd(APBRd),.APBWr(APBWr),
    .APBAddress(APBAddress),.APBSel(APBSel),
    .APBWriteData(APBWriteData),.APBStrb(APBStrb),
    .APBBusy(APBBusy),.APBDone(APBDone),.APBError(APBError),
    .APBDataReceived(APBDataReceived));

    RAMmem #(.Depth(8192),.Width(32)) RAMmem
    (.clk(clk),.reset(reset),.Request(RAMRequest),.Write(RAMWrite),
    .Address(RAMAddress),.WriteData(RAMWriteData),.ByteEnable(RAMByteEnable),
    .ReadData(RAMReadData),.Ready(RAMReady),.Error(RAMError));

    APBRequester #(.DataWidth(32),.AddrWidth(16),.Slaves(9)) APBRequester
    (.PCLK(clk),.reset(reset),.Start(APBStart),.RD(APBRd),.WR(APBWr),
    .Addr(APBAddress),.Sel(APBSel),.SendData(APBWriteData),.Strb(APBStrb),
    .PREADY(PREADY),.PSLVERR(PSLVERR),.PRDATA(PRDATA),.PSELx(PSEL),
    .PENABLE(PENABLE),.PWRITE(PWRITE),.PADDR(PADDR),.PWDATA(PWDATA),
    .PSTRB(PSTRB),.DataReceived(APBDataReceived),.Busy(APBBusy),
    .Done(APBDone),.Error(APBError));

    assign PREADY = PENABLE && (WaitCounter == 0);
    assign PSLVERR = PREADY && ErrorNext;
    assign PRDATA = 32'hA500_0000 | {16'b0,PADDR};

    always #5 clk = !clk;

    function integer CountOnes;
        input [8:0] Value;
        integer Index;
        begin
            CountOnes = 0;
            for(Index=0; Index<9; Index=Index+1)
                CountOnes = CountOnes + Value[Index];
        end
    endfunction

    function [31:0] RAMWord;
        input integer WordIndex;
        begin
            RAMWord={RAMmem.ByteBanks[3].DataMemoryByte.DataMemoryData[WordIndex],
                     RAMmem.ByteBanks[2].DataMemoryByte.DataMemoryData[WordIndex],
                     RAMmem.ByteBanks[1].DataMemoryByte.DataMemoryData[WordIndex],
                     RAMmem.ByteBanks[0].DataMemoryByte.DataMemoryData[WordIndex]};
        end
    endfunction

    task Check;
        input Condition;
        input [8*96-1:0] Message;
        begin
            Checks = Checks+1;
            if(!Condition)
            begin
                Errors = Errors+1;
                $display("ERROR: %0s at time %0t",Message,$time);
            end
        end
    endtask

    task BusAccess;
        input AccessWrite;
        input [31:0] AccessAddress;
        input [31:0] AccessWriteData;
        input [3:0] AccessStrobes;
        output [31:0] AccessReadData;
        output AccessError;
        integer Timeout;
        begin
            @(negedge clk);
            Request = 1'b1;
            Write = AccessWrite;
            Address = AccessAddress;
            WriteData = AccessWriteData;
            ByteEnable = AccessStrobes;
            Timeout = 0;
            while(!Ready && Timeout < 80)
            begin
                @(posedge clk);
                #1;
                Timeout = Timeout+1;
            end
            Check(Timeout < 80,"bus transfer completed before timeout");
            AccessReadData = ReadData;
            AccessError = Error;
            @(negedge clk);
            Request = 1'b0;
            Write = 1'b0;
            Address = 32'b0;
            WriteData = 32'b0;
            ByteEnable = 4'b0;
        end
    endtask

    reg [31:0] CapturedReadData;
    reg CapturedError;
    integer Target;
    reg [31:0] TargetAddress;
    reg [31:0] ReferenceMemory [0:63];
    reg [31:0] RandomWriteData;
    reg [3:0] RandomStrobes;
    integer RandomIndex,RandomWord,RandomSeed,TransferCountBefore;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            WaitCounter <= 0;
            LastSelect <= 0;
            LastAddress <= 0;
            LastWriteData <= 0;
            LastStrb <= 0;
            TransferCount <= 0;
            ProtocolActive <= 1'b0;
            ProtocolSelect <= 0;
            ProtocolAddress <= 0;
            ProtocolWriteData <= 0;
            ProtocolStrb <= 0;
            ProtocolWrite <= 1'b0;
        end
        else
        begin
            if((PSEL != 0) && !PENABLE)
            begin
                WaitCounter <= ConfiguredWait;
                LastSelect <= PSEL;
                LastAddress <= PADDR;
                ProtocolActive <= 1'b1;
                ProtocolSelect <= PSEL;
                ProtocolAddress <= PADDR;
                ProtocolWriteData <= PWDATA;
                ProtocolStrb <= PSTRB;
                ProtocolWrite <= PWRITE;
            end
            else if(PENABLE && WaitCounter != 0)
                WaitCounter <= WaitCounter-1'b1;

            if(PREADY)
            begin
                TransferCount <= TransferCount+1;
                ProtocolActive <= 1'b0;
                if(PWRITE)
                begin
                    LastWriteData <= PWDATA;
                    LastStrb <= PSTRB;
                end
            end

            if(PENABLE)
            begin
                Check(ProtocolActive,"APB access has a preceding setup phase");
                Check(CountOnes(PSEL) == 1,"APB select remains one-hot");
                Check(PSEL == ProtocolSelect,"APB select remains stable");
                Check(PADDR == ProtocolAddress,"APB address remains stable");
                Check(PWRITE == ProtocolWrite,"APB direction remains stable");
                if(PWRITE)
                begin
                    Check(PWDATA == ProtocolWriteData,"APB write data remains stable");
                    Check(PSTRB == ProtocolStrb,"APB strobes remain stable");
                end
            end
        end
    end

    initial
    begin
        clk = 1'b0;
        reset = 1'b1;
        Request = 1'b0;
        Write = 1'b0;
        Address = 32'b0;
        WriteData = 32'b0;
        ByteEnable = 4'b0;
        ConfiguredWait = 0;
        ErrorNext = 1'b0;
        Errors = 0;
        Checks = 0;

        repeat(3) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;

        BusAccess(1'b1,32'h0000_0000,32'h1122_3344,4'b1111,
                  CapturedReadData,CapturedError);
        Check(!CapturedError,"aligned RAM word write succeeds");
        BusAccess(1'b0,32'h0000_0000,32'b0,4'b1111,
                  CapturedReadData,CapturedError);
        Check(!CapturedError && CapturedReadData == 32'h1122_3344,
              "RAM word read returns the written value");

        BusAccess(1'b1,32'h0000_0000,32'h0000_AA00,4'b0010,
                  CapturedReadData,CapturedError);
        BusAccess(1'b1,32'h0000_0000,32'hBBBB_0000,4'b1100,
                  CapturedReadData,CapturedError);
        BusAccess(1'b0,32'h0000_0000,32'b0,4'b1111,
                  CapturedReadData,CapturedError);
        Check(CapturedReadData == 32'hBBBB_AA44,
              "RAM byte enables preserve untouched lanes");

        BusAccess(1'b1,32'h0000_7FFC,32'hCAFE_BABE,4'b1111,
                  CapturedReadData,CapturedError);
        BusAccess(1'b0,32'h0000_7FFC,32'b0,4'b1111,
                  CapturedReadData,CapturedError);
        Check(!CapturedError && CapturedReadData == 32'hCAFE_BABE,
              "last RAM word is accessible");

        BusAccess(1'b0,32'h0000_0002,32'b0,4'b1111,
                  CapturedReadData,CapturedError);
        Check(CapturedError,"misaligned native RAM request reports an error");

        for(RandomIndex=0; RandomIndex<64; RandomIndex=RandomIndex+1)
            ReferenceMemory[RandomIndex]=RAMWord(RandomIndex);
        RandomSeed=32'h524F_534F;
        for(RandomIndex=0; RandomIndex<200; RandomIndex=RandomIndex+1)
        begin
            RandomWord=$random(RandomSeed)&63;
            RandomWriteData=$random(RandomSeed);
            RandomStrobes=$random(RandomSeed)&4'hF;
            if(RandomStrobes==0)
                RandomStrobes=4'b0001;

            BusAccess(1'b1,RandomWord*4,RandomWriteData,RandomStrobes,
                      CapturedReadData,CapturedError);
            Check(!CapturedError,"randomized aligned RAM write succeeds");
            if(RandomStrobes[0]) ReferenceMemory[RandomWord][7:0]=RandomWriteData[7:0];
            if(RandomStrobes[1]) ReferenceMemory[RandomWord][15:8]=RandomWriteData[15:8];
            if(RandomStrobes[2]) ReferenceMemory[RandomWord][23:16]=RandomWriteData[23:16];
            if(RandomStrobes[3]) ReferenceMemory[RandomWord][31:24]=RandomWriteData[31:24];

            BusAccess(1'b0,RandomWord*4,32'b0,4'b1111,
                      CapturedReadData,CapturedError);
            Check(!CapturedError && CapturedReadData==ReferenceMemory[RandomWord],
                  "randomized RAM read matches the byte-lane reference model");
        end

        ConfiguredWait = 3;
        for(Target=0; Target<9; Target=Target+1)
        begin
            case(Target)
                0: TargetAddress = 32'h0001_0000;
                1: TargetAddress = 32'h0001_0040;
                2: TargetAddress = 32'h0001_0080;
                3: TargetAddress = 32'h0001_00C0;
                4: TargetAddress = 32'h0001_0100;
                5: TargetAddress = 32'h0001_0140;
                6: TargetAddress = 32'h0001_0180;
                7: TargetAddress = 32'h0001_01C0;
                default: TargetAddress = 32'h0001_0200;
            endcase
            BusAccess(1'b0,TargetAddress,32'b0,4'b1111,
                      CapturedReadData,CapturedError);
            Check(!CapturedError,"valid APB target completes without error");
            Check(LastSelect == (9'b1 << Target),"decoder selects expected APB completer");
            Check(CapturedReadData == (32'hA500_0000 | TargetAddress[17:2]),
                  "APB read data returns through requester");
        end

        ConfiguredWait = 5;
        BusAccess(1'b1,32'h0001_0044,32'hDEAD_BEEF,4'b0101,
                  CapturedReadData,CapturedError);
        Check(!CapturedError && LastSelect == 9'b000000010,
              "waited APB write reaches GPIO completer");
        Check(LastAddress == 16'h4011 && LastWriteData == 32'hDEAD_BEEF &&
              LastStrb == 4'b0101,"APB write payload and strobes are preserved");

        BusAccess(1'b0,32'h0001_0028,32'b0,4'b1111,
                  CapturedReadData,CapturedError);
        Check(!CapturedError && LastSelect==9'b000000001,
              "issue-control register is readable in system slot");
        BusAccess(1'b1,32'h0001_0028,32'h0000_0000,4'b0001,
                  CapturedReadData,CapturedError);
        Check(!CapturedError && LastSelect==9'b000000001,
              "issue-control register accepts lane-mode write");
        BusAccess(1'b0,32'h0001_002C,32'b0,4'b1111,
                  CapturedReadData,CapturedError);
        Check(CapturedError,"undefined register inside an APB slot faults");

        TransferCountBefore=TransferCount;
        BusAccess(1'b1,32'h0001_00C4,32'h1234_5678,4'b1111,
                  CapturedReadData,CapturedError);
        Check(CapturedError,"write to a read-only peripheral register faults");
        Check(TransferCount==TransferCountBefore,
              "invalid register direction never launches an APB transfer");

        BusAccess(1'b0,32'h0002_0000,32'b0,4'b1111,
                  CapturedReadData,CapturedError);
        Check(CapturedError,"unmapped address faults without an APB transfer");

        ErrorNext = 1'b1;
        BusAccess(1'b0,32'h0001_018C,32'b0,4'b1111,
                  CapturedReadData,CapturedError);
        Check(CapturedError,"APB slave error propagates to the core bus");
        ErrorNext = 1'b0;

        ConfiguredWait = 12;
        @(negedge clk);
        Request = 1'b1;
        Write = 1'b0;
        Address = 32'h0001_01C0;
        ByteEnable = 4'b1111;
        wait(PENABLE);
        @(negedge clk);
        reset = 1'b1;
        Request = 1'b0;
        repeat(2) @(posedge clk);
        #1;
        Check(PSEL == 0 && !PENABLE && !Ready,
              "reset cancels an APB transfer without a false completion");
        @(negedge clk);
        reset = 1'b0;
        ConfiguredWait = 0;
        BusAccess(1'b0,32'h0001_0000,32'b0,4'b1111,
                  CapturedReadData,CapturedError);
        Check(!CapturedError,"bus recovers after reset during an APB transfer");

        if(Errors == 0)
            $display("PASS: DataBusCornerCaseTB completed %0d checks",Checks);
        else
            $display("FAIL: DataBusCornerCaseTB found %0d errors in %0d checks",
                     Errors,Checks);

        #20;
        $finish;
    end

endmodule
