`timescale 1ns / 1ps
`default_nettype none
`include "RoSoC_V5_MemoryMap.vh"

module AddressDecoder(Address,Write,MemorySelect,PeripheralValid,PeripheralSelect,
PeripheralAddress);

    input Write;
    input [31:0] Address;
    output MemorySelect;
    output reg PeripheralValid;
    output reg [3:0] PeripheralSelect;
    output [15:0] PeripheralAddress;

    assign MemorySelect =
        (Address < (`ROSOC_V5_DATA_BASE + `ROSOC_V5_DATA_SIZE));

    assign PeripheralAddress = Address[17:2];

    always@(*)
    begin
        PeripheralValid = 1'b1;
        PeripheralSelect = `ROSOC_V5_SYSTEM_SEL;

        case(PeripheralAddress)
            16'h0400,16'h0401,16'h0402,16'h0403,
            16'h0404,16'h0405,16'h0406:
            begin
                PeripheralSelect = `ROSOC_V5_SYSTEM_SEL;
                PeripheralValid = !Write;
            end

            16'h0410,16'h0411:
                PeripheralSelect = `ROSOC_V5_GPIO_SEL;

            16'h0420,16'h0421,16'h0422,16'h0423,
            16'h0424,16'h0425:
                PeripheralSelect = `ROSOC_V5_TIMER_SEL;

            16'h0430,16'h0432:
                PeripheralSelect = `ROSOC_V5_UART0_SEL;

            16'h0431,16'h0433:
            begin
                PeripheralSelect = `ROSOC_V5_UART0_SEL;
                PeripheralValid = !Write;
            end

            16'h0440,16'h0442:
                PeripheralSelect = `ROSOC_V5_UART1_SEL;

            16'h0441,16'h0443:
            begin
                PeripheralSelect = `ROSOC_V5_UART1_SEL;
                PeripheralValid = !Write;
            end

            16'h0450,16'h0451,16'h0452,16'h0453,
            16'h0454,16'h0455,16'h0456,16'h0457:
                PeripheralSelect = `ROSOC_V5_PWM_SEL;

            16'h0460,16'h0466,16'h0467,16'h0468:
                PeripheralSelect = `ROSOC_V5_ADCCIC_SEL;

            16'h0461,16'h0462,16'h0463,16'h0464,
            16'h0465,16'h0469,16'h046A:
            begin
                PeripheralSelect = `ROSOC_V5_ADCCIC_SEL;
                PeripheralValid = !Write;
            end

            16'h0470,16'h0472:
                PeripheralSelect = `ROSOC_V5_SPI0_SEL;

            16'h0471,16'h0473:
            begin
                PeripheralSelect = `ROSOC_V5_SPI0_SEL;
                PeripheralValid = !Write;
            end

            16'h0480,16'h0482,16'h0483,16'h0484,16'h0485:
                PeripheralSelect = `ROSOC_V5_MAC_SEL;

            16'h0481,16'h0486:
            begin
                PeripheralSelect = `ROSOC_V5_MAC_SEL;
                PeripheralValid = !Write;
            end

            default:
            begin
                PeripheralValid = 1'b0;
                PeripheralSelect = `ROSOC_V5_SYSTEM_SEL;
            end
        endcase
    end

endmodule

`default_nettype wire
