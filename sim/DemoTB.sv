`timescale 1ns / 1ps
// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
module DemoTB;
    reg clk = 0, reset = 1, wr = 0, gpio_req = 0, timer_req = 0;
    reg [15:0] addr = 0;
    reg [31:0] data = 0;
    wire [31:0] gpio_read, timer_read;
    wire [15:0] pins;
    wire gpio_ready, timer_ready;
    assign pins[15:8] = 8'ha5;
    always #5 clk = ~clk;
    GPIOModule gpio(clk,reset,gpio_ready,addr,data,gpio_read,gpio_req,wr,pins);
    TimerModule #(.CONTROLADDR(16'h040c),.VALUEADDR(16'h040d),.LIMITADDR(16'h0410))
        timer(clk,reset,timer_ready,addr,data,timer_read,timer_req,wr);

    task request;
        input to_timer, write_en;
        input [15:0] address;
        input [31:0] value;
        begin
            addr = address;
            data = value;
            wr = write_en;
            timer_req = to_timer;
            gpio_req = !to_timer;
            @(negedge clk);
            if(gpio_ready !== 0 || timer_ready !== 0) $fatal(1,"early response");
            timer_req = 0;
            gpio_req = 0;
            @(negedge clk);
            if(timer_ready !== to_timer || gpio_ready !== !to_timer) $fatal(1,"ready");
            if(!wr && (to_timer ? timer_read : gpio_read) !== value)
                $fatal(1,"read addr=%h got=%h",addr,to_timer ? timer_read : gpio_read);
            @(negedge clk);
        end
    endtask

    initial
    begin
        repeat(2) @(negedge clk);
        reset = 0;
        request(0,1,16'h0409,16'h00ff);
        request(0,1,16'h040a,16'h003c);
        if(pins !== 16'ha53c) $fatal(1,"GPIO");
        request(0,0,16'h040a,16'ha53c);
        request(1,1,16'h0410,7);
        request(1,1,16'h040c,1);
        repeat(10) @(negedge clk);
        request(1,0,16'h040d,7);
        request(1,1,16'h040c,0);
        request(1,1,16'h040d,0);
        request(1,0,16'h040d,0);
        $display("PASS RoSoC V1 GPIO=A53C timer=7");
        $finish;
    end
endmodule
