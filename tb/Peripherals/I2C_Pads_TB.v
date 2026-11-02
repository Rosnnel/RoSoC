`timescale 1ns / 1ps
// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
module I2C_Pads_TB;
    reg clk=0;
    always #10 clk=~clk;
    tri SCL,SDA;
    RoSoC_V7_Embebido DUT(.clk(clk),.reset(1'b1),.UART0RX(1'b1),
        .UART1RX(1'b1),.DOUT(1'b0),.SPIMISO(1'b0),.I2CSCL(SCL),.I2CSDA(SDA));
    initial
    begin
        #100;
        force DUT.I2CSCLDriveLow=0;force DUT.I2CSDADriveLow=0;
        #1;if(SCL!==1'bz || SDA!==1'bz) $fatal(1,"released pads must be Z without pullups");
        force DUT.I2CSCLDriveLow=1;
        #1;if(SCL!==0 || SDA!==1'bz) $fatal(1,"SCL low and independent SDA Z");
        force DUT.I2CSCLDriveLow=0;force DUT.I2CSDADriveLow=1;
        #1;if(SCL!==1'bz || SDA!==0) $fatal(1,"SDA low and independent SCL Z");
        force DUT.I2CSCLDriveLow=1;
        #1;if(SCL!==0 || SDA!==0) $fatal(1,"both pads low");
        release DUT.I2CSCLDriveLow;release DUT.I2CSDADriveLow;
        $display("I2C_PADS_PASS four combinations 0/Z, never drives 1");
        $finish;
    end
endmodule
