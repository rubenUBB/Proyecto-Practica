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
Sistema de identificación de casillas, selector de destino y panel de logs en menú del robot

### Sistema de casillas (A-1, B-1, A-2...)
- Implementación de nomenclatura de casillas: fila A = superior, fila B = inferior, numeradas de derecha a izquierda desde la puerta.
- Fórmula de conversión bidireccional entre índice de maceta y slot ID (`parse_slot_id`, `slot_id_to_index`, `index_to_slot_id`, `position_to_slot_id`, `slot_id_to_position`).
- Adición de `assigned_slot_index` en `PlantBatch` para permitir fijar lotes a casillas específicas.
- Nueva función `get_next_free_slot_id` y `find_batch_at_slot`.
- `calculate_next_free_pos` actualizado para respetar casillas fijadas.
- `check_and_expand_room` en `greenhouse.gd` actualizado para considerar `assigned_slot_index` y `min_required_columns`.

### API de traslado
- Nueva función `queue_plant_transfer(origin_gh, source_slot_id, dest_gh, dest_slot_id)` como punto de entrada de alto nivel.
- `queue_plant_collection` extendido con parámetro opcional `dest_slot_id`.
- `add_plant_to_greenhouse` extendido con parámetro `at_slot_index` para soporte de casilla fija.
- `transfer_log: Array[Dictionary]` en GameManager para rastrear traslados despachados al robot (incluye `plant_name`, `plant_icon`, `source_slot_id`, `dest_slot_id`, `batch_ref`).
- Entrada del `transfer_log` eliminada automáticamente al recoger la planta en `remove_plant_from_batch`.

### Selector de casilla específica en menú del robot
- Menú contextual con dos opciones: "Trasladar (primer espacio libre)" y "Trasladar a casilla específica...".
- Panel de selección con botones de fila (A/B) y SpinBox de columna, validación en tiempo real y estado visible de la casilla destino.
- Flujo "pendiente primero": confirmar el selector no despacha al robot sino que almacena en `pending_specific_slots`; el despacho ocurre al presionar Aceptar.
- `_update_picker_status` bloquea casillas ya ocupadas o ya reservadas en `pending_specific_slots`.

### Panel de logs de traslados
- Columna derecha en el menú del robot con lista compacta de traslados (fuente 10px, íconos 14×14).
- Función `_rebuild_log_list()` reconstruye la lista en tiempo real tras cada cambio de estado.
- Plantas ya despachadas al robot omitidas del grid de casillas y mostradas solo en los logs.
- Estados visuales: **Pendiente** (naranja, aún no aceptado), **Despachado** (azul, robot en camino), **Madura ✓** (verde), **X sem.** (amarillo).
- Logs ordenados: despachados primero, luego pendientes, luego sin marcar; dentro de cada grupo, menor tiempo restante arriba.

### Comportamiento del botón Aceptar
- Al presionar Aceptar ya no se cierra el menú; en su lugar se despachan los traslados, se reconstruye el grid (ocultando las casillas enviadas) y se actualizan los logs.
- El menú permanece abierto para permitir encolar más traslados en la misma sesión.
Implementación de sistema de transporte visual en el robot

- Se añadió un componente visual `Flowerpot` a la escena del robot.
- El robot ahora muestra de forma persistente una maceta sobre su cabeza.
- Al recoger una planta en el invernadero de origen, la planta (sprite) correspondiente aparece dentro de la maceta del robot.
- Al entregar la planta en el invernadero de destino, la planta desaparece de la maceta del robot.
- Integración de estado persistente de `carried_plant` en `RobotManager` para evitar que la planta visual desaparezca durante las transiciones entre escenas (World <-> Greenhouse).
- Se añadieron variables exportadas `carrying_pot_offset` y `carrying_pot_z_index` al robot para permitir ajustes finos de posicionamiento desde el editor.

## Commit N°25
Pantalla de selección de modo y soporte para robot real

### Menú principal
- Nueva escena inicial `main_menu.tscn` reemplaza a `world.tscn` como punto de entrada del proyecto.
- Dos botones: **Simulación** (entra al juego como antes) y **Robot Real** (entra al panel de control del robot real).

### Modo Robot Real (`real_robot_mode.tscn`)
- Panel izquierdo con botones **Gestión Invernaderos** y **Menú Robot** — instancian las mismas escenas que el modo simulación.
- Los menús se abren añadiéndose al `root` del árbol de escenas para evitar problemas de coordenadas con `CanvasLayer` anidados.
- Panel derecho con placeholder de **Conexión UDP** preparado para la futura comunicación con el robot físico.
- Botón **← Menú Principal** para volver al selector de modo.

