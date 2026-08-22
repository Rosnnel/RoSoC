`timescale 1ns / 1ps
`default_nettype none
`include "ROSSoCMemoryMap.vh"

module AddressDecoder #(
    parameter DataMemoryDepth = 4096
)(
    Address,
    SelectDataMemory,
    PeripheralSelect,
    AddressMapped
);

    localparam [31:0] DataMemorySize = DataMemoryDepth * 4;

    input [31:0] Address;
    output SelectDataMemory;
    output reg [`ROSSOC_PERIPHERAL_COUNT-1:0] PeripheralSelect;
    output AddressMapped;

    assign SelectDataMemory =
        (Address >= `ROSSOC_DATA_BASE) &&
        (Address < (`ROSSOC_DATA_BASE + DataMemorySize));

    always@(*)
    begin
        PeripheralSelect = {`ROSSOC_PERIPHERAL_COUNT{1'b0}};
        if((Address >= `ROSSOC_SYSTEM_BASE) &&
           (Address < (`ROSSOC_SYSTEM_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[0] = 1'b1;
        else if((Address >= `ROSSOC_GPIO_BASE) &&
                (Address < (`ROSSOC_GPIO_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[1] = 1'b1;
        else if((Address >= `ROSSOC_TIMER_BASE) &&
                (Address < (`ROSSOC_TIMER_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[2] = 1'b1;
        else if((Address >= `ROSSOC_UART0_BASE) &&
                (Address < (`ROSSOC_UART0_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[3] = 1'b1;
        else if((Address >= `ROSSOC_UART1_BASE) &&
                (Address < (`ROSSOC_UART1_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[4] = 1'b1;
        else if((Address >= `ROSSOC_PWM_BASE) &&
                (Address < (`ROSSOC_PWM_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[5] = 1'b1;
        else if((Address >= `ROSSOC_ADC_BASE) &&
                (Address < (`ROSSOC_ADC_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[6] = 1'b1;
        else if((Address >= `ROSSOC_SPI0_BASE) &&
                (Address < (`ROSSOC_SPI0_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[7] = 1'b1;
        else if((Address >= `ROSSOC_MAC_BASE) &&
                (Address < (`ROSSOC_MAC_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[8] = 1'b1;
        else if((Address >= `ROSSOC_CIC_BASE) &&
                (Address < (`ROSSOC_CIC_BASE + `ROSSOC_PERIPHERAL_SIZE)))
            PeripheralSelect[9] = 1'b1;
    end

    assign AddressMapped = SelectDataMemory || (|PeripheralSelect);

endmodule

`default_nettype wire
