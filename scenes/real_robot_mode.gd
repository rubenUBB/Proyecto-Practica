extends CanvasLayer

const INVENTORY_VIEW_SCENE = preload("res://scenes/inventory_view.tscn")
const ROBOT_MENU_SCENE = preload("res://scenes/robot_menu.tscn")

@onready var main_panel: Control       = %MainPanel
@onready var ip_input: LineEdit        = %IPInput
@onready var port_input: LineEdit      = %PortInput
@onready var listen_port_input: LineEdit = %ListenPortInput
@onready var connection_status: Label  = %ConnectionStatus
@onready var state_value: Label        = %StateValue
@onready var queue_value: Label        = %QueueValue

func _ready() -> void:
	HUD.visible = false
	ip_input.text         = UDPClient.target_ip
	port_input.text       = str(UDPClient.target_port)
	listen_port_input.text = str(UDPClient.listen_port)
	UDPClient.queue_changed.connect(_update_comms_status)
	_update_status_label()
	_update_comms_status()

func _on_apply_button_pressed() -> void:
	var new_ip     = ip_input.text.strip_edges()
	var new_port   = port_input.text.strip_edges().to_int()
	var new_listen = listen_port_input.text.strip_edges().to_int()

	if new_ip.is_empty() or new_port <= 0 or new_port > 65535:
		connection_status.text     = "IP o puerto de envío inválidos."
		connection_status.modulate = Color(1.0, 0.4, 0.4)
		return
	if new_listen <= 0 or new_listen > 65535:
		connection_status.text     = "Puerto de escucha inválido."
		connection_status.modulate = Color(1.0, 0.4, 0.4)
		return

	UDPClient.target_ip   = new_ip
	UDPClient.target_port = new_port
	if new_listen != UDPClient.listen_port:
		UDPClient.listen_port = new_listen
		UDPClient.restart_listen()
	UDPClient.save_config()
	_update_status_label()

func _on_stop_button_pressed() -> void:
	UDPClient.send_stop()
	connection_status.text     = "PARADA enviada al robot."
	connection_status.modulate = Color(1.0, 0.6, 0.1)

func _send_manual_motion(code: int, label: String) -> void:
	UDPClient.send_manual_command(code)
	connection_status.text = "Comando manual enviado: %s (%d)" % [label, code]
	connection_status.modulate = Color(0.6, 0.85, 1.0)

func _on_move_forward_button_pressed() -> void:
	_send_manual_motion(1, "adelante")

func _on_move_back_button_pressed() -> void:
	_send_manual_motion(2, "atras")

func _on_turn_right_button_pressed() -> void:
	_send_manual_motion(3, "giro derecha")

func _on_turn_left_button_pressed() -> void:
	_send_manual_motion(4, "giro izquierda")

func _on_manual_stop_button_pressed() -> void:
	_send_manual_motion(0, "detener")

func _update_status_label() -> void:
	connection_status.text     = "Destino: %s:%d  |  Escucha: %d" % [
		UDPClient.target_ip, UDPClient.target_port, UDPClient.listen_port]
	connection_status.modulate = Color(0.4, 1.0, 0.55)

func _update_comms_status() -> void:
	var state_names = {
		UDPClient.State.IDLE:         "IDLE",
		UDPClient.State.WAITING_ACK:  "ESPERANDO ACK",
		UDPClient.State.WAITING_DONE: "ESPERANDO DONE"
	}
	state_value.text = state_names.get(UDPClient.state, "?")
	queue_value.text = str(UDPClient.task_queue.size())

func _on_back_button_pressed() -> void:
	if UDPClient.queue_changed.is_connected(_update_comms_status):
		UDPClient.queue_changed.disconnect(_update_comms_status)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _on_inventory_button_pressed() -> void:
	if get_tree().root.has_node("InventoryView"):
		return
	var inv = INVENTORY_VIEW_SCENE.instantiate()
	inv.name = "InventoryView"
	get_tree().root.add_child(inv)
	main_panel.hide()
	inv.tree_exited.connect(func(): main_panel.show())

func _on_robot_menu_button_pressed() -> void:
	if get_tree().root.has_node("RobotMenu"):
		return
	var menu = ROBOT_MENU_SCENE.instantiate()
	menu.name = "RobotMenu"
	get_tree().root.add_child(menu)
	main_panel.hide()
	menu.tree_exited.connect(func(): main_panel.show())

