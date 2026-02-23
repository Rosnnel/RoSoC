module RAMmem(clk,WriteSignal,MemWRAligned,word_addr,ram_q);
    input clk,WriteSignal;
    input [31:0] MemWRAligned;
    input [11:0] word_addr;
    output reg [31:0] ram_q;

    reg [31:0] DataMemory [0:1023]; //16KB Data Memory
/*
    initial 
    begin
        $readmemh("memory.mem", DataMemory);
    end
*/

    always @(posedge clk) 
    begin
		if (WriteSignal)
			DataMemory[word_addr] <= MemWRAligned;   // SOLO palabra completa	
    end
	 
	 always@(posedge clk)
		ram_q <= DataMemory[word_addr];      // SOLO palabra completa 
	 
endmodule