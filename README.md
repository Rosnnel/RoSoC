# RoSoC · V7 · Base configurable

La comparación entre dos implementaciones requiere conocer tanto las operaciones habilitadas como los recursos que se generaron en el circuito. Para ello se separó la selección de las extensiones M y Zba del número de vías físicas. De esta manera se puede modificar una característica y mantener las demás condiciones de la configuración durante la comparación.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32IDualIssue.v**](rtl/Core/ROSCoreRV32IDualIssue.v) permite localizar el procesador en este conjunto de 62 archivos RTL.

## Procedencia

La referencia del 2026-11-11 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
