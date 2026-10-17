# RoSoC · V7 01 · Primer RV32IM

La multiplicación, la división y el cálculo del residuo requieren recursos adicionales a los utilizados para las instrucciones enteras de la arquitectura base. Para incorporar la extensión M se retomó la variante 00C corregida. La unidad se conecta a la vía principal y se controla la entrega del resultado de manera que una instrucción posterior no modifique el estado del procesador antes de que le corresponda.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32IDualIssue.v**](rtl/ROSCoreRV32IDualIssue.v) permite localizar el procesador en este conjunto de 60 archivos RTL.

## Procedencia

La referencia del 2026-10-17 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
