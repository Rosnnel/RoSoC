`timescale 1ns / 1ps
`default_nettype none

// Combinational adapter between RV32I load/store semantics and the SoC data bus.
// The core keeps the current instruction stable until DataReady is asserted.
module LoadStoreUnit(
    MemoryReadRequest,
    MemoryWriteRequest,
    EffectiveAddress,
    StoreData,
    AccessSize,
    LoadUnsigned,
    DataReadData,
    DataReady,
    DataError,
    BusRequest,
    BusWrite,
    BusAddress,
    BusWriteData,
    BusByteEnable,
    AddressMisaligned,
    LoadData,
    LoadDataValid,
    AccessFault
);

    input MemoryReadRequest, MemoryWriteRequest, LoadUnsigned;
    input [1:0] AccessSize;
    input [31:0] EffectiveAddress, StoreData;
    input [31:0] DataReadData;
    input DataReady, DataError;

    output BusRequest, BusWrite;
    output [31:0] BusAddress;
    output reg [31:0] BusWriteData;
    output reg [3:0] BusByteEnable;
    output AddressMisaligned;
    output reg [31:0] LoadData;
    output LoadDataValid, AccessFault;

    wire IsHalfword = (AccessSize == 2'b01);
    wire IsWord = (AccessSize == 2'b10);
    wire [1:0] ByteOffset = EffectiveAddress[1:0];
    wire [31:0] ShiftedReadData = DataReadData >> ({3'b000, ByteOffset} * 8);

    assign AddressMisaligned =
        (IsHalfword && EffectiveAddress[0]) ||
        (IsWord && (EffectiveAddress[1:0] != 2'b00));

    assign BusRequest = (MemoryReadRequest || MemoryWriteRequest) &&
                        !AddressMisaligned;
    assign BusWrite = MemoryWriteRequest;
    // The native bus carries an aligned 32-bit word plus byte strobes. Keeping
    // the byte offset in the strobes/data lets SRAM and APB use one convention.
    assign BusAddress = {EffectiveAddress[31:2], 2'b00};
    assign LoadDataValid = MemoryReadRequest && DataReady && !DataError;
    assign AccessFault = (MemoryReadRequest || MemoryWriteRequest) &&
                         DataReady && DataError;

    always@(*)
    begin
        BusWriteData = StoreData << ({3'b000, ByteOffset} * 8);
        case(AccessSize)
            2'b00: BusByteEnable = 4'b0001 << ByteOffset;
            2'b01: BusByteEnable = 4'b0011 << ByteOffset;
            2'b10: BusByteEnable = 4'b1111;
            default: BusByteEnable = 4'b0000;
        endcase
    end

    always@(*)
    begin
        case(AccessSize)
            2'b00:
                LoadData = LoadUnsigned ?
                           {24'b0, ShiftedReadData[7:0]} :
                           {{24{ShiftedReadData[7]}}, ShiftedReadData[7:0]};
            2'b01:
                LoadData = LoadUnsigned ?
                           {16'b0, ShiftedReadData[15:0]} :
                           {{16{ShiftedReadData[15]}}, ShiftedReadData[15:0]};
            2'b10: LoadData = ShiftedReadData;
            default: LoadData = ShiftedReadData;
        endcase
    end

endmodule

`default_nettype wire
