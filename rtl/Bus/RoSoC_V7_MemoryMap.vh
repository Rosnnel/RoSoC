`ifndef ROSOC_V7_MEMORY_MAP_VH
`define ROSOC_V7_MEMORY_MAP_VH

/*
 * The core uses byte addresses. APB keeps the original RoSoC convention of
 * carrying a 16-bit word address, therefore each byte base is four times its
 * APB word base.
 *
 * Software-visible byte map
 * -------------------------
 * 00000000-00007FFF  Data RAM (32 KiB)
 * 00000000-00003FFF  reserved for possible shared/binary data
 * 00004000-00007BFF  C data, rodata, bss and heap
 * 00007C00-00007CFF  benchmark result mailbox
 * 00007D00-00007FFF  downward-growing stack
 *
 * 10000 SYSTEM_ID        RO   52535637h ("RSV7")
 * 10004 SYSTEM_VERSION   RO   major/minor
 * 10008 SYSTEM_FEATURES  RO   implemented hardware bitmap
 * 1000C CYCLE_COUNT_LOW  RO
 * 10010 CYCLE_COUNT_HIGH RO
 * 10014 INSTRET_LOW      RO
 * 10018 INSTRET_HIGH     RO
 * 1001C TRAP_CAUSE       RO
 * 10020 TRAP_PC          RO
 * 10024 TRAP_VALUE       RO
 * 10028 ISSUE_CONTROL    RW   bit 0 enables lane 1; reset defaults to 1
 *
 * 10040 GPIO_DIRECTION  RW   one bit per pin, 1=output
 * 10044 GPIO_DATA       RW   output latch/input readback
 *
 * 10080 TIMER1_CONTROL  RW   bit 0=enable
 * 10084 TIMER1_VALUE    RW
 * 10088 TIMER1_LIMIT    RW
 * 1008C TIMER2_CONTROL  RW   bit 0=enable
 * 10090 TIMER2_VALUE    RW
 * 10094 TIMER2_LIMIT    RW
 *
 * 100C0 UART0_CONTROL   RW   [2:0]=baud, [4:3]=parity
 * 100C4 UART0_STATUS    RO   [0]=TX busy, [1]=RX busy, [2]=RX valid
 * 100C8 UART0_TXDATA    RW
 * 100CC UART0_RXDATA    RO
 * 10100-1010C                 UART1, same register order
 *
 * 10140 PWM_CONTROL     RW   bit 0=enable
 * 10144 PWM_PRESCALER   RW
 * 10148-1015C                 PWM0..PWM5 duty cycles
 *
 * 10180 ADC_CONTROL     RW   [0]=start command, [3:1]=channel,
 *                            [4]=automatic sampling, [5]=select filtered,
 *                            [6]=CIC enable, [7]=clear CIC command,
 *                            [8]=center straight-binary ADC data before CIC
 * 10184 ADC_STATUS      RO   [0]=busy, [1]=raw valid, [2]=filter valid,
 *                            [3]=auto, [4]=filter selected, [5]=CIC enable,
 *                            [6]=ready, [7]=decimation pulse,
 *                            [8]=input centering enabled
 * 10188 ADC_OUTPUT      RO   raw or filtered, selected by ADC_CONTROL[5]
 * 1018C ADC_RAW         RO
 * 10190 CIC_RESULT_LOW  RO
 * 10194 CIC_RESULT_HIGH RO
 * 10198 ADC_SCLK_DIV    RW   system clocks per SCLK half-period
 * 1019C ADC_SAMPLE_PER  RW   system clocks between automatic requests
 * 101A0 CIC_RATE        RW   runtime decimation, clamped to 1..256
 * 101A4 ADC_SAMPLE_CNT  RO
 * 101A8 CIC_OUTPUT_CNT  RO
 *
 * 101C0 SPI_CONTROL     RW   [0]=CPOL, [1]=CPHA
 * 101C4 SPI_STATUS      RO   [0]=TX busy, [1]=RX busy
 * 101C8 SPI_TXDATA      RW
 * 101CC SPI_RXDATA      RO
 *
 * 10200 MAC_CONTROL     RW   [0]=start, [1]=clear, [2]=accumulate,
 *                            [3]=signed operands
 * 10204 MAC_STATUS      RO   [0]=busy, [1]=done
 * 10208 MAC_OPERAND_A   RW
 * 1020C MAC_OPERAND_B   RW
 * 10210 MAC_RESULT_LOW  RW
 * 10214 MAC_RESULT_HIGH RW
 * 10218 MAC_OP_COUNT    RO
 *
 * 10240 I2C_CONTROL     RW   [0]=enable, [1]=Fast-mode
 * 10244 I2C_STATUS      RO   busy/done, byte and bus diagnostics
 * 10248 I2C_TXDATA      RW   low byte
 * 1024C I2C_RXDATA      RO   low byte, no read side effect
 * 10250 I2C_COMMAND     W/R0 command pulse, reads zero
 * 10254 I2C_LOW_COUNT   RW   clocks, effective value after minimum clamp
 * 10258 I2C_HIGH_COUNT  RW   clocks, effective value after minimum clamp
 * 1025C I2C_TIMEOUT     RW   clocks per blocked wait, zero disables
 */
`define ROSOC_V6_DATA_BASE         32'h0000_0000
`define ROSOC_V6_DATA_SIZE         32'h0000_8000

`define ROSOC_V6_SYSTEM_BASE       32'h0001_0000
`define ROSOC_V6_GPIO_BASE         32'h0001_0040
`define ROSOC_V6_TIMER_BASE        32'h0001_0080
`define ROSOC_V6_UART0_BASE        32'h0001_00C0
`define ROSOC_V6_UART1_BASE        32'h0001_0100
`define ROSOC_V6_PWM_BASE          32'h0001_0140
`define ROSOC_V6_ADCCIC_BASE       32'h0001_0180
`define ROSOC_V6_SPI0_BASE         32'h0001_01C0
`define ROSOC_V6_MAC_BASE          32'h0001_0200

`define ROSOC_V6_SYSTEM_WORD_BASE  16'h4000
`define ROSOC_V6_GPIO_WORD_BASE    16'h4010
`define ROSOC_V6_TIMER_WORD_BASE   16'h4020
`define ROSOC_V6_UART0_WORD_BASE   16'h4030
`define ROSOC_V6_UART1_WORD_BASE   16'h4040
`define ROSOC_V6_PWM_WORD_BASE     16'h4050
`define ROSOC_V6_ADCCIC_WORD_BASE  16'h4060
`define ROSOC_V6_SPI0_WORD_BASE    16'h4070
`define ROSOC_V6_MAC_WORD_BASE     16'h4080

`define ROSOC_V7_I2C_BASE          32'h0001_0240
`define ROSOC_V7_I2C_WORD_BASE     16'h4090
`define ROSOC_V7_I2C_SEL           4'd9
`define ROSOC_V7_SLAVES            10
`define ROSOC_V6_SLAVES            `ROSOC_V7_SLAVES
`define ROSOC_V6_SYSTEM_SEL        4'd0
`define ROSOC_V6_GPIO_SEL          4'd1
`define ROSOC_V6_TIMER_SEL         4'd2
`define ROSOC_V6_UART0_SEL         4'd3
`define ROSOC_V6_UART1_SEL         4'd4
`define ROSOC_V6_PWM_SEL           4'd5
`define ROSOC_V6_ADCCIC_SEL        4'd6
`define ROSOC_V6_SPI0_SEL          4'd7
`define ROSOC_V6_MAC_SEL           4'd8

`endif
