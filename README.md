# RoSoC · V7 01 · RV32IM consolidado

Al integrar la unidad de multiplicación y división se debe tener en cuenta que una instrucción anterior puede estar esperando una respuesta de memoria. Por ello, el instante en el que se obtiene el resultado aritmético y aquel en el que se permite su escritura pueden ser diferentes. En esta revisión se consolida la configuración RV32IM utilizada como punto de partida para las extensiones de manipulación de bits.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32IDualIssue.v**](rtl/Core/ROSCoreRV32IDualIssue.v) permite localizar el procesador en este conjunto de 61 archivos RTL.

## Procedencia

La referencia del 2026-11-02 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
