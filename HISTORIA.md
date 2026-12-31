# Evolución de RoSoC hasta la versión 7, revisión 03

[RoSoC V7.03](README.md) integra el procesador RoSCore con las memorias y los periféricos. Las dieciséis configuraciones del procesador comparten el mismo [mapa de memoria](rtl/Bus/RoSoC_V7_MemoryMap.vh) para el puerto digital, los temporizadores, los módulos PWM, UART, SPI e I²C, la interfaz del conversor con filtro CIC y la unidad MAC.

En la revisión 7.03 se pueden habilitar las extensiones M, Zba y Zbb del procesador. Para estudiar la interconexión de las unidades funcionales se pueden comparar por separado los archivos del núcleo, del bus y de los periféricos en cada copia.

## Revisiones de la más reciente a la más antigua

Las fechas corresponden a las copias conservadas. La última columna indica la referencia que se utilizó para comparar cada etapa. Algunas de las primeras descripciones son parciales.

| Fecha de la copia | Etapa | Archivos RTL | Referencia anterior |
|---|---|---:|---|
| 2026-11-11 | [V7 03 · Zbb](https://github.com/Rosnnel/RoSoC/tree/historia/v7-03) | 64 | [v7-dse](https://github.com/Rosnnel/RoSoC/tree/historia/v7-dse) |
| 2026-11-11 | [V7 · Base configurable](https://github.com/Rosnnel/RoSoC/tree/historia/v7-dse) | 62 | [v7-02](https://github.com/Rosnnel/RoSoC/tree/historia/v7-02) |
| 2026-11-10 | [V7 02 · Zba](https://github.com/Rosnnel/RoSoC/tree/historia/v7-02) | 62 | [v7-01](https://github.com/Rosnnel/RoSoC/tree/historia/v7-01) |
| 2026-11-02 | [V7 01 · RV32IM consolidado](https://github.com/Rosnnel/RoSoC/tree/historia/v7-01) | 61 | [v7-01-inicial](https://github.com/Rosnnel/RoSoC/tree/historia/v7-01-inicial) |
| 2026-10-17 | [V7 01 · Primer RV32IM](https://github.com/Rosnnel/RoSoC/tree/historia/v7-01-inicial) | 60 | [v7-00C](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00C) |
| 2026-10-12 | [V7 00C · Forwarding corregido](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00C) | 57 | [v7-00B](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00B) |
| 2026-10-06 | [V7 00B · Cola de escrituras](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00B) | 57 | [v7-00A](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00A) |
| 2026-10-01 | [V7 00A · Doble emisión](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00A) | 56 | [v7-00](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00) |
| 2026-09-26 | [V7 00 · RV32I escalar](https://github.com/Rosnnel/RoSoC/tree/historia/v7-00) | 53 | [v6](https://github.com/Rosnnel/RoSoC/tree/historia/v6) |
| 2026-09-24 | [RoSoC V6](https://github.com/Rosnnel/RoSoC/tree/historia/v6) | 53 | [v5](https://github.com/Rosnnel/RoSoC/tree/historia/v5) |
| 2026-09-12 | [RoSoC V5](https://github.com/Rosnnel/RoSoC/tree/historia/v5) | 53 | [pipe](https://github.com/Rosnnel/RoSoC/tree/historia/pipe) |
| 2026-09-11 | [RoSCore RV32I Pipelined](https://github.com/Rosnnel/RoSoC/tree/historia/pipe) | 10 | [v4](https://github.com/Rosnnel/RoSoC/tree/historia/v4) |
| 2026-08-29 | [RoSoC V4](https://github.com/Rosnnel/RoSoC/tree/historia/v4) | 53 | [dsp](https://github.com/Rosnnel/RoSoC/tree/historia/dsp) |
| 2026-08-22 | [ROSSoC RV32I DSP](https://github.com/Rosnnel/RoSoC/tree/historia/dsp) | 40 | [v1-dsp](https://github.com/Rosnnel/RoSoC/tree/historia/v1-dsp) |
| 2026-08-06 | [RoSoC V1 DSP · RosV32I DSP](https://github.com/Rosnnel/RoSoC/tree/historia/v1-dsp) | 27 | [v1](https://github.com/Rosnnel/RoSoC/tree/historia/v1) |
| 2026-06-04 | [RoSoC V3](https://github.com/Rosnnel/RoSoC/tree/historia/v3) | 40 | [v2](https://github.com/Rosnnel/RoSoC/tree/historia/v2) |
| 2026-05-20 | [RoSCore V2 · RoSoC V2](https://github.com/Rosnnel/RoSoC/tree/historia/v2) | 39 | [v1](https://github.com/Rosnnel/RoSoC/tree/historia/v1) |
| 2026-04-29 | [RoSCore V1 · RoSoC V1](https://github.com/Rosnnel/RoSoC/tree/historia/v1) | 17 | [mmio](https://github.com/Rosnnel/RoSoC/tree/historia/mmio) |
| 2026-04-10 | [MMIO RV32I](https://github.com/Rosnnel/RoSoC/tree/historia/mmio) | 16 | [basic](https://github.com/Rosnnel/RoSoC/tree/historia/basic) |
| 2026-02-23 | [BasicRV32I](https://github.com/Rosnnel/RoSoC/tree/historia/basic) | 14 | — |

## Cambios en la interconexión y en el procesador

Al pasar de la revisión 00A a la 00B de V7 se incorporó una cola de escrituras entre el procesador y la memoria de datos. Para estudiar esta modificación conviene comparar los archivos del bus. Por otra parte, para identificar los cambios realizados al incorporar la unidad de multiplicación y división se deben comparar las descripciones del núcleo en las revisiones 00C y 01.

Algunas variantes se desarrollaron a partir de una versión anterior. Es el caso de V1 DSP, para la cual se tomó como referencia la primera versión numerada al incorporar el filtro de procesamiento digital de señales.

El primer comando muestra los cambios realizados en la interfaz de memoria. Los dos siguientes permiten consultar por separado las modificaciones de las unidades funcionales del procesador.

```sh
git diff --stat historia/v7-00A historia/v7-00B -- rtl/Bus
git diff --stat historia/v7-00C historia/v7-01 -- rtl/Core
git diff --stat historia/v7-02 historia/v7-03 -- rtl/Core
git log --format="%as | %cs | %s" -- rtl
```

El último comando permite consultar las dos fechas asociadas a cada cambio.

## Origen de las primeras versiones

El desarrollo del núcleo se inició en agosto de 2025. Para estudiar el origen de la interconexión se incluyeron como antecedentes la copia de febrero de 2026 del primer RV32I y la de abril en la que se asignaron direcciones de memoria a los registros de los periféricos. De ese mismo mes se conserva la primera versión numerada de RoSoC. Su [puerto digital y su temporizador](ejemplos/v1/README.md) se pueden simular por separado.

Los commits identificados con `[Archivo]` reconstruyen cambios de las fuentes conservadas. La fecha de autor indica la referencia del archivo o del paquete de la etapa y la fecha de integración identifica cuándo se incorporó a Git. Las referencias históricas y sus README se organizaron durante la importación. La documentación actual conserva su fecha de edición. Las revisiones intermedias incompletas se omitieron de la comparación.

Para comparar las fuentes en sistemas que distinguen las mayúsculas se unificó el nombre de la carpeta Core. Se actualizaron los avisos de licencia en esta edición y se conservaron las atribuciones. Las fechas de los archivos no permiten determinar cuántas sesiones de trabajo se realizaron ni la fecha exacta en que se escribió cada línea.

[Serie correspondiente de RoSCore](https://github.com/Rosnnel/RoSCore/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE)
