# RoSoC · RoSoC V6

Una memoria de instrucciones de lectura síncrona entrega el dato después de registrar la dirección de acceso. Por esta razón es necesario conservar la correspondencia entre la dirección solicitada y la instrucción recibida, particularmente cuando se modifica el flujo del programa. Esta versión sirve como referencia para comparar la ejecución de una instrucción por ciclo con las alternativas de emisión desarrolladas posteriormente.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32IPipelined.v**](rtl/Core/ROSCoreRV32IPipelined.v) permite localizar el procesador en este conjunto de 53 archivos RTL.

## Procedencia

La referencia del 2026-09-24 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
