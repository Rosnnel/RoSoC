`timescale 1ns / 1ps
`default_nettype none

// Fatal precise-trap state for the first pipelined milestone. The oldest
// instruction supplies the cause, PC and value when it leaves MEM/WB.
module PipelineExceptionController(
    clk,
    reset,
    Capture,
    CaptureCause,
    CapturePC,
    CaptureValue,
    TrapValid,
    TrapCause,
    TrapPC,
    TrapValue
);

    input clk,reset,Capture;
    input [31:0] CaptureCause,CapturePC,CaptureValue;
    output reg TrapValid;
    output reg [31:0] TrapCause,TrapPC,TrapValue;

    always@(posedge clk or posedge reset)
    begin
        if(reset)
        begin
            TrapValid<=1'b0;
            TrapCause<=32'b0;
            TrapPC<=32'b0;
            TrapValue<=32'b0;
        end
        else if(!TrapValid && Capture)
        begin
            TrapValid<=1'b1;
            TrapCause<=CaptureCause;
            TrapPC<=CapturePC;
            TrapValue<=CaptureValue;
        end
    end

endmodule

`default_nettype wire
