// SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
// © 2025 Rosnnel Moncada

module Generic_MasterSPI #(parameter SysClk = 100000000, SPIClkFreq = 2000000, WordLen = 8)
(clk,reset,ClockDivider,CPOL,CPHA,SPIGo,SPIMode,RxBusy,SS,TxBusy,SendData,
MOSI,ReceivedData,MISO,BitOrder,WordFlg,SCLK);

    input clk,reset,CPOL,CPHA,SPIGo,SPIMode,MISO,BitOrder;
    input [31:0] ClockDivider;
    input [WordLen-1:0] SendData;
    inout MOSI;
    output RxBusy,SS,TxBusy,WordFlg,SCLK;
    output reg [WordLen-1:0] ReceivedData;

    reg CPOLR,CPHAR,SPIModeR,EndianessR;
    localparam [31:0] LegacyClockDivider =
        (SysClk/(2*SPIClkFreq) < 1) ? 1 : SysClk/(2*SPIClkFreq);
    wire [31:0] SelectedClockDivider =
        (ClockDivider == 0) ? LegacyClockDivider : ClockDivider;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            CPOLR <= 1'b0;
            CPHAR <= 1'b0;
            SPIModeR <= 1'b0;
            EndianessR <= 1'b0;
        end
        else if(!TxBusy && !RxBusy)
        begin
            CPOLR <= CPOL;
            CPHAR <= CPHA;
            SPIModeR <= SPIMode;
            EndianessR <= BitOrder;
        end
    end

    wire EnSCLK,ShiftEdge,SampleEdge,EnCounter,WordFlg,LoadPISO,EnPISO,EnSIPO,EnReceivedReg,
         TristateMode;
    SPIMasterFSM SPIMasterFSM
    (.clk(clk),.reset(reset),.SPIGo(SPIGo),.EnSCLK(EnSCLK),.EnCounter(EnCounter),
    .WordFlg(WordFlg),.LoadPISO(LoadPISO),.EnPISO(EnPISO),.EnSIPO(EnSIPO),
    .EnReceivedReg(EnReceivedReg),.SPIMode(SPIModeR),.TxBusy(TxBusy),.SS(SS),
    .RxBusy(RxBusy),.TristateMode(TristateMode),.ShiftEdge(ShiftEdge));


    SCLKGenerator SCLKGen
    (.clk(clk),.reset(reset),.ClockDivider(SelectedClockDivider),.CPHA(CPHAR),
    .CPOL(CPOLR),.EnSCLK(EnSCLK),.SCLK(SCLK),.ShiftEdge(ShiftEdge),
    .SampleEdge(SampleEdge));

    DataWordCounter #(.WordLen(WordLen)) DataWordCounter
    (.clk(clk),.reset(reset),.EnCount(EnCounter),.SampleEdge(SampleEdge),
    .WordFlg(WordFlg));

    wire [WordLen-1:0] HBReceivedData;
    PISOZReg #(.WordLen(WordLen)) PISOZReg
    (.clk(clk),.reset(reset),.CPHA(CPHAR),.ShiftEdge(ShiftEdge),.EnPISO(EnPISO),
    .LoadPISO(LoadPISO),.WordFlg(WordFlg),.TristateMode(TristateMode),
    .BitOrder(EndianessR),.DataIN(SendData),.MOSI(MOSI),
    .HBReceviedData(HBReceivedData));

    wire [WordLen-1:0] FBReceivedData;
    SPISIPOReg #(.WordLen(WordLen)) SPISIPOReg
    (.clk(clk),.reset(reset),.SampleEdge(SampleEdge),.EnSIPO(EnSIPO),
    .BitOrder(EndianessR),.MISO(MISO),.ReceivedData(FBReceivedData));

    reg [WordLen-1:0] ReceivedDataC;
    always@(*)
    begin
        case(SPIModeR)
            1'b0: 
                ReceivedDataC = FBReceivedData;
            1'b1:   
                ReceivedDataC = HBReceivedData;
            default:
                ReceivedDataC = FBReceivedData;
        endcase
    end
    
    always@(posedge clk or posedge reset)
    begin
        if(reset)
            ReceivedData <= {WordLen{1'b0}};
        else if(EnReceivedReg)
            ReceivedData <= ReceivedDataC;
    end
    
endmodule
