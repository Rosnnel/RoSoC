//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps
`default_nettype none

module ADCCICModule #(
    parameter CONTROLADDR      = 16'h0460,
    parameter STATUSADDR       = 16'h0461,
    parameter OUTPUTADDR       = 16'h0462,
    parameter RAWDATAADDR      = 16'h0463,
    parameter FILTERLOWADDR    = 16'h0464,
    parameter FILTERHIGHADDR   = 16'h0465,
    parameter ADCDIVIDERADDR   = 16'h0466,
    parameter SAMPLEPERIODADDR = 16'h0467,
    parameter CICRATEADDR      = 16'h0468,
    parameter SAMPLECOUNTADDR  = 16'h0469,
    parameter FILTERCOUNTADDR  = 16'h046A,
    parameter SysClk           = 50000000,
    parameter ADCClkFreq       = 2000000,
    parameter WADC             = 12,
    parameter CICStages        = 4,
    parameter MaxCICRate       = 256
)
(clk,reset,DOUT,CS_n,SCLK,DIN,RespReady,Address,ReceivedData,WriteStrobes,
 ResponseData,Busy,RdWr);

    localparam CICGrowth = CICStages*$clog2(MaxCICRate);
    localparam CICWidth = WADC+CICGrowth;
    localparam [31:0] DefaultADCDivider =
        (SysClk/(2*ADCClkFreq) < 1) ? 1 : SysClk/(2*ADCClkFreq);
    localparam [31:0] DefaultSamplePeriod =
        (SysClk/10000 < 1) ? 1 : SysClk/10000;

    input clk,reset,DOUT,Busy,RdWr;
    input [15:0] Address;
    input [31:0] ReceivedData;
    input [3:0] WriteStrobes;

    output CS_n,SCLK,DIN;
    output reg RespReady;
    output reg [31:0] ResponseData;

    reg [31:0] ADCControl;
    reg [31:0] ADCClockDivider;
    reg [31:0] ADCSamplePeriod;
    reg [15:0] CICRate;
    reg [15:0] RawADCData;
    reg signed [CICWidth-1:0] FilteredData;
    reg [31:0] SampleCount,FilterCount;
    reg RawDataValid,FilterDataValid;

    function [31:0] MergeWrite;
        input [31:0] CurrentValue,NewValue;
        input [3:0] Strobes;
        begin
            MergeWrite = CurrentValue;
            if(Strobes[0]) MergeWrite[7:0] = NewValue[7:0];
            if(Strobes[1]) MergeWrite[15:8] = NewValue[15:8];
            if(Strobes[2]) MergeWrite[23:16] = NewValue[23:16];
            if(Strobes[3]) MergeWrite[31:24] = NewValue[31:24];
        end
    endfunction

    wire [31:0] MergedADCControl =
        MergeWrite(ADCControl,ReceivedData,WriteStrobes);
    wire [31:0] MergedADCClockDivider =
        MergeWrite(ADCClockDivider,ReceivedData,WriteStrobes);
    wire [31:0] MergedADCSamplePeriod =
        MergeWrite(ADCSamplePeriod,ReceivedData,WriteStrobes);
    wire [31:0] MergedCICRate =
        MergeWrite({16'b0,CICRate},ReceivedData,WriteStrobes);

    wire [2:0] ChannelSelect = ADCControl[3:1];
    wire AutoEnable = ADCControl[4];
    wire FilterSelect = ADCControl[5];
    wire CICEnable = ADCControl[6];
    wire CenterInput = ADCControl[8];

    reg ADCStartPulse;
    wire ADCReady,ADCBusy,ADCSampleValid;
    wire [15:0] ADCData;

    ADCController #(.SysClk(SysClk),.SPIClkFreq(ADCClkFreq)) ADCController
    (.clk(clk),.reset(reset),.ClockDivider(ADCClockDivider),
    .ChannelSelect(ChannelSelect),.ADCData(ADCData),.ADCBusy(ADCBusy),
    .EnADC(ADCStartPulse),.ADCReady(ADCReady),.SampleValid(ADCSampleValid),
    .CS_n(CS_n),.SCLK(SCLK),.DIN(DIN),.DOUT(DOUT));

    reg CICClearPulse;
    wire CICSamplePulse,CICOutputValid;
    wire signed [CICWidth-1:0] CICOutput;
    /*
     * The ADC128S022 returns straight-binary, unipolar samples. XORing the sign
     * bit is the WADC-bit equivalent of subtracting midscale and therefore
     * converts the code to two's-complement without increasing the datapath.
     */
    wire signed [WADC-1:0] CICInput = CenterInput ?
        $signed(ADCData[WADC-1:0] ^ {1'b1,{(WADC-1){1'b0}}}) :
        $signed(ADCData[WADC-1:0]);

    CICFilter #(.N(CICStages),.MaxRate(MaxCICRate),.WADC(WADC)) CICFilter
    (.clk(clk),.reset(reset),.Clear(CICClearPulse),
    .En(ADCSampleValid && CICEnable),.Rate(CICRate),.Xn(CICInput),
    .Yn(CICOutput),.SampleFlg(CICSamplePulse),.OutputValid(CICOutputValid));

    wire [31:0] SelectedOutput = FilterSelect ? FilteredData[31:0] :
                                               {16'b0,RawADCData};
    wire [31:0] FilteredHigh =
        {{(32-(CICWidth-32)){FilteredData[CICWidth-1]}},
          FilteredData[CICWidth-1:32]};
    wire [31:0] ADCStatus =
        {23'b0,CenterInput,CICSamplePulse,ADCReady,CICEnable,FilterSelect,AutoEnable,
         FilterDataValid,RawDataValid,ADCBusy};

    localparam Idle            = 5'b00000,
               WrControl       = 5'b00001,
               RdControl       = 5'b00010,
               RdStatus        = 5'b00011,
               RdOutput        = 5'b00100,
               RdRawData       = 5'b00101,
               RdFilterLow     = 5'b00110,
               RdFilterHigh    = 5'b00111,
               WrADCDivider    = 5'b01000,
               RdADCDivider    = 5'b01001,
               WrSamplePeriod  = 5'b01010,
               RdSamplePeriod  = 5'b01011,
               WrCICRate       = 5'b01100,
               RdCICRate       = 5'b01101,
               RdSampleCount   = 5'b01110,
               RdFilterCount   = 5'b01111,
               Return          = 5'b10000;

    reg [4:0] CS,NS;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
            CS <= Idle;
        else
            CS <= NS;
    end

    always@(*)
    begin
        case(CS)
            Idle:
            begin
                if(Busy && RdWr && Address == CONTROLADDR) NS=WrControl;
                else if(Busy && !RdWr && Address == CONTROLADDR) NS=RdControl;
                else if(Busy && !RdWr && Address == STATUSADDR) NS=RdStatus;
                else if(Busy && !RdWr && Address == OUTPUTADDR) NS=RdOutput;
                else if(Busy && !RdWr && Address == RAWDATAADDR) NS=RdRawData;
                else if(Busy && !RdWr && Address == FILTERLOWADDR) NS=RdFilterLow;
                else if(Busy && !RdWr && Address == FILTERHIGHADDR) NS=RdFilterHigh;
                else if(Busy && RdWr && Address == ADCDIVIDERADDR) NS=WrADCDivider;
                else if(Busy && !RdWr && Address == ADCDIVIDERADDR) NS=RdADCDivider;
                else if(Busy && RdWr && Address == SAMPLEPERIODADDR) NS=WrSamplePeriod;
                else if(Busy && !RdWr && Address == SAMPLEPERIODADDR) NS=RdSamplePeriod;
                else if(Busy && RdWr && Address == CICRATEADDR) NS=WrCICRate;
                else if(Busy && !RdWr && Address == CICRATEADDR) NS=RdCICRate;
                else if(Busy && !RdWr && Address == SAMPLECOUNTADDR) NS=RdSampleCount;
                else if(Busy && !RdWr && Address == FILTERCOUNTADDR) NS=RdFilterCount;
                else NS=Idle;
            end
            WrControl,RdControl,RdStatus,RdOutput,RdRawData,RdFilterLow,
            RdFilterHigh,WrADCDivider,RdADCDivider,WrSamplePeriod,
            RdSamplePeriod,WrCICRate,RdCICRate,RdSampleCount,RdFilterCount:
                NS=Return;
            Return:
                NS=Idle;
            default:
                NS=Idle;
        endcase
    end

    always@(*)
    begin
        if(CS == Return)
            RespReady = 1'b1;
        else
            RespReady = 1'b0;
    end

    always@(*)
    begin
        case(Address)
            CONTROLADDR:      ResponseData=ADCControl;
            STATUSADDR:       ResponseData=ADCStatus;
            OUTPUTADDR:       ResponseData=SelectedOutput;
            RAWDATAADDR:      ResponseData={16'b0,RawADCData};
            FILTERLOWADDR:    ResponseData=FilteredData[31:0];
            FILTERHIGHADDR:   ResponseData=FilteredHigh;
            ADCDIVIDERADDR:   ResponseData=ADCClockDivider;
            SAMPLEPERIODADDR: ResponseData=ADCSamplePeriod;
            CICRATEADDR:      ResponseData={16'b0,CICRate};
            SAMPLECOUNTADDR:  ResponseData=SampleCount;
            FILTERCOUNTADDR:  ResponseData=FilterCount;
            default:        ResponseData=32'b0;
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            ADCControl <= 32'b0;
            ADCClockDivider <= DefaultADCDivider;
            ADCSamplePeriod <= DefaultSamplePeriod;
            CICRate <= 16'd2;
            CICClearPulse <= 1'b0;
        end
        else
        begin
            CICClearPulse <= 1'b0;

            if(CS == WrControl)
            begin
                ADCControl <= MergedADCControl & 32'hFFFF_FF7E;
                CICClearPulse <= MergedADCControl[7];
            end
            else if(CS == WrADCDivider)
                ADCClockDivider <= (MergedADCClockDivider == 0) ?
                                   32'd1 : MergedADCClockDivider;
            else if(CS == WrSamplePeriod)
                ADCSamplePeriod <= (MergedADCSamplePeriod == 0) ?
                                   32'd1 : MergedADCSamplePeriod;
            else if(CS == WrCICRate)
            begin
                CICClearPulse <= 1'b1;
                if(MergedCICRate[15:0] == 0)
                    CICRate <= 16'd1;
                else if(MergedCICRate > MaxCICRate)
                    CICRate <= MaxCICRate;
                else
                    CICRate <= MergedCICRate[15:0];
            end
        end
    end

    reg [31:0] AutoCounter;
    reg ManualPending,AutoPending;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            AutoCounter <= 32'b0;
            ManualPending <= 1'b0;
            AutoPending <= 1'b0;
            ADCStartPulse <= 1'b0;
        end
        else
        begin
            ADCStartPulse <= 1'b0;

            if(CS == WrControl && MergedADCControl[0])
                ManualPending <= 1'b1;

            if(!AutoEnable || (CS == WrControl && !MergedADCControl[4]))
            begin
                AutoCounter <= 32'b0;
                AutoPending <= 1'b0;
            end
            else if(AutoCounter >= ADCSamplePeriod-1'b1)
            begin
                AutoCounter <= 32'b0;
                AutoPending <= 1'b1;
            end
            else
                AutoCounter <= AutoCounter+1'b1;

            if(ADCReady && (ManualPending || AutoPending))
            begin
                ADCStartPulse <= 1'b1;
                ManualPending <= 1'b0;
                AutoPending <= 1'b0;
            end
        end
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            RawADCData <= 16'b0;
            FilteredData <= {CICWidth{1'b0}};
            SampleCount <= 32'b0;
            FilterCount <= 32'b0;
            RawDataValid <= 1'b0;
            FilterDataValid <= 1'b0;
        end
        else
        begin
            if(CICClearPulse)
            begin
                FilteredData <= {CICWidth{1'b0}};
                FilterCount <= 32'b0;
                FilterDataValid <= 1'b0;
            end

            if(ADCSampleValid)
            begin
                RawADCData <= ADCData;
                SampleCount <= SampleCount+1'b1;
                RawDataValid <= 1'b1;
            end
            else if(CS == RdRawData || (CS == RdOutput && !FilterSelect))
                RawDataValid <= 1'b0;

            if(CICOutputValid)
            begin
                FilteredData <= CICOutput;
                FilterCount <= FilterCount+1'b1;
                FilterDataValid <= 1'b1;
            end
            else if(CS == RdFilterLow || CS == RdFilterHigh ||
                    (CS == RdOutput && FilterSelect))
                FilterDataValid <= 1'b0;
        end
    end

endmodule

`default_nettype wire
