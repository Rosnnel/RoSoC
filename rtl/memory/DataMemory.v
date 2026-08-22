`timescale 1ns / 1ps
`default_nettype none

module DataMemory #(
    parameter Width = 32,
    parameter Depth = 4096,
    parameter BaseAddress = 32'h1000_0000,
    parameter DataFile = ""
)(
    clk,
    reset,
    Request,
    Write,
    ByteAddress,
    WriteData,
    ByteEnable,
    ReadData,
    Ready,
    Error
);

    localparam AddrLines = $clog2(Depth);
    localparam [31:0] SizeBytes = Depth * 4;

    input clk, reset, Request, Write;
    input [31:0] ByteAddress, WriteData;
    input [3:0] ByteEnable;
    output reg [31:0] ReadData;
    output Ready, Error;

    reg [Width-1:0] Memory [0:Depth-1];
    integer InitialIndex;
    reg ResponseState, ResponseError;
    wire AddressInRange = (ByteAddress >= BaseAddress) &&
                          (ByteAddress < (BaseAddress + SizeBytes));
    wire [31:0] AddressOffset = ByteAddress - BaseAddress;
    wire [AddrLines-1:0] WordAddress = AddressOffset[AddrLines+1:2];

    assign Ready = ResponseState;
    assign Error = ResponseState && ResponseError;

    initial
    begin
        for(InitialIndex = 0; InitialIndex < Depth; InitialIndex = InitialIndex + 1)
            Memory[InitialIndex] = {Width{1'b0}};
        if(DataFile != "")
            $readmemh(DataFile, Memory);
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            ResponseState <= 1'b0;
            ResponseError <= 1'b0;
            ReadData <= 32'b0;
        end
        else
        begin
            ResponseState <= 1'b0;
            ResponseError <= 1'b0;

            if(Request && !ResponseState)
            begin
                ResponseState <= 1'b1;
                ResponseError <= !AddressInRange;
                if(AddressInRange)
                begin
                    if(Write)
                    begin
                        if(ByteEnable[0]) Memory[WordAddress][7:0] <= WriteData[7:0];
                        if(ByteEnable[1]) Memory[WordAddress][15:8] <= WriteData[15:8];
                        if(ByteEnable[2]) Memory[WordAddress][23:16] <= WriteData[23:16];
                        if(ByteEnable[3]) Memory[WordAddress][31:24] <= WriteData[31:24];
                    end
                    else
                    begin
                        ReadData <= Memory[WordAddress];
                    end
                end
            end
        end
    end

endmodule

`default_nettype wire
