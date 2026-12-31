# RoSoC V1 · Interfaz del puerto digital y del temporizador

RoSoC V1 es la primera versión numerada del sistema de interconexión desarrollado para [RoSCore](https://github.com/Rosnnel/RoSCore). Este ejemplo reúne el puerto digital de 16 bits y el temporizador de la versión de abril de 2026. Permite estudiar la interfaz que utiliza cada periférico para recibir una solicitud de lectura o escritura y entregar la respuesta.

Para observar por separado el comportamiento de las dos unidades, el [banco de pruebas](sim/DemoTB.sv) genera las solicitudes que en el sistema completo realiza el procesador. La figura muestra la conexión del banco con los registros de cada periférico y con los pines del puerto digital.

```mermaid
flowchart LR
    S["Solicitudes de prueba"] --> G["GPIO · dirección y datos"]
    S --> T["Temporizador · control, valor y límite"]
    G <--> P["16 pines"]
    G --> V["Comprobación de datos y respuesta"]
    T --> V
```

## Selección del periférico y del registro

El banco selecciona la unidad que debe responder e indica la dirección del registro al que se desea acceder. En una escritura, además de la dirección, suministra el dato que se va a almacenar. En una lectura compara el dato recibido con el valor esperado.

Las direcciones de la tabla se expresan en hexadecimal y corresponden a la interfaz local de V1. El [mapa de memoria de la versión 7](../../README.md) utiliza una distribución diferente.

| Módulo | Direcciones de V1 | Comprobación |
|---|---|---|
| [GPIO](rtl/GPIOModule.v) | `0409` dirección, `040A` datos | Los ocho pines altos reciben A5 y los bajos entregan 3C. La lectura conjunta devuelve A53C. |
| [Temporizador](rtl/TimerModule.v) | `040C` control, `040D` valor, `0410` límite | El contador se detiene en siete, se deshabilita y acepta una escritura de cero. |

Al escribir `0x00FF` en el registro de dirección del puerto se configuran los ocho pines menos significativos como salidas. En ellos se presenta el valor `0x3C` que se escribió en el registro de datos. En los otros ocho pines el banco aplica externamente `0xA5`. Al leer el puerto se obtiene `0xA53C`, de manera que en una misma lectura se pueden identificar el valor aplicado desde el exterior y el que se escribió en el periférico.

En el temporizador se programa un límite de siete y se habilita la cuenta. Antes de leer el valor del contador se dejan transcurrir diez ciclos de reloj. La lectura permite comprobar que, una vez alcanzado el límite, el contador conserva el valor siete. Por último se deshabilita la cuenta y se verifica que se pueda escribir y leer nuevamente el valor cero.

## Simulación

Al ejecutar `make test` desde esta carpeta con Make e Icarus Verilog se comprueban los datos y el instante en el que responde cada módulo. La solicitud se mantiene durante un ciclo. En el siguiente se verifica que únicamente responda la unidad seleccionada. Al finalizar se debe obtener `PASS RoSoC V1 GPIO=A53C timer=7`.

[Historia de RoSoC](../../HISTORIA.md)

Diseño de Rosnnel Moncada. [Licencia de estudio individual](../../LICENSE). La docencia institucional que requiera autorización tiene licencia de pago. El uso comercial se negocia aparte.
