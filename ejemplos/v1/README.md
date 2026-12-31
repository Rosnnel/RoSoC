# RoSoC · Puerto digital y temporizador de la primera versión

En un sistema que enciende un indicador durante un tiempo determinado se requieren dos operaciones. La primera consiste en modificar el estado de la salida a la cual se encuentra conectado el indicador. La segunda consiste en establecer cuánto tiempo ha transcurrido desde que se modificó la salida.

Estas operaciones se pueden realizar mediante dos circuitos auxiliares del procesador, denominados periféricos. Un puerto digital permite leer o modificar el estado de los pines y un temporizador permite contar los periodos de una señal de reloj. Al implementar el [procesador](https://github.com/Rosnnel/RoSCore), las memorias y los periféricos en un mismo circuito integrado se obtiene un sistema en un chip o SoC.

En la primera versión numerada de RoSoC, correspondiente a abril de 2026, el procesador accede a los registros de cada periférico mediante solicitudes de lectura y escritura. Para comprobar los dos circuitos por separado, el [banco de pruebas](sim/DemoTB.sv) genera estas solicitudes en lugar del procesador. En la figura se muestra qué información se intercambia con cada periférico.

```mermaid
flowchart LR
    S["Solicitudes de prueba"] --> G["GPIO · dirección y datos"]
    S --> T["Temporizador · control, valor y límite"]
    G <--> P["16 pines"]
    G --> V["Comprobación de datos y respuesta"]
    T --> V
```

## Lectura y escritura de los registros

En el puerto de 16 bits se configuran los ocho pines menos significativos como salidas y los ocho restantes como entradas. En las salidas se escribe `0x3C` y en las entradas el banco de pruebas aplica `0xA5`. Al leer el puerto se obtiene una sola palabra, `0xA53C`, en la cual se pueden identificar tanto el dato externo como el que se había escrito.

En el temporizador se escribe inicialmente el valor siete como límite de la cuenta y posteriormente se habilita el contador. Aunque se dejan transcurrir diez ciclos de reloj antes de solicitar la lectura, el valor leído es siete, debido a que el contador conserva su valor al alcanzar el límite programado. Finalmente se deshabilita el contador, se escribe cero y se comprueba nuevamente el valor almacenado.

Las direcciones de la tabla están expresadas en hexadecimal y corresponden a la interfaz local de los periféricos de V1. Para la versión actual se debe consultar el [mapa de memoria de RoSoC V7](../../README.md).

| Módulo | Direcciones de V1 | Comprobación |
|---|---|---|
| [GPIO](rtl/GPIOModule.v) | `0409` dirección, `040A` datos | Los ocho pines altos reciben A5 y los bajos entregan 3C. La lectura conjunta devuelve A53C. |
| [Temporizador](rtl/TimerModule.v) | `040C` control, `040D` valor, `0410` límite | El contador se detiene en siete, se deshabilita y acepta una escritura de cero. |

## Simulación de los periféricos

Con Make e Icarus Verilog instalados se ejecuta `make test` desde esta carpeta. En cada acceso el banco mantiene la solicitud durante un ciclo y verifica que la respuesta se reciba en el ciclo siguiente y provenga únicamente del periférico seleccionado. Una vez terminadas las comprobaciones se obtiene `PASS RoSoC V1 GPIO=A53C timer=7`.

Diseño de Rosnnel Moncada. [Licencia de estudio individual](../../LICENSE). La docencia institucional que requiera autorización tiene licencia de pago. El uso comercial se negocia aparte.
