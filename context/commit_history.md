# Commit history

## Commit N°1
Subida de archivos inicial

## Commit N°2
Actualizacion de archivos

## Commit N°3
Actualizacion de archivos

## Commit N°4
Primer prototipo del movimiento del robot

## Commit N°5
Arreglos minimos al prototipo del robot

## Commit N°6
Ajuste al prototipo del robot

## Commit N°7
Ajuste al prototipo del robot

## Commit N°8
Ajuste al prototipo del robot

## Commit N°9
Se actualizó el movimiento de la camara en 'greenhouse'

## Commit N°10
Se añadió el formulario para ingresar las plantas que se van a plantar

## Commit N°11
Ajuste al prototipo del robot

## Commit N°12
Se arreglaron errores de merge en el codigo

## Commit N°13
Se implemento el Resource de las plantas

## Commit N°14
"Se implementó la carga dinámica de plantas desde recursos y el HUD persistente

## Commit N°15
Refinamiento visual y técnico del interfaz de plantado

- Implementar iconos de recursos en el selector de plantas del formulario
- Eliminar indicadores de selección (puntos de radio) en el menú desplegable de plantas

## Commit N°16
Implementacion de sistema de alacenamiento de los datos

- Implementar Resource de PlantBatch, para almacenar tipo de planta, cantidad y tiempo
- Modificar el Resource de Greenhouse para que almacene el nuevo PlantBatch

## Commit N°17
Implementación del guardado persistente de lotes de plantas

- Se modificó el formulario para instanciar recursos PlantBatch de forma dinámica.
- Se conectó el botón 'Aceptar' para recolectar y sumar los nuevos lotes al recurso 
gh_left.tres.
- Se integró ResourceSaver para garantizar que los datos ingresados persistan en el sistema de archivos del proyecto.

## Commit N°18
Implementación del sistema integrado de gestión de invernaderos e inventario

- Se creó una nueva interfaz de gestión que unifica el inventario y el formulario de plantado en una sola vista.
- Implementación de visualización por lotes (PlantBatch) con edición en tiempo real de cantidad y tiempos.
- Se integró un selector de plantas dinámico tipo dropbox con visualización compacta (solo icono) y lista descriptiva.
- Añadido sistema de guardado manual para persistir cambios y eliminaciones en los recursos .tres.
- Se rediseñó la experiencia de usuario (UX) con un estilo visual compacto para maximizar la visibilidad de elementos en pantalla.
- Limpieza del proyecto eliminando escenas y scripts obsoletos del sistema de plantado anterior.
