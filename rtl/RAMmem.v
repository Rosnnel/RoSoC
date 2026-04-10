module RAMmem(clk,WriteSignal,WriteMem,word_addr,MemRdData);
    input clk,WriteSignal;
    input [31:0] WriteMem;
    input [11:0] word_addr;
    output reg [31:0] MemRdData;

    reg [31:0] DataMemory [0:1023]; 

    always @(posedge clk) 
    begin
		if (WriteSignal)
			DataMemory[word_addr] <= WriteMem;   // SOLO palabra completa	
    end
	 
	 always@(posedge clk)
		MemRdData <= DataMemory[word_addr];      // SOLO palabra completa 
	 
endmodule