`timescale 1ns / 1ps

module RoSoC_V7_IntegrationTB;

    reg clk,reset,UART0RX,UART1RX,DOUT,SPIMISO;
    reg [15:0] GPIOInput;
    wire [15:0] GPIOOutput,GPIODirection;
    wire UART0TX,UART1TX,CS_n,SCLK,DIN;
    wire [5:0] PWMOut;
    tri SPIMOSI;
    wire SPICS,SPISCLK;
    wire TrapValid;
    wire [31:0] TrapCause,TrapPC,TrapValue;

    reg [15:0] ADCResponse;
    integer ADCResponseIndex;
    integer Index,Errors,Checks,Timeout,CommitCount;
    reg [8:0] SeenSelect;

    RoSoC_V7 #(.SysClk(1000000),.InstructionDepth(512),
    .DataDepth(1024)) UUT
    (.clk(clk),.reset(reset),.GPIOInput(GPIOInput),
    .GPIOOutput(GPIOOutput),.GPIODirection(GPIODirection),
    .UART0RX(UART0RX),.UART0TX(UART0TX),.UART1RX(UART1RX),
    .UART1TX(UART1TX),.DOUT(DOUT),.CS_n(CS_n),.SCLK(SCLK),.DIN(DIN),
    .PWMOut(PWMOut),.SPIMISO(SPIMISO),.SPIMOSI(SPIMOSI),
    .SPICS(SPICS),.SPISCLK(SPISCLK),.TrapValid(TrapValid),
    .TrapCause(TrapCause),.TrapPC(TrapPC),.TrapValue(TrapValue));

    task WriteInstruction;
        input integer WordIndex;
        input [31:0] Value;
        begin
            if(WordIndex[0])
                UUT.InstructionMemory.MemoryOdd[WordIndex/2]=Value;
            else
                UUT.InstructionMemory.MemoryEven[WordIndex/2]=Value;
        end
    endtask

    always #5 clk=!clk;

    function [31:0] RAMWord;
        input integer WordIndex;
        begin
            RAMWord={UUT.RAMmem.ByteBanks[3].DataMemoryByte.DataMemoryData[WordIndex],
                     UUT.RAMmem.ByteBanks[2].DataMemoryByte.DataMemoryData[WordIndex],
                     UUT.RAMmem.ByteBanks[1].DataMemoryByte.DataMemoryData[WordIndex],
                     UUT.RAMmem.ByteBanks[0].DataMemoryByte.DataMemoryData[WordIndex]};
        end
    endfunction

    function [31:0] EncodeI;
        input [11:0] Immediate;
        input [4:0] RS1;
        input [2:0] Funct3;
        input [4:0] RD;
        input [6:0] OpCode;
        begin
            EncodeI={Immediate,RS1,Funct3,RD,OpCode};
        end
    endfunction

    function [31:0] EncodeS;
        input [11:0] Immediate;
        input [4:0] RS2;
        input [4:0] RS1;
        input [2:0] Funct3;
        begin
            EncodeS={Immediate[11:5],RS2,RS1,Funct3,
                     Immediate[4:0],7'b0100011};
        end
    endfunction

    function [31:0] EncodeB;
        input [12:0] ByteOffset;
        input [4:0] RS2;
        input [4:0] RS1;
        input [2:0] Funct3;
        begin
            EncodeB={ByteOffset[12],ByteOffset[10:5],RS2,RS1,Funct3,
                     ByteOffset[4:1],ByteOffset[11],7'b1100011};
        end
    endfunction

    function [31:0] EncodeU;
        input [19:0] ImmediateUpper;
        input [4:0] RD;
        input [6:0] OpCode;
        begin
            EncodeU={ImmediateUpper,RD,OpCode};
        end
    endfunction

    function [31:0] EncodeJ;
        input [20:0] ByteOffset;
        input [4:0] RD;
        begin
            EncodeJ={ByteOffset[20],ByteOffset[10:1],ByteOffset[11],
                     ByteOffset[19:12],RD,7'b1101111};
        end
    endfunction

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

    always@(posedge clk)
    begin
        if(reset)
        begin
            SeenSelect<=9'b0;
            CommitCount<=0;
        end
        else
        begin
            SeenSelect<=SeenSelect|UUT.PSEL;
            if(UUT.CORE.CommitValid && UUT.CORE.CommitValidSecond)
                CommitCount<=CommitCount+2;
            else if(UUT.CORE.CommitValid || UUT.CORE.CommitValidSecond)
                CommitCount<=CommitCount+1;
            if(UUT.PENABLE)
            begin
                Check(UUT.PSEL!=0,"PENABLE always has an active APB completer");
                Check((UUT.PSEL&(UUT.PSEL-1'b1))==0,
                      "APB completer selection remains one-hot");
            end
        end
    end

    always@(negedge CS_n)
        ADCResponseIndex=15;

    always@(negedge SCLK)
    begin
        if(!CS_n && ADCResponseIndex>=0)
        begin
            DOUT=ADCResponse[ADCResponseIndex];
            ADCResponseIndex=ADCResponseIndex-1;
        end
    end

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        UART0RX=1'b1;
        UART1RX=1'b1;
        DOUT=1'b0;
        SPIMISO=1'b0;
        GPIOInput=16'b0;
        ADCResponse=16'h0321;
        ADCResponseIndex=15;
        Errors=0;
        Checks=0;
        Timeout=0;
        CommitCount=0;
        SeenSelect=9'b0;

        for(Index=0; Index<512; Index=Index+1)
            WriteInstruction(Index,32'h0000_0013);

        WriteInstruction(0,EncodeU(20'h00010,5'd1,7'b0110111));
        WriteInstruction(1,EncodeI(12'd0,5'd1,3'b010,5'd2,7'b0000011));
        WriteInstruction(2,EncodeI(12'd64,5'd1,3'b000,5'd1,7'b0010011));
        WriteInstruction(3,EncodeI(-12'sd1,5'd0,3'b000,5'd3,7'b0010011));
        WriteInstruction(4,EncodeS(12'd0,5'd3,5'd1,3'b010));
        WriteInstruction(5,EncodeS(12'd4,5'd3,5'd1,3'b010));
        WriteInstruction(6,EncodeI(12'd4,5'd1,3'b010,5'd4,7'b0000011));
        WriteInstruction(7,EncodeI(12'd64,5'd1,3'b000,5'd1,7'b0010011));
        WriteInstruction(8,EncodeI(12'd20,5'd0,3'b000,5'd5,7'b0010011));
        WriteInstruction(9,EncodeS(12'd8,5'd5,5'd1,3'b010));
        WriteInstruction(10,EncodeS(12'd4,5'd0,5'd1,3'b010));
        WriteInstruction(11,EncodeI(12'd1,5'd0,3'b000,5'd6,7'b0010011));
        WriteInstruction(12,EncodeS(12'd0,5'd6,5'd1,3'b010));
        WriteInstruction(13,32'h0000_0013);
        WriteInstruction(14,32'h0000_0013);
        WriteInstruction(15,32'h0000_0013);
        WriteInstruction(16,32'h0000_0013);
        WriteInstruction(17,32'h0000_0013);
        WriteInstruction(18,EncodeI(12'd4,5'd1,3'b010,5'd7,7'b0000011));
        WriteInstruction(19,EncodeI(12'd64,5'd1,3'b000,5'd1,7'b0010011));
        WriteInstruction(20,EncodeS(12'd0,5'd0,5'd1,3'b010));
        WriteInstruction(21,EncodeI(12'd4,5'd1,3'b010,5'd8,7'b0000011));
        WriteInstruction(22,EncodeI(12'd64,5'd1,3'b000,5'd1,7'b0010011));
        WriteInstruction(23,EncodeI(12'd4,5'd1,3'b010,5'd9,7'b0000011));
        WriteInstruction(24,EncodeI(12'd64,5'd1,3'b000,5'd1,7'b0010011));
        WriteInstruction(25,EncodeI(12'd1,5'd0,3'b000,5'd10,7'b0010011));
        WriteInstruction(26,EncodeS(12'd4,5'd10,5'd1,3'b010));
        WriteInstruction(27,EncodeI(12'd128,5'd0,3'b000,5'd11,7'b0010011));
        WriteInstruction(28,EncodeS(12'd8,5'd11,5'd1,3'b010));
        WriteInstruction(29,EncodeS(12'd0,5'd10,5'd1,3'b010));
        WriteInstruction(30,EncodeI(12'd64,5'd1,3'b000,5'd1,7'b0010011));
        WriteInstruction(31,EncodeS(12'd24,5'd10,5'd1,3'b010));
        WriteInstruction(32,EncodeI(12'd2,5'd0,3'b000,5'd12,7'b0010011));
        WriteInstruction(33,EncodeS(12'd32,5'd12,5'd1,3'b010));
        WriteInstruction(34,EncodeI(12'h041,5'd0,3'b000,5'd13,7'b0010011));
        WriteInstruction(35,EncodeS(12'd0,5'd13,5'd1,3'b010));
        WriteInstruction(36,EncodeI(12'd36,5'd1,3'b010,5'd14,7'b0000011));
        WriteInstruction(37,EncodeB(-13'sd4,5'd0,5'd14,3'b000));
        WriteInstruction(38,EncodeI(12'd12,5'd1,3'b010,5'd15,7'b0000011));
        WriteInstruction(39,EncodeI(12'd64,5'd1,3'b000,5'd1,7'b0010011));
        WriteInstruction(40,EncodeI(12'd0,5'd0,3'b000,5'd16,7'b0010011));
        WriteInstruction(41,EncodeS(12'd0,5'd16,5'd1,3'b010));
        WriteInstruction(42,EncodeI(12'd4,5'd1,3'b010,5'd17,7'b0000011));
        WriteInstruction(43,EncodeI(12'd64,5'd1,3'b000,5'd1,7'b0010011));
        WriteInstruction(44,EncodeI(-12'sd3,5'd0,3'b000,5'd18,7'b0010011));
        WriteInstruction(45,EncodeS(12'd8,5'd18,5'd1,3'b010));
        WriteInstruction(46,EncodeI(12'd7,5'd0,3'b000,5'd19,7'b0010011));
        WriteInstruction(47,EncodeS(12'd12,5'd19,5'd1,3'b010));
        WriteInstruction(48,EncodeI(12'd9,5'd0,3'b000,5'd20,7'b0010011));
        WriteInstruction(49,EncodeS(12'd0,5'd20,5'd1,3'b010));
        WriteInstruction(50,EncodeI(12'd16,5'd1,3'b010,5'd21,7'b0000011));
        WriteInstruction(51,EncodeI(12'd20,5'd1,3'b010,5'd22,7'b0000011));
        WriteInstruction(52,EncodeS(12'd0,5'd2,5'd0,3'b010));
        WriteInstruction(53,EncodeS(12'd4,5'd4,5'd0,3'b010));
        WriteInstruction(54,EncodeS(12'd8,5'd7,5'd0,3'b010));
        WriteInstruction(55,EncodeS(12'd12,5'd15,5'd0,3'b010));
        WriteInstruction(56,EncodeS(12'd16,5'd21,5'd0,3'b010));
        WriteInstruction(57,EncodeS(12'd20,5'd22,5'd0,3'b010));
        WriteInstruction(58,EncodeJ(21'd0,5'd0));

        repeat(4) @(posedge clk);
        @(negedge clk);
        reset=1'b0;

        while(RAMWord(0)!==32'h5253_5637 && Timeout<10000)
        begin
            @(posedge clk);
            Timeout=Timeout+1;
        end
        repeat(30) @(posedge clk);
        #1;

        Check(Timeout<10000,"processor completes the full SoC program");
        Check(!TrapValid,"valid SoC firmware completes without an exception");
        Check(RAMWord(0)==32'h5253_5637,
              "system identification register reaches software");
        $display("Integration observations: GPIO=%08h TIMER=%08h ADC=%08h MAC=%08h_%08h",
                 RAMWord(1),RAMWord(2),RAMWord(3),RAMWord(5),RAMWord(4));
        $display("Internal GPIO dir=%04h data=%04h; MAC A=%08h B=%08h control=%08h result=%016h",
                 UUT.GPIOModule.GPIODir,UUT.GPIOModule.GPIOData,
                 UUT.MACModule.OperandA,UUT.MACModule.OperandB,
                 UUT.MACModule.MACControl,UUT.MACModule.MACResult);
        Check(RAMWord(1)==32'h0000_FFFF,
              "GPIO direction, output and readback work through APB");
        Check(RAMWord(2)>0 && RAMWord(2)<=20,
              "timer advances and respects its programmed limit");
        Check((RAMWord(3)&32'h0000_0FFF)==32'h0000_0321,
              "ADC serial sample reaches the processor as raw data");
        Check(RAMWord(4)==32'hFFFF_FFEB &&
              RAMWord(5)==32'hFFFF_FFFF,
              "signed MAC returns the complete 64-bit product");
        Check(SeenSelect==9'b111111111,
              "firmware reaches every APB completer in the SoC");
        Check(CommitCount>50,"core commits the program while honoring bus stalls");
        Check(UUT.PWMModule.PWMEnable && UUT.PWMModule.PWM0DC==8'd128,
              "PWM configuration reaches the original PWM datapath");

        if(Errors==0)
            $display("PASS: RoSoC_V7_IntegrationTB completed %0d checks",Checks);
        else
            $display("FAIL: RoSoC_V7_IntegrationTB found %0d errors in %0d checks",
                     Errors,Checks);

        #30;
        $finish;
    end

endmodule
