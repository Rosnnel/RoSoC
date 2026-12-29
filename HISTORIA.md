# Evolución de RoSoC hasta la versión 7, revisión 03

El desarrollo de RoSCore se inició en agosto de 2025. La primera descripción RV32I que se conserva corresponde a febrero de 2026. Para seguir la evolución del sistema se tomaron como referencia las revisiones en las que se puede identificar el circuito utilizado y se separaron los cambios en el procesador de aquellos realizados en la interconexión y en los periféricos.

Cada enlace abre la descripción correspondiente a la etapa indicada. En las primeras revisiones se conservan fuentes parciales. Las instrucciones de compilación y los resultados de las pruebas corresponden a la [edición configurable](README.md).

| Fecha de la copia | Etapa | Archivos RTL | Referencia anterior |
|---|---|---:|---|
| 2026-02-23 | [BasicRV32I](https://github.com/Rosnnel/RoSoC/tree/historia/basic) | 14 | — |
| 2026-04-10 | [MMIO RV32I](https://github.com/Rosnnel/RoSoC/tree/historia/mmio) | 16 | [basic](https://github.com/Rosnnel/RoSoC/tree/historia/basic) |
| 2026-04-29 | [RoSCore V1 · RoSoC V1](https://github.com/Rosnnel/RoSoC/tree/historia/v1) | 17 | [mmio](https://github.com/Rosnnel/RoSoC/tree/historia/mmio) |
| 2026-05-20 | [RoSCore V2 · RoSoC V2](https://github.com/Rosnnel/RoSoC/tree/historia/v2) | 39 | [v1](https://github.com/Rosnnel/RoSoC/tree/historia/v1) |
| 2026-06-04 | [RoSoC V3](https://github.com/Rosnnel/RoSoC/tree/historia/v3) | 40 | [v2](https://github.com/Rosnnel/RoSoC/tree/historia/v2) |
| 2026-08-06 | [RoSoC V1 DSP · RosV32I DSP](https://github.com/Rosnnel/RoSoC/tree/historia/v1-dsp) | 27 | [v1](https://github.com/Rosnnel/RoSoC/tree/historia/v1) |
| 2026-08-22 | [ROSSoC RV32I DSP](https://github.com/Rosnnel/RoSoC/tree/historia/dsp) | 40 | [v1-dsp](https://github.com/Rosnnel/RoSoC/tree/historia/v1-dsp) |
| 2026-08-29 | [RoSoC V4](https://github.com/Rosnnel/RoSoC/tree/historia/v4) | 53 | [dsp](https://github.com/Rosnnel/RoSoC/tree/historia/dsp) |
| 2026-09-11 | [RoSCore RV32I Pipelined](https://github.com/Rosnnel/RoSoC/tree/historia/pipe) | 10 | [v4](https://github.com/Rosnnel/RoSoC/tree/historia/v4) |
| 2026-09-12 | [RoSoC V5](https://github.com/Rosnnel/RoSoC/tree/historia/v5) | 53 | [pipe](https://github.com/Rosnnel/RoSoC/tree/historia/pipe) |
| 2026-09-24 | [RoSoC V6](https://github.com/Rosnnel/RoSoC/tree/historia/v6) | 53 | [v5](https://github.com/Rosnnel/RoSoC/tree/historia/v5) |
| 2026-09-26 | [V7 00 · RV32I escalar](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00) | 53 | [v6](https://github.com/Rosnnel/RoSoC/tree/historia/v6) |
| 2026-10-01 | [V7 00A · Doble emisión](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00A) | 56 | [v7-00](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00) |
| 2026-10-06 | [V7 00B · Cola de escrituras](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00B) | 57 | [v7-00A](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00A) |
| 2026-10-12 | [V7 00C · Forwarding corregido](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00C) | 57 | [v7-00B](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00B) |
| 2026-10-17 | [V7 01 · Primer RV32IM](https://github.com/Rosnnel/RoSoC/tree/historia/v7-01-inicial) | 60 | [v7-00C](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00C) |
| 2026-11-02 | [V7 01 · RV32IM consolidado](https://github.com/Rosnnel/RoSoC/tree/historia/v7-01) | 61 | [v7-01-inicial](https://github.com/Rosnnel/RoSoC/tree/historia/v7-01-inicial) |
| 2026-11-10 | [V7 02 · Zba](https://github.com/Rosnnel/RoSoC/tree/historia/v7-02) | 62 | [v7-01](https://github.com/Rosnnel/RoSoC/tree/historia/v7-01) |
| 2026-11-11 | [V7 · Base configurable](https://github.com/Rosnnel/RoSoC/tree/historia/v7-dse) | 62 | [v7-02](https://github.com/Rosnnel/RoSoC/tree/historia/v7-02) |
| 2026-11-11 | [V7 03 · Zbb](https://github.com/Rosnnel/RoSoC/tree/historia/v7-03) | 64 | [v7-dse](https://github.com/Rosnnel/RoSoC/tree/historia/v7-dse) |

## Lectura del historial

Al comparar las etapas V1 y V1 DSP se debe tener en cuenta que el desarrollo del filtro se realizó como una variante de la primera integración. De forma similar, para incorporar la extensión M se tomó como referencia la revisión 00C. En la tabla se identifican las copias conservadas que permiten hacer estas comparaciones. Las revisiones intermedias incompletas se omitieron.

La etiqueta de cada etapa reúne los archivos correspondientes al finalizar la importación de sus módulos. Para observar la incorporación de la unidad de multiplicación y división y, posteriormente, la de las instrucciones de manipulación de bits, se pueden comparar las siguientes descripciones.

```sh
git diff --stat historia/v7-00C historia/v7-01 -- rtl/Core
git diff --stat historia/v7-02 historia/v7-03 -- rtl/Core
git log --format="%as | %cs | %s" -- rtl
```

Los commits identificados con [Archivo] reconstruyen cambios de las fuentes conservadas. La fecha de autor indica la referencia del archivo o del paquete de la etapa y la fecha de integración identifica cuándo se incorporó a Git. Las referencias históricas y sus README se organizaron durante la importación. Los cambios de documentación actuales tienen su fecha de edición.

Para comparar las fuentes en sistemas que distinguen las mayúsculas se unificó el nombre de la carpeta Core. Se actualizaron los avisos de licencia en esta edición y se conservaron las atribuciones. Las fechas de los archivos no permiten determinar cuántas sesiones de trabajo se realizaron ni la fecha exacta en que se escribió cada línea.

[Serie correspondiente de RoSCore](https://github.com/Rosnnel/RoSCore/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE)
