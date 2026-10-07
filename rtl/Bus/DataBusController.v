`timescale 1ns / 1ps

/*
 * The RoSoC_V3 LSU separated local RAM and APB transfers. This controller
 * preserves that separation around the bus-facing RV32I core.
 */
module DataBusController
(clk,reset,Request,Write,Address,WriteData,ByteEnable,ReadData,Ready,Error,
 RAMRequest,RAMWrite,RAMAddress,RAMWriteData,RAMByteEnable,RAMReadData,
 RAMReady,RAMError,APBStart,APBRd,APBWr,APBAddress,APBSel,APBWriteData,
 APBStrb,APBBusy,APBDone,APBError,APBDataReceived);

    input clk,reset,Request,Write;
    input [31:0] Address,WriteData;
    input [3:0] ByteEnable;
    output reg [31:0] ReadData;
    output reg Ready,Error;

    output reg RAMRequest;
    output RAMWrite;
    output [31:0] RAMAddress,RAMWriteData;
    output [3:0] RAMByteEnable;
    input [31:0] RAMReadData;
    input RAMReady,RAMError;

    output reg APBStart,APBRd,APBWr;
    output reg [15:0] APBAddress;
    output reg [3:0] APBSel;
    output reg [31:0] APBWriteData;
    output reg [3:0] APBStrb;
    input APBBusy,APBDone,APBError;
    input [31:0] APBDataReceived;

    wire MemorySelect,PeripheralValid;
    wire [3:0] DecodedPeripheralSelect;
    wire [15:0] DecodedPeripheralAddress;

    AddressDecoder AddressDecoder
    (.Address(Address),.Write(Write),.MemorySelect(MemorySelect),
    .PeripheralValid(PeripheralValid),
    .PeripheralSelect(DecodedPeripheralSelect),
    .PeripheralAddress(DecodedPeripheralAddress));

    localparam Idle          = 3'b000,
               MemoryWait    = 3'b010,
               APBLaunch     = 3'b011,
               APBWait       = 3'b100,
               ErrorResponse = 3'b101;

    reg [2:0] CS,NS;
    reg LatchedWrite;
    reg [31:0] LatchedAddress,LatchedWriteData;
    reg [3:0] LatchedByteEnable;

    // Drive the synchronous RAM on the same edge that captures the request.
    // After that edge, the held fields remain stable until RAMReady.
    assign RAMWrite=(CS==Idle) ? Write : LatchedWrite;
    assign RAMAddress=(CS==Idle) ? Address : LatchedAddress;
    assign RAMWriteData=(CS==Idle) ? WriteData : LatchedWriteData;
    assign RAMByteEnable=(CS==Idle) ? ByteEnable : LatchedByteEnable;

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
                if(Request && MemorySelect) NS=MemoryWait;
                else if(Request && PeripheralValid) NS=APBLaunch;
                else if(Request) NS=ErrorResponse;
                else NS=Idle;
            end
            MemoryWait:
            begin
                if(RAMReady) NS=Idle;
                else NS=MemoryWait;
            end
            APBLaunch:
            begin
                if(APBBusy)
                    NS=APBLaunch;
                else
                    NS=APBWait;
            end
            APBWait:
            begin
                if(APBDone) NS=Idle;
                else NS=APBWait;
            end
            ErrorResponse: NS=Idle;
            default: NS=Idle;
        endcase
    end

    always@(*)
    begin
        RAMRequest = 1'b0;
        APBStart = 1'b0;
        APBRd = 1'b0;
        APBWr = 1'b0;
        Ready = 1'b0;
        Error = 1'b0;
        ReadData = 32'b0;

        case(CS)
            Idle:
                RAMRequest = Request && MemorySelect;
            MemoryWait:
            begin
                Ready = RAMReady;
                Error = RAMReady && RAMError;
                ReadData = RAMReadData;
            end
            APBLaunch:
            begin
                APBStart = !APBBusy;
                APBRd = !LatchedWrite;
                APBWr = LatchedWrite;
            end
            APBWait:
            begin
                Ready = APBDone;
                Error = APBDone && APBError;
                ReadData = APBDataReceived;
            end
            ErrorResponse:
            begin
                Ready = 1'b1;
                Error = 1'b1;
            end
            default:
            begin
                Ready = 1'b0;
                Error = 1'b0;
            end
        endcase
    end

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            LatchedWrite <= 1'b0;
            LatchedAddress <= 32'b0;
            LatchedWriteData <= 32'b0;
            LatchedByteEnable <= 4'b0;
            APBAddress <= 16'b0;
            APBSel <= 4'b0;
            APBWriteData <= 32'b0;
            APBStrb <= 4'b0;
        end
        else if(CS == Idle && Request)
        begin
            LatchedWrite <= Write;
            LatchedAddress <= Address;
            LatchedWriteData <= WriteData;
            LatchedByteEnable <= ByteEnable;
            APBAddress <= DecodedPeripheralAddress;
            APBSel <= DecodedPeripheralSelect;
            APBWriteData <= WriteData;
            APBStrb <= ByteEnable;
        end
    end

endmodule
