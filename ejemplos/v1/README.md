# RoSoC · Laboratorio de periféricos de la primera generación

El primer RoSoC numerado integró el núcleo [RoSCore](https://github.com/Rosnnel/RoSCore) con dispositivos de entrada y salida. Esta edición pública aísla el **GPIO de 16 bits y el temporizador de V1**, de abril de 2026. Un banco sustituye al solicitante del bus y permite observar el protocolo de los periféricos sin herramientas de fabricante.

```mermaid
flowchart LR
    S["Solicitudes de prueba"] --> G["GPIO · dirección y datos"]
    S --> T["Temporizador · control, valor y límite"]
    G <--> P["16 pines"]
    G --> V["Comprobación de datos y respuesta"]
    T --> V
```

## Reproducir el experimento

Desde esta carpeta, con Make e Icarus Verilog, ejecuta `make test`. La simulación termina con `PASS RoSoC V1 GPIO=A53C timer=7`.

| Módulo | Direcciones de V1 | Comprobación |
|---|---|---|
| [GPIO](rtl/GPIOModule.v) | `0409` dirección, `040A` datos | Los ocho pines altos reciben A5 y los bajos entregan 3C. La lectura conjunta devuelve A53C. |
| [Temporizador](rtl/TimerModule.v) | `040C` control, `040D` valor, `0410` límite | El contador se detiene en siete, se deshabilita y acepta una escritura de cero. |

Las direcciones están en hexadecimal y corresponden a la interfaz local del periférico. El [banco](sim/DemoTB.sv) conserva las direcciones configuradas en la integración original. Aplica la petición durante un ciclo, distingue lectura y escritura y comprueba qué periférico entrega la respuesta.

El alcance de esta edición es la prueba aislada de dos módulos históricos. La integración de desarrollo permanece privada.

Diseño de Rosnnel Moncada. [Licencia de estudio individual](../../LICENSE). La docencia institucional que requiera autorización tiene licencia de pago. El uso comercial se negocia aparte.