### Sistema de modos en GameManager
- Nuevo `enum AppMode { SIMULATION, REAL_ROBOT }` y variable `app_mode`.
- Función `switch_mode(new_mode)`: intercambia los recursos activos de invernadero, limpia el estado de sesión (batches, transfer_log, offsets) y recarga los datos del modo correspondiente.
- Modo simulación usa `gh_left.tres` / `gh_right.tres`; modo robot real usa `gh_left_real.tres` / `gh_right_real.tres` (recursos independientes y persistentes).
- `switch_mode` es llamado desde el menú principal antes de cargar cada escena.

### Separación de datos por modo
- Creados recursos vacíos `gh_left_real.tres` y `gh_right_real.tres` para el modo robot real.
- `inventory_view.gd` actualizado para leer el path de `GameManager.gh_left_data.resource_path` / `gh_right_data.resource_path` en vez de constantes hardcodeadas, garantizando que siempre opere sobre los datos del modo activo.
- Reset del HUD (`hud.gd`) también actualizado para usar los paths dinámicos.

### Botón volver al menú principal en simulación
- Agregado botón **← Menú Principal** al HUD del modo simulación.
- Al presionarlo, oculta el HUD y navega a `main_menu.tscn`.

## Commit N°26
Comunicación UDP con robot real

### Nuevo autoload `UDPClient` (`global scripts/udp_client.gd`)
- Gestiona el envío de comandos al robot real mediante el protocolo UDP.
- Variables configurables `target_ip` y `target_port` (valores por defecto: `192.168.1.100:5005`).
- Función `send_transfer(source_slot_id, dest_slot_id)`: convierte el formato interno de casillas (`A-1`, `B-12`) al formato de wire (`A01`, `B12`) y envía el paquete.
- Formato del mensaje: `"[origen]:[destino]"`, por ejemplo `"A01:B03"`.
- Registrado como autoload en `project.godot`.

### Integración en `GameManager.queue_plant_transfer`
- Al despachar un traslado en modo `REAL_ROBOT`, se llama a `UDPClient.send_transfer` en vez de mover el robot simulado.
- Si no se especificó casilla de destino, se resuelve automáticamente con `get_next_free_slot_id`.
- El traslado se registra en `transfer_log` para que la UI lo refleje igualmente.
- En modo `SIMULATION` el comportamiento es idéntico al anterior (sin cambios).

## Commit N°27
Correcciones y mejoras al sistema UDP del modo robot real

### Corrección: traslados automáticos no enviaban mensaje UDP
- Los traslados automáticos ("primer espacio libre") llamaban directamente a `queue_plant_collection`, saltando `queue_plant_transfer` y por tanto nunca enviaban el mensaje UDP.
- Corregido en `robot_menu.gd`: ahora ambos flujos (automático y específico) van por `queue_plant_transfer`, que es el punto único de despacho.

### Configuración de IP/Puerto en la UI del modo real
- Reemplazado el placeholder de "Próximamente" por campos funcionales en el panel derecho de `real_robot_mode.tscn`.
- Campo **IP** (LineEdit) y campo **Puerto** (LineEdit) con valores pre-rellenados desde `UDPClient`.
- Botón **Aplicar** con validación: rechaza IP vacía o puerto fuera del rango 1-65535, muestra estado en rojo/verde.

### Persistencia de IP y Puerto (`udp_client.gd`)
- Al iniciar, `UDPClient` carga `user://udp_config.cfg` si existe, restaurando la última configuración guardada.
- Al presionar Aplicar, se llama `UDPClient.save_config()` que persiste los valores en `user://udp_config.cfg`.
- Los valores sobreviven a reinicios del proyecto hasta que el usuario los cambie nuevamente.

### Botón del menú robot en modo real
- En modo `REAL_ROBOT` el texto del botón principal cambia de **"ACEPTAR"** a **"ENVIAR"**.

## Commit N°28
Protocolo UDP completo con máquina de estados, cola de tareas y UI de estado

### `udp_client.gd` — reescritura completa
- **Máquina de estados**: `IDLE → WAITING_ACK → WAITING_DONE → IDLE` (o error).
- **Cola de tareas** (`task_queue`): los traslados se encolan y se procesan de uno en uno.
- **ACK con reintentos**: timeout de 3 s, máximo 3 intentos → emite `connection_error`.
- **DONE con timeout**: 60 s esperando confirmación de tarea completada → emite `task_error("timeout")`.
- **Manejo de ERR**: el robot puede responder `ERR:<id>:<motivo>` → emite `task_error(id, motivo)`.
- **Parada de emergencia** (`send_stop()`): envía `"STOP"`, limpia cola y resetea estado.
- **Dos sockets** separados: `_send_socket` (envío) + `_listen_socket` (recepción en `listen_port`).
- **Señales**: `ack_received`, `task_done`, `task_error`, `connection_error`, `queue_changed`.
- **API pública**: `enqueue_transfer()`, `clear_queue()`, `retry_current_task()`, `send_stop()`, `restart_listen()`, `save_config()`.
- Eliminado `send_transfer()` y la función `_to_wire()` duplicada del código anterior.

