module TOP(clk,reset,Display0,Display1,Display2,Display3, LED);

    input clk,reset;
	 output reg LED;
    output reg[6:0] Display0,Display1,Display2,Display3;
    wire [31:0] RA0;
	 
	 
    BasicRV32I BasicRV32I(.clk(clk),.reset(reset),.RA0(RA0));

    always @(*) 
	 begin
				Display0 = hex7seg(RA0[3:0]);
				Display1 = hex7seg(RA0[7:4]);
				Display2 = hex7seg(RA0[11:8]);
				Display3 = hex7seg(RA0[15:12]);
    end

    // HEX → 7 segmentos (activo en bajo)
    function [6:0] hex7seg;
        input [3:0] hex;
        begin
            case (hex)
                4'h0: hex7seg = 7'b1000000;
                4'h1: hex7seg = 7'b1111001;
                4'h2: hex7seg = 7'b0100100;
                4'h3: hex7seg = 7'b0110000;
                4'h4: hex7seg = 7'b0011001;
                4'h5: hex7seg = 7'b0010010;
                4'h6: hex7seg = 7'b0000010;
                4'h7: hex7seg = 7'b1111000;
                4'h8: hex7seg = 7'b0000000;
                4'h9: hex7seg = 7'b0010000;
                4'hA: hex7seg = 7'b0001000;
                4'hB: hex7seg = 7'b0000011;
                4'hC: hex7seg = 7'b1000110;
                4'hD: hex7seg = 7'b0100001;
                4'hE: hex7seg = 7'b0000110;
                4'hF: hex7seg = 7'b0001110;
                default: hex7seg = 7'b1111111;
            endcase
        end
    endfunction
endmodule
