# RoSoC · MMIO RV32I

Una vez se dispone de instrucciones de carga y almacenamiento, es posible utilizar la misma ruta de datos para intercambiar información con dispositivos externos. Para ello se asignan direcciones a los registros de los periféricos. Al ejecutar una escritura, la dirección calculada determina el dispositivo al cual se envía la información. La duración de este acceso depende del tiempo requerido por el dispositivo para atender la solicitud.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**MMIORV32I.v**](rtl/MMIORV32I.v) permite localizar el procesador en este conjunto de 16 archivos RTL.

## Procedencia

La referencia del 2026-04-10 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
