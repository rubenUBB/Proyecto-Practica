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

## Commit N°22
Refactorización del sistema de cosecha y entrega visual con correcciones de navegación

### Cosecha (Harvest)
- Implementación de orden de cosecha directo (First-In-First-Out) desde el índice 0.
- Sistema de `batch_harvest_offsets` para rastrear plantas cosechadas en la sesión actual sin eliminar los lotes inmediatamente.
- Eliminación diferida de lotes vacíos al recargar la escena para mantener la estabilidad visual.

### Entrega Visual (Delivery)
- Secuencia completa de entrega en el invernadero de destino:
    1.  Entrada del robot.
    2.  Instanciación de maceta vacía en la siguiente posición disponible.
    3.  Caminata hacia la maceta y llenado visual (aparición de la planta).
    4.  Salida del robot hacia el mundo exterior.

### Correcciones Técnicas
- **Glitch de Posición**: Solución al "parpadeo" del robot al cambiar de escena (World <-> Greenhouse) mediante la pre-sincronización de `last_known_position` y `current_scene` durante la espera de transición.
- **Navegación**: Corrección de las coordenadas de la puerta interior del invernadero derecho (`GH_RIGHT_DOOR_INSIDE`) para coincidir con la distribución del mapa.
- **GameManager**: Nuevas funciones auxiliares `calculate_next_free_pos` y `cleanup_and_reset_greenhouse`.

## Commit N°23
Agregar menu del robot y ajustes de tiempos/limpieza de batches

- Nuevo menu de robot con inventario por casillas, colores por batch y semanas restantes
- Traslado manual con click derecho y confirmacion con Aceptar
- Semanas = 10s y preservacion de tiempos al editar invernadero
- Limpieza persistente de batches vacios al abrir gestion
- Ajustes de HUD y UI relacionados

## Commit N°24
Implementación de sistema de transporte visual en el robot

- Se añadió un componente visual `Flowerpot` a la escena del robot.
- El robot ahora muestra de forma persistente una maceta sobre su cabeza.
- Al recoger una planta en el invernadero de origen, la planta (sprite) correspondiente aparece dentro de la maceta del robot.
- Al entregar la planta en el invernadero de destino, la planta desaparece de la maceta del robot.
- Integración de estado persistente de `carried_plant` en `RobotManager` para evitar que la planta visual desaparezca durante las transiciones entre escenas (World <-> Greenhouse).
- Se añadieron variables exportadas `carrying_pot_offset` y `carrying_pot_z_index` al robot para permitir ajustes finos de posicionamiento desde el editor.
