`timescale 1ns / 1ps
`include "RoSoC_V7_MemoryMap.vh"

module AddressDecoder(Address,Write,MemorySelect,PeripheralValid,PeripheralSelect,
PeripheralAddress);

    input Write;
    input [31:0] Address;
    output MemorySelect;
    output reg PeripheralValid;
    output reg [3:0] PeripheralSelect;
    output [15:0] PeripheralAddress;

    assign MemorySelect =
        (Address < (`ROSOC_V6_DATA_BASE + `ROSOC_V6_DATA_SIZE));

    assign PeripheralAddress = Address[17:2];

    always@(*)
    begin
        PeripheralValid = 1'b1;
        PeripheralSelect = `ROSOC_V6_SYSTEM_SEL;

        // Experimental profile bank: snapshots RO, command word RW.
        // The original SystemCompleter/SystemModule retain APB timing.
        if(PeripheralAddress>=16'h40C0 && PeripheralAddress<=16'h40FF)
        begin
            PeripheralSelect = `ROSOC_V6_SYSTEM_SEL;
            PeripheralValid = !Write || PeripheralAddress==16'h40C0;
        end
        else case(PeripheralAddress)
            16'h4000,16'h4001,16'h4002,16'h4003,16'h4004,
            16'h4005,16'h4006,16'h4007,16'h4008,16'h4009:
            begin
                PeripheralSelect = `ROSOC_V6_SYSTEM_SEL;
                PeripheralValid = !Write;
            end

            16'h400A:
            begin
                PeripheralSelect = `ROSOC_V6_SYSTEM_SEL;
                PeripheralValid = 1'b1;
            end

            16'h4010,16'h4011:
                PeripheralSelect = `ROSOC_V6_GPIO_SEL;

            16'h4020,16'h4021,16'h4022,16'h4023,
            16'h4024,16'h4025:
                PeripheralSelect = `ROSOC_V6_TIMER_SEL;

            16'h4030,16'h4032:
                PeripheralSelect = `ROSOC_V6_UART0_SEL;

            16'h4031,16'h4033:
            begin
                PeripheralSelect = `ROSOC_V6_UART0_SEL;
                PeripheralValid = !Write;
            end

            16'h4040,16'h4042:
                PeripheralSelect = `ROSOC_V6_UART1_SEL;

            16'h4041,16'h4043:
            begin
                PeripheralSelect = `ROSOC_V6_UART1_SEL;
                PeripheralValid = !Write;
            end

            16'h4050,16'h4051,16'h4052,16'h4053,
            16'h4054,16'h4055,16'h4056,16'h4057:
                PeripheralSelect = `ROSOC_V6_PWM_SEL;

            16'h4060,16'h4066,16'h4067,16'h4068:
                PeripheralSelect = `ROSOC_V6_ADCCIC_SEL;

            16'h4061,16'h4062,16'h4063,16'h4064,
            16'h4065,16'h4069,16'h406A:
            begin
                PeripheralSelect = `ROSOC_V6_ADCCIC_SEL;
                PeripheralValid = !Write;
            end

            16'h4070,16'h4072:
                PeripheralSelect = `ROSOC_V6_SPI0_SEL;

            16'h4071,16'h4073:
            begin
                PeripheralSelect = `ROSOC_V6_SPI0_SEL;
                PeripheralValid = !Write;
            end

            16'h4080,16'h4082,16'h4083,16'h4084,16'h4085:
                PeripheralSelect = `ROSOC_V6_MAC_SEL;

            16'h4081,16'h4086:
            begin
                PeripheralSelect = `ROSOC_V6_MAC_SEL;
                PeripheralValid = !Write;
            end

            // I2C master: banco independiente, sin reservar GPIO.
            16'h4090,16'h4092,16'h4094,16'h4095,16'h4096,16'h4097:
                PeripheralSelect = `ROSOC_V7_I2C_SEL;

            16'h4091,16'h4093:
            begin
                PeripheralSelect = `ROSOC_V7_I2C_SEL;
                PeripheralValid = !Write;
            end

            default:
            begin
                PeripheralValid = 1'b0;
                PeripheralSelect = `ROSOC_V6_SYSTEM_SEL;
            end
        endcase
    end

endmodule
