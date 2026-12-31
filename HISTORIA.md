# Evolución de RoSoC hasta la versión 7, revisión 03

Para que un programa pueda modificar el estado de una salida se requiere que el procesador ejecute la instrucción de escritura y que el dato llegue al circuito que controla el pin. El procesador, las memorias y los periféricos se interconectan para realizar este tipo de operaciones. Al implementarlos en un mismo circuito integrado se obtiene un sistema en un chip o SoC.

El desarrollo del procesador RoSCore se inició en agosto de 2025 y la primera descripción que se conserva corresponde a febrero de 2026. En las copias de abril se puede seguir la incorporación de los accesos a los periféricos mediante direcciones de memoria y la primera versión numerada de RoSoC. El [ejemplo de V1](ejemplos/v1/README.md) permite comprobar cómo respondían el puerto digital y el temporizador a estos accesos.

La tabla relaciona cada copia con la que se tomó como referencia para estudiar los cambios. La cantidad de archivos RTL comprende las descripciones disponibles para el sistema en cada etapa. En algunas de las primeras versiones solo se conservan fuentes parciales. Las pruebas descritas en la [edición configurable](README.md) corresponden a la revisión 03 de V7.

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

Un cambio en el sistema puede conservar las instrucciones que ejecuta el procesador y modificar la forma en que se atiende una solicitud de memoria. Por ejemplo, al comparar las revisiones 00A y 00B de V7 se observa la incorporación de una cola que conserva las escrituras pendientes en la memoria de datos.

En la tabla se pueden identificar también los desarrollos que se realizaron a partir de una versión anterior. Para incorporar el filtro de la variante de procesamiento digital de señales (V1 DSP) se partió de V1. Para incorporar la unidad de multiplicación y división de la revisión 01 de V7 se tomó como referencia la revisión 00C.

La primera comparación que se presenta a continuación permite observar los cambios en el controlador del bus de datos. En las dos siguientes se comparan únicamente los archivos del procesador para identificar las modificaciones realizadas en las unidades aritméticas y de manipulación de bits.

```sh
git diff --stat historia/v7-00A historia/v7-00B -- rtl/Bus
git diff --stat historia/v7-00C historia/v7-01 -- rtl/Core
git diff --stat historia/v7-02 historia/v7-03 -- rtl/Core
git log --format="%as | %cs | %s" -- rtl
```

El último comando permite consultar las dos fechas asociadas a cada cambio. Los commits identificados con `[Archivo]` reconstruyen cambios de las fuentes conservadas. La fecha de autor indica la referencia del archivo o del paquete de la etapa y la fecha de integración identifica cuándo se incorporó a Git. Las referencias históricas y sus README se organizaron durante la importación. La documentación actual conserva su fecha de edición. Las revisiones intermedias incompletas se omitieron de la comparación.

Para comparar las fuentes en sistemas que distinguen las mayúsculas se unificó el nombre de la carpeta Core. Se actualizaron los avisos de licencia en esta edición y se conservaron las atribuciones. Las fechas de los archivos no permiten determinar cuántas sesiones de trabajo se realizaron ni la fecha exacta en que se escribió cada línea.

[Serie correspondiente de RoSCore](https://github.com/Rosnnel/RoSCore/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE)
