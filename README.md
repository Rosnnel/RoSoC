# RoSoC · RoSoC V4

La descripción del procesador utilizada en la variante de procesamiento de señales se incorporó en una plataforma con periféricos de control. Como se conserva el módulo superior del procesador, es posible seguir una operación de escritura desde el cálculo de la dirección hasta el dispositivo que recibe el dato y determinar qué parte de la transferencia depende de la interconexión.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32I.v**](rtl/Core/ROSCoreRV32I.v) permite localizar el procesador en este conjunto de 53 archivos RTL.

## Procedencia

La referencia del 2026-08-29 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
