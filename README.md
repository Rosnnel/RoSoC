# RoSoC · ROSSoC RV32I DSP

Al realizar el procesamiento de una señal se presentan operaciones que deben repetirse para cada una de las muestras adquiridas. Una alternativa consiste en implementar parte de estas operaciones en hardware y permitir que el procesador configure el circuito mediante el bus de periféricos. Esta revisión conserva las rutas de acceso a las instrucciones y a los datos por separado e incorpora el tratamiento de excepciones síncronas.

Para seguir el acceso desde el procesador hasta la memoria o el periférico conviene identificar primero la descripción superior y luego las instancias que reciben la dirección y la señal de escritura. El archivo [**ROSCoreRV32I.v**](rtl/Core/ROSCoreRV32I.v) permite localizar el procesador en este conjunto de 40 archivos RTL.

## Procedencia

La referencia del 2026-08-22 corresponde a una copia conservada. La documentación y la organización por módulos se incorporaron al reconstruir el historial. Esta etiqueta sirve para estudiar las diferencias entre descripciones. Las pruebas reproducibles se encuentran en la [edición V7.03](https://github.com/Rosnnel/RoSoC/tree/main).

[Etapas de diseño](https://github.com/Rosnnel/RoSoC/blob/main/HISTORIA.md) · [Condiciones de uso](LICENSE). Los permisos anteriores sobre módulos publicados de manera independiente conservan su alcance.
