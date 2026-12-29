`timescale 1ns / 1ps

module RoSoC_V7_ExceptionTB;

    reg clk,reset;
    reg [15:0] GPIOInput;
    wire [15:0] GPIOOutput,GPIODirection;
    wire UART0TX,UART1TX,CS_n,SCLK,DIN;
    wire [5:0] PWMOut;
    tri SPIMOSI;
    wire SPICS,SPISCLK,TrapValid;
    wire [31:0] TrapCause,TrapPC,TrapValue;
    integer Index,Errors,Checks,Timeout;
    reg InvalidAccessSelectedAPB;

    RoSoC_V7 #(.SysClk(1000000),.InstructionDepth(512),
    .DataDepth(1024)) UUT
    (.clk(clk),.reset(reset),.GPIOInput(GPIOInput),
    .GPIOOutput(GPIOOutput),.GPIODirection(GPIODirection),
    .UART0RX(1'b1),.UART0TX(UART0TX),.UART1RX(1'b1),.UART1TX(UART1TX),
    .DOUT(1'b0),.CS_n(CS_n),.SCLK(SCLK),.DIN(DIN),.PWMOut(PWMOut),
    .SPIMISO(1'b0),.SPIMOSI(SPIMOSI),.SPICS(SPICS),.SPISCLK(SPISCLK),
    .TrapValid(TrapValid),.TrapCause(TrapCause),.TrapPC(TrapPC),
    .TrapValue(TrapValue));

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

    function [31:0] EncodeU;
        input [19:0] ImmediateUpper;
        input [4:0] RD;
        begin
            EncodeU={ImmediateUpper,RD,7'b0110111};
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

    task ClearProgram;
        begin
            reset=1'b1;
            #1;
            for(Index=0; Index<512; Index=Index+1)
                WriteInstruction(Index,32'h0000_0013);
            for(Index=1; Index<32; Index=Index+1)
                UUT.CORE.RegisterFile.Registers[Index]=32'b0;
            InvalidAccessSelectedAPB=1'b0;
        end
    endtask

    task RunAndCheckTrap;
        input [31:0] ExpectedCause,ExpectedPC,ExpectedValue;
        input [8*64-1:0] Message;
        begin
            repeat(2) @(posedge clk);
            @(negedge clk);
            reset=1'b0;
            Timeout=0;
            while(!TrapValid && Timeout<80)
            begin
                @(posedge clk);
                Timeout=Timeout+1;
            end
            #1;
            Check(Timeout<80,"exception is raised before timeout");
            Check(TrapValid && TrapCause==ExpectedCause &&
                  TrapPC==ExpectedPC && TrapValue==ExpectedValue,Message);
        end
    endtask

    always@(posedge clk)
    begin
        if(!reset && UUT.PSEL!=0)
            InvalidAccessSelectedAPB<=1'b1;
    end

    initial
    begin
        clk=1'b0;
        reset=1'b1;
        GPIOInput=16'b0;
        Errors=0;
        Checks=0;
        Timeout=0;
        InvalidAccessSelectedAPB=1'b0;

        ClearProgram;
        WriteInstruction(0,EncodeU(20'h00010,5'd1));
        WriteInstruction(1,EncodeI(12'h02C,5'd1,3'b010,
                                                5'd2,7'b0000011));
        RunAndCheckTrap(32'd5,32'h0000_0004,32'h0001_002C,
                        "undefined register produces a precise load access fault");
        Check(!InvalidAccessSelectedAPB,
              "undefined register faults before selecting an APB completer");

        ClearProgram;
        WriteInstruction(0,EncodeU(20'h00010,5'd1));
        WriteInstruction(1,EncodeS(12'd0,5'd0,5'd1,3'b010));
        RunAndCheckTrap(32'd7,32'h0000_0004,32'h0001_0000,
                        "write to read-only system ID produces a store access fault");
        Check(!InvalidAccessSelectedAPB,
              "invalid register direction faults before APB setup");

        ClearProgram;
        WriteInstruction(0,EncodeU(20'h00020,5'd1));
        WriteInstruction(1,EncodeI(12'd0,5'd1,3'b010,
                                                5'd2,7'b0000011));
        RunAndCheckTrap(32'd5,32'h0000_0004,32'h0002_0000,
                        "unmapped region produces a precise load access fault");

        ClearProgram;
        WriteInstruction(0,EncodeI(12'd1,5'd0,3'b000,
                                                5'd1,7'b0010011));
        WriteInstruction(1,EncodeI(12'd0,5'd1,3'b010,
                                                5'd2,7'b0000011));
        RunAndCheckTrap(32'd4,32'h0000_0004,32'h0000_0001,
                        "misaligned word load traps inside the exact core LSU");

        ClearProgram;
        WriteInstruction(0,EncodeJ(21'h001000,5'd0));
        RunAndCheckTrap(32'd1,32'h0000_1000,32'h0000_1000,
                        "instruction fetch outside ROM produces a precise fault");

        if(Errors==0)
            $display("PASS: RoSoC_V7_ExceptionTB completed %0d checks",Checks);
        else
            $display("FAIL: RoSoC_V7_ExceptionTB found %0d errors in %0d checks",
                     Errors,Checks);
        #30;
        $finish;
    end

endmodule
