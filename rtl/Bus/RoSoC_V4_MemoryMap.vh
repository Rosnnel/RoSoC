`ifndef ROSOC_V4_MEMORY_MAP_VH
`define ROSOC_V4_MEMORY_MAP_VH

/*
 * The core uses byte addresses. APB keeps the original RoSoC convention of
 * carrying a 16-bit word address, therefore each byte base is four times its
 * APB word base.
 *
 * Software-visible byte map
 * -------------------------
 * 0000-0FFF  Data RAM
 *
 * 1000 SYSTEM_ID       RO   52535634h ("RSV4")
 * 1004 SYSTEM_VERSION  RO   major/minor
 * 1008 SYSTEM_FEATURES RO   implemented hardware bitmap
 * 100C CYCLE_COUNT     RO
 * 1010 TRAP_CAUSE      RO
 * 1014 TRAP_PC         RO
 * 1018 TRAP_VALUE      RO
 *
 * 1040 GPIO_DIRECTION  RW   one bit per pin, 1=output
 * 1044 GPIO_DATA       RW   output latch/input readback
 *
 * 1080 TIMER1_CONTROL  RW   bit 0=enable
 * 1084 TIMER1_VALUE    RW
 * 1088 TIMER1_LIMIT    RW
 * 108C TIMER2_CONTROL  RW   bit 0=enable
 * 1090 TIMER2_VALUE    RW
 * 1094 TIMER2_LIMIT    RW
 *
 * 10C0 UART0_CONTROL   RW   [2:0]=baud, [4:3]=parity
 * 10C4 UART0_STATUS    RO   [0]=TX busy, [1]=RX busy, [2]=RX valid
 * 10C8 UART0_TXDATA    RW
 * 10CC UART0_RXDATA    RO
 * 1100-110C                   UART1, same register order
 *
 * 1140 PWM_CONTROL     RW   bit 0=enable
 * 1144 PWM_PRESCALER   RW
 * 1148-115C                   PWM0..PWM5 duty cycles
 *
 * 1180 ADC_CONTROL     RW   [0]=start command, [3:1]=channel,
 *                            [4]=automatic sampling, [5]=select filtered,
 *                            [6]=CIC enable, [7]=clear CIC command,
 *                            [8]=center straight-binary ADC data before CIC
 * 1184 ADC_STATUS      RO   [0]=busy, [1]=raw valid, [2]=filter valid,
 *                            [3]=auto, [4]=filter selected, [5]=CIC enable,
 *                            [6]=ready, [7]=decimation pulse,
 *                            [8]=input centering enabled
 * 1188 ADC_OUTPUT      RO   raw or filtered, selected by ADC_CONTROL[5]
 * 118C ADC_RAW         RO
 * 1190 CIC_RESULT_LOW  RO
 * 1194 CIC_RESULT_HIGH RO
 * 1198 ADC_SCLK_DIV    RW   system clocks per SCLK half-period
 * 119C ADC_SAMPLE_PER  RW   system clocks between automatic requests
 * 11A0 CIC_RATE        RW   runtime decimation, clamped to 1..256
 * 11A4 ADC_SAMPLE_CNT  RO
 * 11A8 CIC_OUTPUT_CNT  RO
 *
 * 11C0 SPI_CONTROL     RW   [0]=CPOL, [1]=CPHA
 * 11C4 SPI_STATUS      RO   [0]=TX busy, [1]=RX busy
 * 11C8 SPI_TXDATA      RW
 * 11CC SPI_RXDATA      RO
 *
 * 1200 MAC_CONTROL     RW   [0]=start, [1]=clear, [2]=accumulate,
 *                            [3]=signed operands
 * 1204 MAC_STATUS      RO   [0]=busy, [1]=done
 * 1208 MAC_OPERAND_A   RW
 * 120C MAC_OPERAND_B   RW
 * 1210 MAC_RESULT_LOW  RW
 * 1214 MAC_RESULT_HIGH RW
 * 1218 MAC_OP_COUNT    RO
 */
`define ROSOC_V4_DATA_BASE         32'h0000_0000
`define ROSOC_V4_DATA_SIZE         32'h0000_1000

`define ROSOC_V4_SYSTEM_BASE       32'h0000_1000
`define ROSOC_V4_GPIO_BASE         32'h0000_1040
`define ROSOC_V4_TIMER_BASE        32'h0000_1080
`define ROSOC_V4_UART0_BASE        32'h0000_10C0
`define ROSOC_V4_UART1_BASE        32'h0000_1100
`define ROSOC_V4_PWM_BASE          32'h0000_1140
`define ROSOC_V4_ADCCIC_BASE       32'h0000_1180
`define ROSOC_V4_SPI0_BASE         32'h0000_11C0
`define ROSOC_V4_MAC_BASE          32'h0000_1200

`define ROSOC_V4_SYSTEM_WORD_BASE  16'h0400
`define ROSOC_V4_GPIO_WORD_BASE    16'h0410
`define ROSOC_V4_TIMER_WORD_BASE   16'h0420
`define ROSOC_V4_UART0_WORD_BASE   16'h0430
`define ROSOC_V4_UART1_WORD_BASE   16'h0440
`define ROSOC_V4_PWM_WORD_BASE     16'h0450
`define ROSOC_V4_ADCCIC_WORD_BASE  16'h0460
`define ROSOC_V4_SPI0_WORD_BASE    16'h0470
`define ROSOC_V4_MAC_WORD_BASE     16'h0480

`define ROSOC_V4_SLAVES            9
`define ROSOC_V4_SYSTEM_SEL        4'd0
`define ROSOC_V4_GPIO_SEL          4'd1
`define ROSOC_V4_TIMER_SEL         4'd2
`define ROSOC_V4_UART0_SEL         4'd3
`define ROSOC_V4_UART1_SEL         4'd4
`define ROSOC_V4_PWM_SEL           4'd5
`define ROSOC_V4_ADCCIC_SEL        4'd6
`define ROSOC_V4_SPI0_SEL          4'd7
`define ROSOC_V4_MAC_SEL           4'd8

`endif
