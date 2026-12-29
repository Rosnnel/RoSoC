# RoSoC V7 · Sistema basado en el procesador RoSCore

Para comprender cómo se realiza una operación de entrada o salida desde un programa, es necesario relacionar la instrucción que ejecuta el procesador con las señales que permiten modificar el estado de un periférico. Por ejemplo, para generar una señal digital en uno de los pines de la FPGA se debe configurar inicialmente la dirección del pin y posteriormente escribir el dato que se desea presentar en la salida. Aunque ambas operaciones se pueden realizar mediante una instrucción de almacenamiento, la dirección utilizada en cada una determina cuál de los registros del periférico se modifica.

RoSoC V7 integra el [procesador RoSCore de la revisión 03](https://github.com/Rosnnel/RoSCore/tree/v7.03) con las memorias de instrucciones y de datos y los módulos de entrada y salida. El sistema permite seleccionar una o dos vías físicas de ejecución y habilitar las extensiones M, Zba y Zbb.

## Organización del sistema

En la siguiente figura se distinguen los accesos que realiza el procesador para obtener las instrucciones de aquellos que se requieren para leer o escribir datos. La [memoria de instrucciones](rtl/Memory/DualIssueInstructionMemory.v) se organiza en dos bancos. De esta manera se pueden leer dos palabras consecutivas, incluso cuando la primera de ellas se encuentra en una posición impar.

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

En una escritura a RAM, la [cola de almacenamiento](rtl/Bus/RAMStoreQueue.v) permite conservar la dirección, el dato y los bytes que se deben modificar. Si una lectura posterior coincide con una escritura pendiente, se debe seleccionar el valor más reciente de cada byte solicitado. Por otra parte, una escritura a un periférico puede iniciar una conversión o una transmisión, por lo cual se debe conservar el orden en que el programa realiza estos accesos.

## Escritura en el puerto digital

En el [mapa de memoria](rtl/Bus/RoSoC_V7_MemoryMap.vh) las direcciones que utiliza el procesador se expresan en bytes, mientras que el bus APB de esta implementación direcciona palabras de 32 bits. Por esta razón las direcciones de dos registros consecutivos difieren en cuatro unidades en el programa y en una unidad en el bus.

| Registro | Dirección en el programa | Dirección de palabra APB |
|---|---:|---:|
| Dirección de los pines | `0x10040` | `0x4010` |
| Datos del puerto | `0x10044` | `0x4011` |

El siguiente fragmento configura los ocho pines menos significativos como salidas y escribe el valor hexadecimal 3C. Los demás pines quedan configurados como entradas.

```asm
li t0, 0x10040
li t1, 0xff
sw t1, 0(t0)
li t1, 0x3c
sw t1, 4(t0)
```

Al observar la simulación se puede seguir el cambio en la dirección de la transferencia y relacionarlo con las salidas `GPIODirection` y `GPIOOutput` del [módulo superior](rtl/RoSoC_V7.v). El ejemplo anterior corresponde a V7. El ejercicio de V1 se conserva por separado, ya que utiliza otras direcciones.

## Verificación del sistema

Se incluyen 33 bancos de prueba. El [ensayo de integración](tb/SoC/RoSoC_V7_IntegrationTB.v) realiza 206 comprobaciones. Para estudiar el efecto de las dependencias se puede seguir el [banco de doble emisión](tb/SoC/RoSoC_V7_DualIssueTB.v) y comparar las instrucciones que ingresan al procesador con las que finalmente se retiran. El [banco de la cola de escrituras](tb/Bus/RAMStoreQueueBypassTB.v) comprueba la selección de bytes cuando existen varias escrituras pendientes.

## Generación de una configuración y simulación

Las tres extensiones se seleccionan de forma independiente, por lo que se obtienen ocho combinaciones de instrucciones. Para cada una se dispone de una configuración escalar y otra de dos vías. Los [dieciséis perfiles](configs/) permiten realizar la comparación conservando las demás condiciones del circuito.

Se requiere Python 3.10 o posterior, Make e Icarus Verilog con `vvp`. Desde la raíz del repositorio se puede ejecutar la regresión completa con el siguiente comando.

```sh
make verify
```

El comando ejecuta los bancos de prueba, elabora los dieciséis circuitos y comprueba el ejemplo histórico. Para realizar únicamente la simulación de los bancos se utiliza `make test` y para verificar la generación de los perfiles se utiliza `make matrix`. La elaboración de los perfiles permite comprobar las conexiones y los parámetros. La frecuencia máxima de operación depende de la implementación en la FPGA seleccionada.

Para generar un circuito de dos vías con las tres extensiones habilitadas se utiliza el [archivo de selección](configs/rv32im_zba_zbb_dual.json).

```sh
python3 tools/configure.py configs/rv32im_zba_zbb_dual.json --output builds/ejemplo
python3 tools/configure.py --verify builds/ejemplo
```

El directorio de salida debe ser nuevo. En él se generan el módulo `RoSoCConfigured.v`, la lista de fuentes, las opciones de compilación y el registro de la configuración. Al cambiar de perfil se debe utilizar otro directorio para conservar los resultados anteriores. El parámetro `EnableZbb` del módulo original vale cero por defecto. El perfil seleccionado habilita explícitamente esta extensión.

## Versiones y condiciones de uso

La [evolución de las versiones](HISTORIA.md) permite comparar las descripciones conservadas desde el primer RV32I. La etiqueta `v7.03` identifica la revisión configurable. El archivo [NUCLEO.sha256](NUCLEO.sha256) contiene las huellas de los catorce módulos del procesador y de la cabecera de eventos que comparten ambos repositorios. En macOS se pueden comprobar con `shasum -a 256 -c NUCLEO.sha256` y en Linux con `sha256sum -c NUCLEO.sha256`.

[Ejercicio de periféricos de V1](ejemplos/v1/README.md) · [Portafolio de proyectos](https://github.com/Rosnnel/Portafolio)

Diseño y desarrollo de Rosnnel Moncada. La [licencia de estudio individual](LICENSE) permite estudiar y modificar en privado el material propio de esta edición. La docencia institucional que requiera autorización se ofrece mediante licencia de pago. El uso comercial se acuerda por separado. Se respetan los permisos concedidos previamente y las condiciones de los módulos publicados de forma independiente.
