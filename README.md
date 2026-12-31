# RoSoC V7.03

RoSoC es un sistema de interconexión de unidades funcionales que permite integrar el procesador RoSCore con memorias, periféricos y unidades de procesamiento de señales en una misma FPGA. Su propósito es facilitar el diseño y el estudio de la arquitectura de un sistema en un chip (*System on Chip*, SoC).

En [RoSCore](https://github.com/Rosnnel/RoSCore) se estudia cómo se ejecutan las instrucciones que conforman un programa. En [RoSoC](rtl/RoSoC_V7.v) se puede estudiar además cómo se comunican los circuitos que intervienen en su ejecución. Por ejemplo, al realizar la lectura de una muestra de un conversor analógico a digital, es posible seguir la solicitud desde que el procesador genera la dirección de lectura hasta que el dato entregado por el periférico se almacena en uno de los registros del procesador.

Para realizar esta interconexión se definieron las interfaces mediante las cuales cada unidad recibe una solicitud, intercambia los datos e indica cuándo ha terminado de atenderla. De esta forma, un mismo procesador puede acceder a una memoria, configurar un temporizador o iniciar una transmisión serial utilizando las instrucciones de lectura y escritura de RISC-V.

## Arquitectura de RoSoC

En la versión 7, revisión 03, se dispone de dos conexiones entre el procesador y el resto del sistema. Por la primera se obtienen las instrucciones del programa. Por la segunda se realizan los accesos a la memoria de datos y a los registros de los periféricos. En la figura se muestra la distribución de las unidades funcionales a partir de estas dos interfaces.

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

La [memoria de instrucciones](rtl/Memory/DualIssueInstructionMemory.v) está organizada en dos bancos. En uno se almacenan las palabras que ocupan las posiciones pares y en el otro las que ocupan las posiciones impares. Como dos instrucciones consecutivas se encuentran en bancos diferentes, se pueden leer simultáneamente y suministrar a las dos vías de ejecución de RoSCore.

En la interfaz de datos se utiliza un [controlador de bus](rtl/Bus/DataBusController.v). Cuando el procesador solicita una transferencia, el [decodificador de direcciones](rtl/Bus/AddressDecoder.v) selecciona la memoria de datos o el periférico al cual se dirige la solicitud. La forma en que se completa la transferencia depende de la unidad seleccionada.

### Acceso a la memoria de datos

Al ejecutar una instrucción de almacenamiento se dispone de la dirección, el dato y la indicación de cuáles de sus bytes se deben escribir. RoSoC conserva esta información en una [cola de escrituras](rtl/Bus/RAMStoreQueue.v) mientras se realiza la actualización de la memoria RAM.

Si el procesador solicita la lectura de una palabra de la cual se acaba de modificar un solo byte, es posible que en la RAM aún se encuentre el valor anterior. En este caso se toma el byte modificado de la cola y se completa la palabra con los tres bytes restantes de la memoria. Si existen varias escrituras pendientes sobre el mismo byte se selecciona la más reciente.

### Interfaz de los periféricos

Para conectar los periféricos se utiliza el bus APB (*Advanced Peripheral Bus*). El [solicitante](rtl/Bus/APBRequester.v) establece la dirección, selecciona la unidad que debe atender la transferencia e indica si se va a realizar una lectura o una escritura. En cada unidad se dispone de una [interfaz](rtl/Bus/APBCompleter.v) que recibe la solicitud y devuelve la respuesta al bus.

El puerto digital, los temporizadores y el generador PWM permiten leer o modificar señales y establecer intervalos de tiempo. Para la comunicación con otros dispositivos se dispone de dos interfaces UART, una SPI y una I²C. Por otra parte, la interfaz del conversor analógico a digital permite obtener las muestras directamente o después de procesarlas mediante un filtro CIC. Las operaciones de multiplicación y acumulación se pueden realizar en una unidad MAC conectada al mismo bus.

La transferencia de un dato por el bus y la operación que se inicia en el periférico pueden tener duraciones diferentes. Al enviar una palabra por SPI, por ejemplo, la escritura del dato puede haber finalizado mientras aún se están transmitiendo sus bits. Para determinar cuándo termina la transmisión, el programa puede consultar el registro de estado del periférico.

### Atención de eventos y excepciones

En un sistema en un chip se puede incorporar también un controlador de interrupciones. Su función es recibir las solicitudes de atención de los periféricos y comunicarlas al procesador. De esta forma, una vez finalizada la transmisión, la interfaz serial puede solicitar la ejecución de una rutina de atención.

En la V7.03 publicada, el programa consulta los registros de estado de los periféricos. El [controlador de excepciones de RoSCore](rtl/Core/PipelineExceptionController.v) conserva la causa de la excepción, la dirección de la instrucción y el valor asociado. Esta revisión no incorpora un controlador de interrupciones externas.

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

Se ejecutan los 33 bancos de prueba, se elaboran los [dieciséis perfiles](configs/) y se simulan por separado los [periféricos de la primera versión](ejemplos/v1/README.md). En V1 se utilizaban otras direcciones para el puerto y el temporizador. Los comandos `make test` y `make matrix` permiten ejecutar los bancos y elaborar los perfiles por separado.

## Generación de una configuración

Se puede modificar la configuración del procesador conservando la misma interconexión de las memorias y los periféricos. A modo de ejemplo, el [perfil de dos vías con M, Zba y Zbb](configs/rv32im_zba_zbb_dual.json) habilita las instrucciones de multiplicación y división, generación de direcciones y manipulación de bits.

```sh
python3 tools/configure.py configs/rv32im_zba_zbb_dual.json --output builds/ejemplo
python3 tools/configure.py --verify builds/ejemplo
```

En un directorio de salida nuevo se generan el módulo `RoSoCConfigured.v`, la lista de fuentes, las opciones de compilación y el registro de la configuración. En este perfil se habilita explícitamente `EnableZbb`, cuyo valor por defecto en el módulo original es cero. La elaboración comprueba los parámetros y las conexiones. La frecuencia máxima de operación depende de la implementación en la FPGA.

La [evolución de RoSoC](HISTORIA.md) reúne las versiones anteriores a la revisión identificada con la etiqueta `v7.03`. Para comprobar los catorce módulos y la cabecera de eventos que se comparten con RoSCore se incluye el archivo [NUCLEO.sha256](NUCLEO.sha256). En macOS se utiliza `shasum -a 256 -c NUCLEO.sha256` y en Linux `sha256sum -c NUCLEO.sha256`.

[Portafolio de proyectos](https://github.com/Rosnnel/Portafolio)

Diseño y desarrollo de Rosnnel Moncada. La [licencia de estudio individual](LICENSE) permite estudiar y modificar en privado el material propio de esta edición. La docencia institucional que requiera autorización se ofrece mediante licencia de pago. El uso comercial se acuerda por separado. Se respetan los permisos concedidos previamente y las condiciones de los módulos publicados de forma independiente.
