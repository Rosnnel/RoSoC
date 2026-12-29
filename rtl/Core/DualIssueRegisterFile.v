//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada

`timescale 1ns / 1ps

// Four combinational reads and two ordered writes. Slot 1 is younger and
// therefore wins a coincident write; normal pairing rejects that case.
module DualIssueRegisterFile #(parameter Width=32, NREGS=32, SecondLane=1)
(clk,WriteEnable,WriteEnableSecond,SourceRegister1,SourceRegister2,
 SourceRegister3,SourceRegister4,DestinationRegister,
 DestinationRegisterSecond,WriteData,WriteDataSecond,SourceData1,
 SourceData2,SourceData3,SourceData4,SourceDataRaw1,SourceDataRaw2);

    localparam RegLines=$clog2(NREGS);

    input clk,WriteEnable,WriteEnableSecond;
    input [RegLines-1:0] SourceRegister1,SourceRegister2;
    input [RegLines-1:0] SourceRegister3,SourceRegister4;
    input [RegLines-1:0] DestinationRegister,DestinationRegisterSecond;
    input [Width-1:0] WriteData,WriteDataSecond;
    output reg [Width-1:0] SourceData1,SourceData2;
    output reg [Width-1:0] SourceData3,SourceData4;
    output [Width-1:0] SourceDataRaw1,SourceDataRaw2;

    reg [Width-1:0] Registers [0:NREGS-1];

    // Decode may resolve an independent control transfer without the
    // write-through path. Pending producers are rejected by the core.
    assign SourceDataRaw1=(SourceRegister1==0) ?
                          {Width{1'b0}} : Registers[SourceRegister1];
    assign SourceDataRaw2=(SourceRegister2==0) ?
                          {Width{1'b0}} : Registers[SourceRegister2];

    always@(posedge clk)
    begin
        if(WriteEnable && (DestinationRegister!=0))
            Registers[DestinationRegister]<=WriteData;
        if(SecondLane && WriteEnableSecond && (DestinationRegisterSecond!=0))
            Registers[DestinationRegisterSecond]<=WriteDataSecond;
    end

    always@(*)
    begin
        SourceData1=Registers[SourceRegister1];
        SourceData2=Registers[SourceRegister2];
        SourceData3={Width{1'b0}};
        SourceData4={Width{1'b0}};

        if(SourceRegister1==0) SourceData1=0;
        else if(SecondLane && WriteEnableSecond &&
                DestinationRegisterSecond==SourceRegister1)
            SourceData1=WriteDataSecond;
        else if(WriteEnable && DestinationRegister==SourceRegister1)
            SourceData1=WriteData;

        if(SourceRegister2==0) SourceData2=0;
        else if(SecondLane && WriteEnableSecond &&
                DestinationRegisterSecond==SourceRegister2)
            SourceData2=WriteDataSecond;
        else if(WriteEnable && DestinationRegister==SourceRegister2)
            SourceData2=WriteData;

        if(SecondLane)
        begin
            SourceData3=Registers[SourceRegister3];
            SourceData4=Registers[SourceRegister4];
            if(SourceRegister3==0) SourceData3=0;
            else if(WriteEnableSecond && DestinationRegisterSecond==SourceRegister3)
                SourceData3=WriteDataSecond;
            else if(WriteEnable && DestinationRegister==SourceRegister3)
                SourceData3=WriteData;

            if(SourceRegister4==0) SourceData4=0;
            else if(WriteEnableSecond && DestinationRegisterSecond==SourceRegister4)
                SourceData4=WriteDataSecond;
            else if(WriteEnable && DestinationRegister==SourceRegister4)
                SourceData4=WriteData;
        end
    end

endmodule
