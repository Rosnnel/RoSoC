`timescale 1ns / 1ps
`default_nettype none

module CICModule #(parameter Stages = 4,
                   parameter Decimation = 2,
                   parameter InputWidth = 32,
                   parameter InternalWidth = 48)
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr,IRQ);

    input clk,reset,RdWr,Busy;
    input [31:0] ReceivedData;
    input [15:0] Address;
    output IRQ;
    output reg RespReady;
    output reg [31:0] ResponseData;

    localparam CONTROLADDR = 16'h0900,
               STATUSADDR  = 16'h0904,
               INPUTADDR   = 16'h0908,
               OUTLOADDR   = 16'h090C,
               OUTHIADDR   = 16'h0910,
               CONFIGADDR  = 16'h0914;
    localparam CounterWidth = (Decimation <= 2) ? 1 : $clog2(Decimation);
    localparam [31:0] DecimationTerminal = Decimation-1;

    reg [31:0] CICControl,InputRegister;
    reg signed [InternalWidth-1:0] OutputData;
    reg signed [InternalWidth-1:0] Integrator [0:Stages-1];
    reg signed [InternalWidth-1:0] CombDelay [0:Stages-1];
    reg [CounterWidth-1:0] DecimationCounter;
    reg OutputValid;

    reg signed [InternalWidth-1:0] Cascade,CombCascade,CombDifference;
    integer StageIndex;

    localparam Idle      = 4'b0000,
               WrControl = 4'b0001,
               RdControl = 4'b0010,
               WrStatus  = 4'b0011,
               RdStatus  = 4'b0100,
               WrInput   = 4'b0101,
               RdInput   = 4'b0110,
               RdOutLo   = 4'b0111,
               RdOutHi   = 4'b1000,
               RdConfig  = 4'b1001,
               Return    = 4'b1010;

    reg [3:0] CS,NS;

    assign IRQ = OutputValid && CICControl[8];

    always@(posedge clk or posedge reset)
    begin
        if(reset) CS <= Idle;
        else CS <= NS;
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                if(Busy && RdWr && Address==CONTROLADDR) NS=WrControl;
                else if(Busy && !RdWr && Address==CONTROLADDR) NS=RdControl;
                else if(Busy && RdWr && Address==STATUSADDR) NS=WrStatus;
                else if(Busy && !RdWr && Address==STATUSADDR) NS=RdStatus;
                else if(Busy && RdWr && Address==INPUTADDR) NS=WrInput;
                else if(Busy && !RdWr && Address==INPUTADDR) NS=RdInput;
                else if(Busy && !RdWr && Address==OUTLOADDR) NS=RdOutLo;
                else if(Busy && !RdWr && Address==OUTHIADDR) NS=RdOutHi;
                else if(Busy && !RdWr && Address==CONFIGADDR) NS=RdConfig;
                else NS=Idle;
            end
            WrControl,RdControl,WrStatus,RdStatus,WrInput,RdInput,
            RdOutLo,RdOutHi,RdConfig:
                NS=Return;
            Return: NS=Idle;
            default: NS=Idle;
        endcase
    end

    always@(*)
    begin
        case(CS)
            Return: RespReady=1'b1;
            default: RespReady=1'b0;
        endcase
    end

    // Blocking temporaries preserve the arithmetic cascade within a sample;
    // the actual CIC state remains registered with nonblocking assignments.
    // verilator lint_off BLKSEQ
    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            CICControl <= 32'h0000_0001;
            InputRegister <= 32'b0;
            OutputData <= {InternalWidth{1'b0}};
            DecimationCounter <= {CounterWidth{1'b0}};
            OutputValid <= 1'b0;
            Cascade = {InternalWidth{1'b0}};
            CombCascade = {InternalWidth{1'b0}};
            CombDifference = {InternalWidth{1'b0}};
            for(StageIndex=0; StageIndex<Stages; StageIndex=StageIndex+1)
            begin
                Integrator[StageIndex] <= {InternalWidth{1'b0}};
                CombDelay[StageIndex] <= {InternalWidth{1'b0}};
            end
        end
        else
        begin
            if(CS == WrControl)
            begin
                CICControl <= {ReceivedData[31:1],ReceivedData[0]};
                if(ReceivedData[1])
                begin
                    DecimationCounter <= {CounterWidth{1'b0}};
                    OutputValid <= 1'b0;
                    OutputData <= {InternalWidth{1'b0}};
                    for(StageIndex=0; StageIndex<Stages; StageIndex=StageIndex+1)
                    begin
                        Integrator[StageIndex] <= {InternalWidth{1'b0}};
                        CombDelay[StageIndex] <= {InternalWidth{1'b0}};
                    end
                end
            end
            else if(CS == WrStatus && ReceivedData[1])
                OutputValid <= 1'b0;
            else if((CS == RdOutLo) || (CS == RdOutHi))
                OutputValid <= 1'b0;
            else if(CS == WrInput && CICControl[0])
            begin
                InputRegister <= ReceivedData;
                Cascade = {{(InternalWidth-InputWidth){ReceivedData[InputWidth-1]}},
                           ReceivedData[InputWidth-1:0]};
                for(StageIndex=0; StageIndex<Stages; StageIndex=StageIndex+1)
                begin
                    Cascade = Integrator[StageIndex] + Cascade;
                    Integrator[StageIndex] <= Cascade;
                end

                if(DecimationCounter == DecimationTerminal[CounterWidth-1:0])
                begin
                    DecimationCounter <= {CounterWidth{1'b0}};
                    CombCascade = Cascade;
                    for(StageIndex=0; StageIndex<Stages; StageIndex=StageIndex+1)
                    begin
                        CombDifference = CombCascade - CombDelay[StageIndex];
                        CombDelay[StageIndex] <= CombCascade;
                        CombCascade = CombDifference;
                    end
                    OutputData <= CombCascade;
                    OutputValid <= 1'b1;
                end
                else
                    DecimationCounter <= DecimationCounter + 1'b1;
            end
        end
    end
    // verilator lint_on BLKSEQ

    always@(*)
    begin
        case(Address)
            CONTROLADDR: ResponseData=CICControl;
            STATUSADDR: ResponseData={30'b0,OutputValid,1'b1};
            INPUTADDR: ResponseData=InputRegister;
            OUTLOADDR: ResponseData=OutputData[31:0];
            OUTHIADDR: ResponseData={{(64-InternalWidth){OutputData[InternalWidth-1]}},
                                  OutputData[InternalWidth-1:32]};
            CONFIGADDR: ResponseData={InternalWidth[7:0],InputWidth[7:0],
                                   Decimation[7:0],Stages[7:0]};
            default: ResponseData=32'b0;
        endcase
    end

endmodule

`default_nettype wire
