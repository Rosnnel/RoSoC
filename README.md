# RoSoC V7 · Sistema en un chip basado en RoSCore

Cuando se desea encender un indicador cada vez que el valor promedio de una señal de tensión supera un nivel de referencia, es necesario adquirir varias muestras de la señal, calcular su promedio y comparar el valor obtenido con la referencia. De acuerdo con el resultado de esta comparación se debe modificar el estado de la salida a la cual se encuentra conectado el indicador.

Al escribir el programa que realiza el cálculo se puede suponer inicialmente que los valores de las muestras se encuentran almacenados en una memoria. De igual forma, una vez realizada la comparación, se puede almacenar un uno o un cero para indicar si se superó el nivel de referencia. Al implementar el sistema se hace necesario establecer cómo se obtienen y se almacenan las muestras de tensión y de qué manera el resultado de la comparación permite encender o apagar el indicador.

Para representar cada muestra de tensión mediante un número se utiliza un conversor analógico a digital. Se requieren entonces dos circuitos, uno que reciba el dato entregado por el conversor y otro que permita modificar el estado de la señal que controla el indicador. Estos circuitos, mediante los cuales se intercambia información con el exterior, se denominan **periféricos**.

El circuito que interpreta y ejecuta las instrucciones del programa se denomina **procesador**. Para realizar la operación descrita, el procesador debe tener acceso a las memorias que contienen las instrucciones y los datos, así como a los periféricos. Cuando estos elementos y los circuitos que los interconectan se implementan en un mismo circuito integrado se obtiene un **sistema en un chip** o SoC, por sus siglas en inglés, *System on Chip*.

