//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`timescale 1ns / 1ps

// Diseno y desarrollo docente: Eng. Rosnnel Moncada.
// Uso academico con atribucion: conservar este reconocimiento.
// Si se modifica, identificar los cambios y su responsable.
module BitManipUnit #(parameter Width=32)
(OperandIndex,OperandBase,ShiftSelect,Result);

    input [Width-1:0] OperandIndex,OperandBase;
    input [1:0] ShiftSelect;

    output [Width-1:0] Result;

    reg [Width-1:0] ScaledIndex;

    // Los desplazamientos constantes son cableado. Las tres operaciones
    // comparten una sola suma de ancho XLEN, separada de ADD de la LSU.
    always@(*)
    begin
        case(ShiftSelect)
            2'b00: ScaledIndex=OperandIndex << 1;
            2'b01: ScaledIndex=OperandIndex << 2;
            2'b10: ScaledIndex=OperandIndex << 3;
            default: ScaledIndex={Width{1'b0}};
        endcase
    end

    assign Result=OperandBase+ScaledIndex;

endmodule