### `game_manager.gd`
- `_ready()`: conecta señales `task_done`, `task_error`, `connection_error` de `UDPClient`.
- `queue_plant_transfer` (modo REAL_ROBOT): usa `enqueue_transfer()` en lugar de `send_transfer()`; añade `cmd_id` y `status: "queued"` al `transfer_log`.
- Nuevos handlers: `_on_robot_task_done` elimina la entrada del log; `_on_robot_task_error` / `_on_robot_connection_error` marcan `status: "error"` con motivo.

### `real_robot_mode.gd` / `real_robot_mode.tscn`
- Nuevo campo **Puerto escucha** (ListenPortInput): permite cambiar el puerto UDP de recepción; al aplicar llama `UDPClient.restart_listen()`.
- **Estado actual** (StateValue): muestra `IDLE / ESPERANDO ACK / ESPERANDO DONE` en tiempo real, conectado a `queue_changed`.
- **En cola** (QueueValue): número de tareas pendientes.
- **Botón PARADA DE EMERGENCIA**: llama `UDPClient.send_stop()` e informa al usuario.
- `_update_status_label()` ahora muestra IP, puerto de envío y puerto de escucha.

## Commit N°29
Rediseño de arquitectura UDP, unificación de flujos de transferencia y controles manuales del robot

### Arquitectura UDP — Socket único bidireccional
- **Refactorización crítica**: reemplazo de dual-socket (`_send_socket` + `_listen_socket` con puertos efímeros) por socket único (`_socket`) vinculado a `listen_port`.
- **Motivo**: En UDP, el robot responde al puerto de origen del paquete recibido. Con puerto efímero en `_send_socket`, las respuestas llegaban a ese puerto, no a `listen_port`, causando pérdida de mensajes.
- **Solución**: Socket único escucha en `listen_port` (ej: 5006) y envía desde ese mismo puerto → robot responde al correcto, ambas direcciones funcionan.
- **Impacto en `UDPClient`**:
  - Variable `_socket` única (PacketPeerUDP) en lugar de dos sockets separados.
  - `_initialize_listen()`: vincula socket a `listen_port` una sola vez.
  - `_send_raw()`: envía a través del socket vinculado.
  - `_receive_loop()`: recibe en el mismo socket vinculado.

### Unificación de flujos de transferencia de plantas
- **Problema anterior**: plantas maduras iban directamente a `queue_plant_collection` sin pasar por `queue_plant_transfer`, omitiendo el despacho UDP en modo `REAL_ROBOT`.
- **Solución**: Nueva API unificada `queue_plant_transfer(origin_gh, source_slot_id, dest_gh, dest_slot_id)` como punto de entrada único.
- **`process_harvest_queue()`** en `game_manager.gd`: redirige plantas maduras a través de `queue_plant_transfer(..., "")` → destino se resuelve automáticamente.
- **`queue_plant_collection()`**: ahora es un wrapper interno que llama a `queue_plant_transfer` con parámetros de greenhouse.
- **Impacto**: todos los traslados (maduro, manual automático, manual específico) ahora garantizan:
  - Registro en `transfer_log` con `origin_gh`, `dest_gh`, `cmd_id`.
  - Envío UDP correcto en modo `REAL_ROBOT`.
  - Almacenamiento persistente de batch y destino para reconciliación post-DONE.

### Handler DONE con mutación de datos real
- **Problema anterior**: DONE solo eliminaba el traslado del UI (transfer_log), sin mover físicamente la planta entre invernaderos.
- **Nueva función**: `_apply_real_transfer_done(entry: Dictionary)` en `game_manager.gd`:
  1. Decrem enta cantidad de la planta en batch origen.
  2. Incrementa `batch_harvest_offsets[origin_gh_index]` para evitar duplicados visuales.
  3. Llama `add_plant_to_greenhouse(dest_gh, plant_res, dest_slot_index)` para instanciar planta en destino.
  4. Persiste ambos recursos (gh_left/right) vía `ResourceSaver`.
  5. Emite señales de actualización UI.
- **En `_on_robot_task_done(cmd_id)`**: busca entrada en `transfer_log` y ejecuta `_apply_real_transfer_done()` antes de registrar completed.
- **Resultado**: DONE ahora sincroniza estado de datos con estado visual — plantas se trasladan realmente entre invernaderos.

