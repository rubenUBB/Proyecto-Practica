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

## Commit N°19
Adición de funcionalidad de reinicio al HUD

- Se integró un botón de "Reiniciar" en la interfaz principal.
- Implementación de lógica para vaciar los lotes de plantas de ambos invernaderos de forma persistente.
- Añadida sincronización automática con la vista de gestión al reiniciar los datos.

## Commit N°20
Implementación de vista dinámica de invernaderos con carga de plantas

### Funcionamiento
* **Navegación:**

Al hacer click sobre cualquiera de los dos invernaderos en el mapa del mundo, se almacena la ruta del recurso correspondiente (gh_left.tres o gh_right.tres) en el GameManager y se cambia a la escena 
greenhouse_view.tscn
.
Un botón de regreso permite volver al mundo exterior.
* **Posicionamiento de Plantas:**

Los flowerpots se generan dinámicamente basándose en la cantidad total de plantas registradas en los PlantBatch del invernadero.
Se posicionan de derecha a izquierda, alternando entre la fila superior e inferior antes de avanzar a la siguiente columna.
Cada flowerpot muestra el sprite de la planta correspondiente según el recurso Plant asociado.
* **Expansión Dinámica:**

El invernadero base tiene capacidad para 28 plantas (14 columnas × 2 filas).
Cuando la cantidad de plantas supera esta capacidad, el invernadero se expande automáticamente hacia la izquierda, generando tiles de piso y paredes/ventanas adicionales.
* **Cámara Adaptativa:**

Los límites de movimiento de la cámara se calculan dinámicamente según el ancho del invernadero.
La cámara inicia posicionada en el extremo derecho del invernadero.
Solo permite desplazamiento dentro de los límites visibles del invernadero, evitando mostrar el fondo vacío.

### Archivos Principales
- greenhouse_view.tscn / greenhouse_view.gd: Escena y lógica del interior del invernadero
- flowerpot.tscn / flowerpot.gd: Componente reutilizable de maceta con planta
- greenhouse.gd: Script de los edificios en el mundo (detecta clicks)
- game_manager.gd: Almacena el path del invernadero actual

## Commit N°21
Implementación de lógica de recolección automática y sincronización de robot entre escenas

### GameManager
- Implementación de sistema de "pedidos activos" que gestiona el tiempo de crecimiento de las plantas.
- Cálculo de posiciones de macetas y carga de datos desde recursos `Greenhouse`.
- Lógica de `queue_plant_collection` para secuenciar el movimiento del robot: ir al invernadero, entrar, recoger planta y salir.
- Definición de puntos de entrada/salida y rutas para el invernadero izquierdo.

### RobotManager
- Soporte para cambio de escenas mediante `register_robot` y `unregister_robot`.
- Persistencia de la `last_known_position` para mantener la continuidad del movimiento entre escenas.

### Greenhouse
- Expansión dinámica del tamaño de la habitación (TileMap) basada en la cantidad de macetas necesarias.
- Lógica de inicialización que detecta el recurso a cargar y registra el robot presente en la escena.

### Otros
- Actualización de `Plant` resource con `sprite_coord` para el manejo de frames de animación.
- Configuración de inputs (click derecho) en `project.godot`.
