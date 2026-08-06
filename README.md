# RoSoC · RoSoC V1 DSP · RosV32I DSP

Para disminuir la frecuencia de muestreo de una señal es necesario tener en cuenta las componentes que se van a conservar después de la decimación. En esta variante se incorporó una estructura CIC. Los integradores procesan las muestras a la frecuencia de entrada y las etapas de diferencia operan sobre la secuencia obtenida después de la reducción de la tasa de muestreo. La variante se deriva de V1 y se conserva separada de la integración de comunicaciones de V3.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**RoSCore_V1.v**](rtl/RoSCore_V1.v) permite localizar el procesador en este conjunto de 27 archivos RTL.

## Procedencia

La referencia del 2026-08-06 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
