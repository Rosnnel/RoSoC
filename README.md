# RoSoC · V7 00B · Cola de escrituras

En una instrucción de almacenamiento se conocen la dirección, el dato y los bytes que se deben modificar antes de que la RAM termine la escritura. Esta información se conserva en una cola. Si una carga posterior utiliza una dirección con escrituras pendientes, se debe establecer cuáles bytes corresponden al valor más reciente. Los accesos a los registros de los periféricos requieren conservar el orden de las operaciones.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32IDualIssue.v**](rtl/Core/ROSCoreRV32IDualIssue.v) permite localizar el procesador en este conjunto de 57 archivos RTL.

## Procedencia

La referencia del 2026-10-06 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
