# RoSoC · V7 00 · RV32I escalar

Para evaluar el efecto de incorporar una segunda vía de ejecución se conservó inicialmente la descripción escalar del procesador. El módulo superior coincide con el utilizado en V6. Esta referencia permite identificar cuáles cambios corresponden a la organización de la memoria de instrucciones y cuáles son necesarios para procesar simultáneamente dos instrucciones.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32IPipelined.v**](rtl/Core/ROSCoreRV32IPipelined.v) permite localizar el procesador en este conjunto de 53 archivos RTL.

## Procedencia

La referencia del 2026-09-26 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
