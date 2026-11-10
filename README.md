# RoSoC · V7 02 · Zba

Para calcular la dirección de un elemento de un arreglo de palabras de 32 bits, el índice se multiplica por cuatro y se suma a la dirección base. Con la instrucción sh2add de la extensión Zba es posible efectuar el desplazamiento de dos posiciones y la suma mediante una sola instrucción. La ubicación del circuito en una o en ambas vías determina en qué casos puede emitirse en paralelo con otra operación.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32IDualIssue.v**](rtl/Core/ROSCoreRV32IDualIssue.v) permite localizar el procesador en este conjunto de 62 archivos RTL.

## Procedencia

La referencia del 2026-11-10 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