[RoSoC](rtl/RoSoC_V7.v) es un sistema en un chip que permite estudiar cómo se realizan la adquisición, el procesamiento y la entrega de información a partir de las instrucciones de un programa. Se utilizó Verilog para describir los circuitos y sus interconexiones, de manera que se pueda observar su funcionamiento en simulación antes de implementar el sistema en un dispositivo de lógica programable (FPGA). En la versión 7, revisión 03, se utiliza el [procesador RoSCore](https://github.com/Rosnnel/RoSCore) y se dispone, entre otros periféricos, de una interfaz para la adquisición de muestras de un conversor externo y de un puerto digital de 16 bits.

## Organización del sistema

Durante la ejecución de un programa se requiere leer de la memoria la instrucción que indica qué operación se va a realizar. Si mediante esa instrucción se solicita la lectura de un dato, se debe efectuar un segundo acceso para obtenerlo. En la figura se pueden distinguir las dos conexiones de RoSCore que permiten realizar estos accesos.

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

La [memoria de instrucciones](rtl/Memory/DualIssueInstructionMemory.v) se dividió en dos bancos. En uno se almacenan las palabras que ocupan las posiciones pares y en el otro las que ocupan las posiciones impares. Como dos palabras consecutivas siempre pertenecen a bancos diferentes, se pueden leer simultáneamente aun cuando la primera de ellas se encuentre en una posición impar.

Para leer o escribir un dato, el procesador suministra una dirección al [controlador del bus de datos](rtl/Bus/DataBusController.v). El bus reúne las señales mediante las cuales se indica la dirección, se transfieren los datos y se controla la operación. A partir de la dirección, el [decodificador](rtl/Bus/AddressDecoder.v) determina si el acceso corresponde a la memoria de datos (RAM) o a uno de los periféricos.

Cuando el acceso corresponde a la RAM se puede conservar temporalmente la información de una escritura en una [cola](rtl/Bus/RAMStoreQueue.v) mientras se actualiza la memoria. Si el programa lee esa misma posición antes de que finalice la escritura, se requiere tomar de la cola los bytes que ya se modificaron y de la memoria los que permanecen sin cambios. Cuando hay varias escrituras pendientes se utiliza el valor más reciente de cada byte.

Cuando la dirección corresponde a un periférico, la solicitud se transfiere al bus APB (*Advanced Peripheral Bus*). Una escritura puede dar inicio a una conversión analógica a digital o a la transmisión de un dato. Por esta razón, el orden en que se escriben los registros de configuración y de control incide directamente en la operación que realiza el periférico.

## Del resultado de una suma a las salidas de un puerto

Para observar el efecto de una escritura sobre varios pines se puede presentar en las salidas el valor de la suma de las muestras antes de efectuar la división. En el ejemplo de RoSCore, al sumar 10, 20 y 30 se obtuvo 60. Para representar este dato en binario se utilizarán ocho de los pines de un puerto de entrada y salida de propósito general (GPIO). En RoSoC el [puerto digital](rtl/Peripherals/GPIO/GPIOModule.v) dispone de 16 pines. Como cada uno de ellos se puede utilizar como entrada o como salida, se requiere indicar inicialmente cuáles van a entregar el dato.

Para ello se utilizan dos registros. Cada bit del primero determina el sentido de transferencia de uno de los pines. Al escribir un uno se configura el pin como salida y al escribir un cero se configura como entrada. En el segundo registro se escribe el valor que se desea presentar en los pines configurados como salidas.

Para que el procesador pueda seleccionar uno de estos dos registros, a cada uno se le asigna una dirección dentro del [mapa de memoria](rtl/Bus/RoSoC_V7_MemoryMap.vh). De esta manera se puede utilizar la misma instrucción de almacenamiento que se emplea para escribir en la RAM. A esta forma de acceder a los periféricos se le conoce como entrada y salida mapeada en memoria.

| Registro | Dirección en el programa | Dirección de palabra APB |
|---|---:|---:|
| Dirección de los pines | `0x10040` | `0x4010` |
| Datos del puerto | `0x10044` | `0x4011` |

Las direcciones utilizadas en el programa se expresan en bytes. Como cada palabra de 32 bits ocupa cuatro bytes, al pasar de un registro al siguiente se incrementa la dirección en cuatro unidades. En esta implementación del bus APB se utiliza la dirección de la palabra, por lo cual el incremento es de una unidad.

En el siguiente fragmento en lenguaje ensamblador, `li` permite cargar un valor constante en un registro del procesador y `sw` permite escribir una palabra en la dirección indicada. Para estudiar el funcionamiento del puerto independientemente del cálculo se carga directamente el valor de la suma, 60 en decimal o `0x3C` en hexadecimal.

```asm
li t0, 0x10040
li t1, 0xff
sw t1, 0(t0)
li t1, 0x3c
sw t1, 4(t0)
```

En este fragmento se utilizan dos registros del procesador, `t0` para conservar la dirección del puerto y `t1` para el dato que se va a escribir. La primera instrucción `sw` escribe `0xFF` en la dirección contenida en `t0`. De esta forma los ocho pines menos significativos quedan configurados como salidas y los ocho restantes como entradas. En la segunda instrucción `sw` se adicionan cuatro bytes a la dirección inicial para seleccionar el registro de datos. El valor de los ocho bits de salida, leídos del bit 7 al bit 0, corresponde entonces a `00111100`.

En la simulación del [módulo superior](rtl/RoSoC_V7.v) se puede observar que con la primera escritura se modifica `GPIODirection` y con la segunda se modifica `GPIOOutput`. Si se invierte el orden de las dos escrituras después del reinicio, los pines aún se encuentran configurados como entradas cuando se intenta escribir el dato. En estas condiciones el módulo conserva el valor anterior del registro de salida.

## Encendido del indicador a partir de la medida

En la aplicación planteada inicialmente interesa conocer si el promedio supera el valor de referencia. Para indicar el resultado de esta comparación es suficiente utilizar un solo pin. Si se conecta un indicador que se enciende al recibir un uno en el bit menos significativo del puerto, se requiere escribir un uno cuando se supere la referencia y un cero en los demás casos.

En el siguiente ejemplo se supone que ya se adquirieron las tres muestras. Para poder repetir el cálculo se cargan sus valores en los registros `x1`, `x2` y `x3` y se establece una referencia de 18 en `x9`. Se utiliza la extensión M del procesador, que permite realizar la división mediante la instrucción `div`.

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

Una vez realizada la división se obtiene 20 en `x8`. La instrucción `slt` almacena un uno en `x10` si el contenido de `x9` es menor que el de `x8`. Al escribir este resultado en el puerto se activa la salida. Si se cambia la referencia de 18 a 20, los dos datos que se comparan son iguales, por lo cual se escribe un cero y el indicador permanece apagado.

En este ejemplo la división es exacta. Si la suma de las muestras no es múltiplo de tres, la instrucción `div` entrega el cociente entero. Esta característica se debe tener en cuenta cuando la diferencia entre el promedio y la referencia es inferior a una unidad.

## Verificación del sistema

Los fragmentos anteriores ilustran la ejecución de un programa. Para comprobar también la adquisición de una muestra, el [banco de integración](tb/SoC/RoSoC_V7_IntegrationTB.v) simula la respuesta de un conversor externo. El valor suministrado es `0x0321`. Después de que el programa lee el dato a través del periférico, se comprueba que los doce bits menos significativos de la palabra almacenada en la RAM correspondan a la muestra enviada.

Para verificar la lectura del puerto digital, el programa configura los 16 pines como salidas, escribe unos en todos ellos, lee el registro de datos y almacena el valor leído en la RAM. Una de las 206 comprobaciones consiste en verificar que la palabra almacenada sea `0x0000FFFF`.

Para estudiar qué ocurre si una lectura coincide con una escritura pendiente se puede consultar el [banco de la cola de escrituras](tb/Bus/RAMStoreQueueBypassTB.v). Por otra parte, el [banco de doble emisión](tb/SoC/RoSoC_V7_DualIssueTB.v) permite comparar las instrucciones que finalizan en un mismo ciclo con aquellas que se deben ejecutar por separado debido a que una requiere el resultado de la otra. En total se incluyen 33 bancos de prueba.

## Configuración y simulación de RoSoC V7.03

Para estudiar el efecto que tiene la organización del procesador sobre la ejecución de un programa se puede conservar la misma distribución de las memorias y los periféricos y cambiar la configuración de RoSCore. Los [dieciséis perfiles](configs/) permiten seleccionar una o dos vías de ejecución y combinar tres extensiones de RISC-V. La extensión M permite multiplicar y dividir, Zba facilita el cálculo de direcciones y Zbb incorpora operaciones de manipulación de bits.

Se requieren Python 3.10 o posterior, Make e Icarus Verilog con `vvp`. Desde la raíz del repositorio se puede ejecutar la regresión completa con el siguiente comando.

```sh
make verify
```

Se ejecutan los 33 bancos de prueba, se elabora el circuito correspondiente a cada uno de los dieciséis perfiles y se comprueban por separado el puerto digital y el temporizador de la primera versión. Las direcciones de estos dos periféricos en V1 son diferentes de las que se utilizan en el ejemplo de V7. Para realizar únicamente la simulación de los bancos se utiliza `make test` y para verificar la generación de los perfiles se utiliza `make matrix`. La elaboración de los perfiles permite comprobar las conexiones y los parámetros. La frecuencia máxima de operación depende de la implementación en la FPGA seleccionada.

Para generar el sistema con un procesador de dos vías y las tres extensiones habilitadas se utiliza el [archivo de selección](configs/rv32im_zba_zbb_dual.json).

```sh
python3 tools/configure.py configs/rv32im_zba_zbb_dual.json --output builds/ejemplo
python3 tools/configure.py --verify builds/ejemplo
```

El directorio de salida debe ser nuevo. En él se generan el módulo `RoSoCConfigured.v`, la lista de fuentes, las opciones de compilación y el registro de la configuración. Al cambiar de perfil se debe utilizar otro directorio para conservar los resultados anteriores. El parámetro `EnableZbb` del módulo original vale cero por defecto. El perfil seleccionado habilita explícitamente esta extensión.

## Versiones y condiciones de uso

La [evolución de las versiones](HISTORIA.md) permite comparar las descripciones conservadas desde el primer RV32I. La etiqueta `v7.03` identifica la revisión configurable. El archivo [NUCLEO.sha256](NUCLEO.sha256) contiene las huellas de los catorce módulos del procesador y de la cabecera de eventos que comparten ambos repositorios. En macOS se pueden comprobar con `shasum -a 256 -c NUCLEO.sha256` y en Linux con `sha256sum -c NUCLEO.sha256`.

[Ejercicio de periféricos de V1](ejemplos/v1/README.md) · [Portafolio de proyectos](https://github.com/Rosnnel/Portafolio)

Diseño y desarrollo de Rosnnel Moncada. La [licencia de estudio individual](LICENSE) permite estudiar y modificar en privado el material propio de esta edición. La docencia institucional que requiera autorización se ofrece mediante licencia de pago. El uso comercial se acuerda por separado. Se respetan los permisos concedidos previamente y las condiciones de los módulos publicados de forma independiente.