### Logs separados de pendiente y completado
- **Nueva estructura en `game_manager.gd`**: `completed_transfer_log: Array[Dictionary]` (últimas 100 entradas, rotadas).
- **Rediseño de `robot_menu.tscn`**:
  - Contenedor superior: "Traslados Pendientes" (2:1 stretch) — muestra en 3 secciones ordenadas:
    1. **Despachados**: traslados en `transfer_log` (ya enviados al robot, color azul).
    2. **Locales**: selecciones pendientes de usuario en grid de casillas (pendiente_slots + pendiente_specific_slots, naranja).
    3. **Programados**: plantas listas por tiempo (`active_batch` con status READY, amarillo).
  - Contenedor inferior: "Traslados Completados" (1:1 stretch) — lista `completed_transfer_log` con estilo verde.
  - Separador visual entre ambas secciones.
- **`robot_menu.gd` actualizado**:
  - `_rebuild_log_list()`: construye ambas listas desde 3 fuentes de datos.
  - Ordenamiento: sort_key (0=despachado, 1=local, 2=programado), luego por `weeks_left` ascendente.
  - Evita duplicados ocultando locales si ya están en despachados, y ocultando programados si ya están en locales.
  - `_compute_udp_status(entry)` ahora genera estado más específico: "en_cola", "esperando_ack", "esperando_done", "error:motivo", "completado".

### Controles manuales del robot (códigos 0-4)
- **Nueva función en `udp_client.gd`**: `send_manual_command(command_code: int)`.
  - Valida rango 0-4, envía como string simple ("0", "1", ..., "4").
  - No usa máquina de estados ni cola — envía directo sin esperar respuesta (fire-and-forget).
- **Wire format** para controles manuales:
  - `"1"`: Adelante (forward)
  - `"2"`: Atrás (backward)
  - `"3"`: Derecha (turn right)
  - `"4"`: Izquierda (turn left)
  - `"0"`: Detener (stop/emergency — recomendado para pruebas de movimiento)
- **UI en `real_robot_mode.tscn`**:
  - Nueva sección **ManualGrid** (GridContainer, 2 columnas) bajo panel izquierdo con 5 botones:
    - `MoveForwardButton`: código 1, etiqueta "Adelante"
    - `MoveBackButton`: código 2, etiqueta "Atrás"
    - `TurnLeftButton`: código 4, etiqueta "Izquierda"
    - `TurnRightButton`: código 3, etiqueta "Derecha"
    - `ManualStopButton`: código 0, etiqueta "Detener" (texto naranja para destacar)
  - Todos los botones conectados a handlers respectivos en `real_robot_mode.gd`.
- **`real_robot_mode.gd` actualizado**:
  - Nuevos handlers: `_on_move_forward_button_pressed()`, `_on_move_back_button_pressed()`, `_on_turn_left_button_pressed()`, `_on_turn_right_button_pressed()`, `_on_manual_stop_button_pressed()`.
  - Helper `_send_manual_motion(code: int, label: String)`: encapsula llamada a `send_manual_command()` y actualiza etiqueta de estado visual.

### Archivos modificados
- `global scripts/udp_client.gd`: socket único bidireccional, `send_manual_command(0-4)`.
- `global scripts/game_manager.gd`: `completed_transfer_log`, `_apply_real_transfer_done()`, unificación flujos en `queue_plant_transfer`, `process_harvest_queue`.
- `scenes/robot_menu.gd`: capas pendiente/completado, 3-secciones ordenadas, evita duplicados.
- `scenes/robot_menu.tscn`: dos ScrollContainers (pending 2:1, completed 1:1) con headers separados.
- `scenes/real_robot_mode.gd`: 5 handlers manuales, `_send_manual_motion()`, `_update_comms_status()`.
- `scenes/real_robot_mode.tscn`: sección ManualGrid con 5 botones (Adelante, Atrás, Izquierda, Derecha, Detener).

### Validación
- ✅ No errores de sintaxis GDScript en archivos modificados.
- ✅ All signal connections en .tscn files válidas.
- ✅ Códigos manuales 0-4 validan rango y envían correctamente.

## Commit N°30
Creación de la carpeta `robot scripts` para guardar el código que se implementará en el robot

- Se agregó solo el script `robot_esp32_bridge.ino` que se debe cargar en el esp32 (DualMCU)

## Commit N°31
Adición del script de control para la placa Arduino

- Se agregó el script `robot_arduino.ino` a la carpeta `robot scripts`.
- Este script implementa la lógica de movimiento, control de motores mediante interrupciones y la comunicación Serial con el ESP32.
