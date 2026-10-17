//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`timescale 1ns / 1ps
module ProfileAddressDecodeTB;
    reg [31:0] Address;
    reg Write;
    wire MemorySelect,Valid;
    wire [3:0] Select;
    wire [15:0] WordAddress;
    integer Offset,Direction,Checks;
    AddressDecoder DUT
    (.Address(Address),.Write(Write),.MemorySelect(MemorySelect),
    .PeripheralValid(Valid),.PeripheralSelect(Select),.PeripheralAddress(WordAddress));
    initial
    begin
        Checks=0;
        for(Offset=0;Offset<64;Offset=Offset+1)
            for(Direction=0;Direction<2;Direction=Direction+1)
            begin
                Address=32'h10300+4*Offset; Write=Direction;
                #1;
                if(MemorySelect || Valid!==(Direction==0 || Offset==0) ||
                   Select!=0 || WordAddress!=16'h40c0+Offset)
                    $fatal(1,"FAIL: profile address/permission offset=%0d write=%b",Offset,Write);
                Checks=Checks+1;
            end
        Address=32'h102fc; Write=0; #1;
        if(Valid || MemorySelect) $fatal(1,"FAIL: lower boundary");
        Address=32'h10400; #1;
        if(Valid || MemorySelect) $fatal(1,"FAIL: upper boundary");
        Address=32'h10028; Write=1; #1;
        if(!Valid || Select!=0) $fatal(1,"FAIL: original issue control changed");
        Address=32'h10040; #1;
        if(!Valid || Select!=1) $fatal(1,"FAIL: original GPIO changed");
        Address=32'h7ffc; #1;
        if(!MemorySelect) $fatal(1,"FAIL: data RAM boundary changed");
        $display("PASS: ProfileAddressDecodeTB %0d profile permissions and original map bounds",Checks);
        $finish;
    end
endmodule
