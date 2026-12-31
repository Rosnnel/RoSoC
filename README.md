# RoSoC V7.03

RoSoC es un sistema de interconexión de unidades funcionales que permite integrar el procesador [RoSCore V7.03](https://github.com/Rosnnel/RoSCore), las memorias y los periféricos en una misma FPGA. El procesador implementa RV32I y permite habilitar de manera independiente las extensiones **M, Zba y Zbb**, así como seleccionar una o dos vías de ejecución.

En la versión 7.03 se dispone de un puerto GPIO de 16 bits, dos temporizadores, seis salidas PWM, dos interfaces UART, una SPI y una I²C. Para la adquisición y el procesamiento digital de señales se incluyen una interfaz para un conversor analógico a digital externo de 12 bits, un filtro CIC y una unidad de multiplicación y acumulación (MAC).

## Periféricos y unidades funcionales

En [RoSoC](rtl/RoSoC_V7.v) los registros de los periféricos se encuentran mapeados en memoria. De esta manera, para configurar una salida, iniciar una conversión o consultar el estado de una transmisión se utilizan las mismas instrucciones de lectura y escritura que se emplean para acceder a la memoria de datos.

En la tabla se indica la dirección inicial de cada unidad en el [mapa de memoria](rtl/Bus/RoSoC_V7_MemoryMap.vh). Las direcciones están expresadas en bytes y corresponden a las que se utilizan en el programa.

| Unidad | Dirección base | Función |
|---|---|---|
| [Registros del sistema](rtl/Peripherals/System/SystemModule.v) | `0x10000` | Identificación del sistema, conteo de ciclos e instrucciones retiradas y control de la segunda vía de ejecución. |
| [GPIO](rtl/Peripherals/GPIO/GPIOModule.v) | `0x10040` | Configuración individual de 16 pines como entradas o salidas digitales. |
| [Temporizadores](rtl/Peripherals/Timer/TimerModule.v) | `0x10080` y `0x1008C` | Dos contadores de 32 bits, cada uno con registros de control, valor actual y límite de cuenta. |
| [UART0 y UART1](rtl/Peripherals/UART/UARTModule.v) | `0x100C0` y `0x10100` | Transmisión y recepción serial asíncrona con selección de velocidad y paridad. |
| [PWM](rtl/Peripherals/PWM/PWMModule.v) | `0x10140` | Seis salidas de 8 bits de resolución con ajuste independiente del ciclo de trabajo. |
| [Interfaz ADC y filtro CIC](rtl/Peripherals/ADCCIC/ADCCICModule.v) | `0x10180` | Selección del canal y del periodo de muestreo, lectura directa de las muestras o lectura de la señal filtrada y diezmada. |
| [SPI](rtl/Peripherals/SPI/SPIModule.v) | `0x101C0` | Comunicación serial síncrona con selección de la polaridad y la fase del reloj. |
| [MAC](rtl/Peripherals/MAC/MACModule.v) | `0x10200` | Multiplicación de dos operandos de 32 bits con o sin signo y acumulación del resultado en 64 bits. |
| [I²C](rtl/Peripherals/I2C/I2CModule.v) | `0x10240` | Comunicación como maestro, con configuración de los intervalos en alto y en bajo de la señal de reloj. |

Por ejemplo, al adquirir una señal se puede programar el intervalo entre dos solicitudes de conversión consecutivas. Para leer las muestras a una frecuencia menor se puede habilitar el filtro CIC y seleccionar el factor de diezmado. El programa tiene acceso tanto a la muestra entregada por el conversor como al resultado del filtro.

## Configuración del procesador y de las memorias

Los [dieciséis perfiles de configuración](configs/) combinan las extensiones del procesador con el número de vías de ejecución. La extensión M permite realizar multiplicaciones y divisiones enteras, Zba permite calcular direcciones mediante desplazamientos y sumas y Zbb incorpora instrucciones de manipulación de bits. La distribución de los periféricos se conserva en los dieciséis perfiles.

La multiplicación que realiza RoSCore al ejecutar la instrucción `mul` y la que realiza la unidad MAC corresponden a dos circuitos diferentes. En el primer caso se requiere habilitar la extensión M y los operandos se toman del banco de registros del procesador. En el segundo, el programa escribe los operandos en los registros de la MAC y puede acumular el producto con el resultado de operaciones anteriores. Por esta razón se puede utilizar la MAC aun en una configuración del procesador que no incluya la extensión M.

En los perfiles de referencia se utilizan 16 KiB de memoria de instrucciones y 32 KiB de memoria de datos. Para estudiar el efecto de la doble emisión en una implementación de dos vías se puede habilitar o deshabilitar la segunda mediante el bit 0 de `ISSUE_CONTROL`, ubicado en `0x10028`. Los contadores de ciclos y de instrucciones retiradas permiten comparar las dos ejecuciones del programa.

## Arquitectura de RoSoC V7.03

En la figura se distinguen las dos interfaces de RoSCore. Por una se solicitan las instrucciones del programa y por la otra se realizan los accesos a la memoria de datos y a los periféricos. Estos últimos se comunican con el procesador mediante el bus APB (*Advanced Peripheral Bus*).

```mermaid
flowchart LR
    I["Memoria de instrucciones · bancos par e impar"] --> C["RoSCore V7"]
    C <--> B["Controlador del bus de datos"]
    B <--> Q["Cola de escrituras y RAM"]
    B <--> A["Bus APB"]
    A <--> G["GPIO, temporizadores y PWM"]
    A <--> S["UART, SPI e I²C"]
    A <--> D["ADC, CIC y MAC"]
    A <--> M["Identificación y contadores"]
```

La [memoria de instrucciones](rtl/Memory/DualIssueInstructionMemory.v) está organizada en dos bancos. En uno se almacenan las palabras que ocupan las posiciones pares y en el otro las que ocupan las posiciones impares. Como dos instrucciones consecutivas se encuentran en bancos diferentes, se pueden leer simultáneamente y suministrar a la cola de instrucciones de RoSCore.

En la interfaz de datos se utiliza un [controlador de bus](rtl/Bus/DataBusController.v). Cuando el procesador solicita una transferencia, el [decodificador de direcciones](rtl/Bus/AddressDecoder.v) selecciona la memoria de datos o el periférico al cual se dirige la solicitud. La forma en que se completa la transferencia depende de la unidad seleccionada.

### Acceso a la memoria de datos

Al ejecutar una instrucción de almacenamiento se dispone de la dirección, el dato y la indicación de cuáles de sus bytes se deben escribir. RoSoC conserva esta información en una [cola de escrituras](rtl/Bus/RAMStoreQueue.v) mientras se realiza la actualización de la memoria RAM.

Si el procesador solicita la lectura de una palabra de la cual se acaba de modificar un solo byte, es posible que en la RAM aún se encuentre el valor anterior. En este caso se toma el byte modificado de la cola y se completa la palabra con los tres bytes restantes de la memoria. Si existen varias escrituras pendientes sobre el mismo byte se selecciona la más reciente.

### Interfaz de los periféricos

En el bus APB, el [solicitante](rtl/Bus/APBRequester.v) establece la dirección, selecciona la unidad que debe atender la transferencia e indica si se va a realizar una lectura o una escritura. En cada unidad se dispone de una [interfaz](rtl/Bus/APBCompleter.v) que recibe la solicitud y devuelve la respuesta al bus.

La transferencia de un dato por el bus y la operación que se inicia en el periférico pueden tener duraciones diferentes. Al enviar una palabra por SPI, por ejemplo, la escritura del dato puede haber finalizado mientras aún se están transmitiendo sus bits. Para determinar cuándo termina la transmisión, el programa puede consultar el registro de estado del periférico.

En esta revisión se utilizan los registros de estado para consultar los eventos de los periféricos. Las excepciones que se producen al ejecutar una instrucción se registran en el [controlador de excepciones de RoSCore](rtl/Core/PipelineExceptionController.v), que conserva la causa, la dirección de la instrucción y el valor asociado. La V7.03 no incorpora un controlador de interrupciones externas.

## Acceso a una unidad funcional desde un programa

En el [mapa de memoria](rtl/Bus/RoSoC_V7_MemoryMap.vh) se asigna una dirección a cada registro de los periféricos. Para estudiar la relación entre las direcciones que se utilizan en el programa y las señales de la interfaz APB se puede tomar como ejemplo el [puerto de entrada y salida de propósito general](rtl/Peripherals/GPIO/GPIOModule.v), denominado GPIO.

El puerto cuenta con 16 pines y dos registros. En el primero se establece cuáles pines se utilizan como entradas y cuáles como salidas. En el segundo se escribe el dato que se desea presentar en las salidas. Al leer este último registro se obtiene el valor de las entradas y el dato almacenado para los pines configurados como salidas.

| Registro | Dirección en el programa | Dirección de palabra APB |
|---|---:|---:|
| Dirección de los pines | `0x10040` | `0x4010` |
| Datos del puerto | `0x10044` | `0x4011` |

El procesador direcciona bytes, mientras que en la interfaz APB de RoSoC se direccionan palabras de 32 bits. Por esta razón, para seleccionar el siguiente registro se incrementa en cuatro la dirección que utiliza el programa y en una unidad la que recibe el periférico.

En el siguiente fragmento se utiliza `t0` para conservar la dirección inicial del puerto y `t1` para el dato que se desea escribir. Al ejecutar `sw t1, 0(t0)` se escribe el contenido de `t1` en la dirección almacenada en `t0`. Al cambiar el desplazamiento de cero a cuatro se selecciona el siguiente registro del puerto.

```asm
li t0, 0x10040
li t1, 0xff
sw t1, 0(t0)
li t1, 0x3c
sw t1, 4(t0)
```

Al escribir `0xFF` en el primer registro se configuran los ocho pines menos significativos como salidas y los restantes como entradas. Con la segunda escritura se presenta el valor hexadecimal `3C` en los ocho pines de salida. Al observar la simulación se puede identificar la primera transferencia por el cambio de `GPIODirection` a `0x00FF` y la segunda por el cambio de `GPIOOutput` a `0x003C`. Si se invierte el orden de las dos escrituras después del reinicio, cuando llega el dato los pines aún están configurados como entradas y el registro de salida conserva su valor inicial.

## Integración con RoSCore

En el [ejemplo del procesador](https://github.com/Rosnnel/RoSCore) se calcula el promedio de tres muestras. Si se desea activar una salida cuando el promedio supera una referencia, el resultado de la comparación se puede escribir directamente en el puerto. El siguiente programa permite estudiar esta operación con valores conocidos, independientemente del instante en que se adquieren las muestras.

```asm
li  x1, 10
li  x2, 20
li  x3, 30
add x5, x1, x2
add x6, x5, x3
li  x7, 3
div x8, x6, x7

li  x9, 18
slt x10, x9, x8

li  x11, 0x10040
li  x12, 1
sw  x12, 0(x11)
sw  x10, 4(x11)
```

Se utilizan las muestras 10, 20 y 30. Con la extensión M habilitada, la instrucción `div` permite calcular el cociente entero entre la suma y la cantidad de muestras. El valor obtenido en `x8` es 20. La instrucción `slt` escribe un uno en `x10` si la referencia almacenada en `x9` es menor que el promedio. Las dos últimas instrucciones de almacenamiento configuran el pin 0 como salida y le asignan el resultado de la comparación.

Con una referencia de 18 la salida se activa. Al cambiar la referencia a 20 los valores son iguales y la salida permanece en cero. En este caso la división es exacta. Cuando la suma no es múltiplo de tres se debe tener en cuenta que la comparación se realiza con el cociente entero.

## Simulación del sistema

El [banco de integración](tb/SoC/RoSoC_V7_IntegrationTB.v) utiliza un programa que accede a los periféricos y almacena en la RAM los datos leídos. Entre las 206 comprobaciones se verifica que la muestra `0x0321` suministrada por el modelo del conversor llegue a la memoria y que, al configurar los 16 pines del puerto como salidas y escribir unos en todos ellos, se lea `0x0000FFFF`.

El [banco de la cola de escrituras](tb/Bus/RAMStoreQueueBypassTB.v) permite comprobar la procedencia de cada byte de una lectura. En el [banco de doble emisión](tb/SoC/RoSoC_V7_DualIssueTB.v) se puede estudiar cómo se ejecuta un programa que combina operaciones aritméticas, saltos y accesos a memoria.

Para ejecutar las pruebas desde la raíz del repositorio se requieren Python 3.10 o posterior, Make e Icarus Verilog con `vvp`.

```sh
make verify
```

Con `make verify` se ejecutan los 33 bancos de prueba, se elaboran los dieciséis perfiles y se comprueba el ejemplo incluido en el repositorio. Los comandos `make test` y `make matrix` permiten ejecutar los bancos y elaborar los perfiles por separado.

## Generación de una configuración

Para generar el sistema con dos vías de ejecución y las tres extensiones habilitadas se utiliza el [perfil RV32IM con Zba y Zbb](configs/rv32im_zba_zbb_dual.json).

```sh
python3 tools/configure.py configs/rv32im_zba_zbb_dual.json --output builds/ejemplo
python3 tools/configure.py --verify builds/ejemplo
```

En un directorio de salida nuevo se generan el módulo `RoSoCConfigured.v`, la lista de fuentes, las opciones de compilación y el registro de la configuración. En este perfil se habilita explícitamente `EnableZbb`, cuyo valor por defecto en el módulo original es cero. La elaboración comprueba los parámetros y las conexiones. La frecuencia máxima de operación depende de la implementación en la FPGA.

La etiqueta `v7.03` identifica la revisión publicada. Para comprobar los catorce módulos y la cabecera de eventos que se comparten con RoSCore se incluye el archivo [NUCLEO.sha256](NUCLEO.sha256). En macOS se utiliza `shasum -a 256 -c NUCLEO.sha256` y en Linux `sha256sum -c NUCLEO.sha256`.

## Versiones anteriores

La [historia de RoSoC](HISTORIA.md) permite comparar las descripciones de las memorias, los buses y los periféricos de cada revisión con las de la versión actual. Por ejemplo, entre las revisiones 7.00A y 7.00B se puede observar la incorporación de la cola de escrituras en la interfaz de la memoria de datos.

El [ejemplo de RoSoC V1](ejemplos/v1/README.md), incluido en `make verify`, conserva la interfaz del puerto digital y del temporizador de la primera versión. Las direcciones utilizadas en ese ejemplo corresponden a V1 y difieren de las de la tabla de V7.03.

[Portafolio de proyectos](https://github.com/Rosnnel/Portafolio)

Diseño y desarrollo de Rosnnel Moncada. La [licencia de estudio individual](LICENSE) permite estudiar y modificar en privado el material propio de esta edición. La docencia institucional que requiera autorización se ofrece mediante licencia de pago. El uso comercial se acuerda por separado. Se respetan los permisos concedidos previamente y las condiciones de los módulos publicados de forma independiente.
