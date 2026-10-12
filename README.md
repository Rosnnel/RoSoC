# RoSoC · V7 00C · Forwarding corregido

Cuando al finalizar una iteración se toma un salto hacia el inicio del ciclo, el procesador debe disponer nuevamente de las instrucciones correspondientes a la dirección de destino. El mecanismo de replay conserva información de búsquedas anteriores para atender esta situación. El beneficio depende de que las instrucciones requeridas estén disponibles y puedan emitirse de acuerdo con sus dependencias.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32IDualIssue.v**](rtl/Core/ROSCoreRV32IDualIssue.v) permite localizar el procesador en este conjunto de 57 archivos RTL.

## Procedencia

La referencia del 2026-10-12 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
