extends CanvasLayer

const INVENTORY_VIEW_SCENE = preload("res://scenes/inventory_view.tscn")
const ROBOT_MENU_SCENE = preload("res://scenes/robot_menu.tscn")

@onready var main_panel: Control = %MainPanel
@onready var ip_input: LineEdit = %IPInput
@onready var port_input: LineEdit = %PortInput
@onready var connection_status: Label = %ConnectionStatus

func _ready() -> void:
	HUD.visible = false
	# Show current UDPClient config
	ip_input.text = UDPClient.target_ip
	port_input.text = str(UDPClient.target_port)
	_update_status_label()

func _on_apply_button_pressed() -> void:
	var new_ip = ip_input.text.strip_edges()
	var new_port = port_input.text.strip_edges().to_int()
	if new_ip.is_empty() or new_port <= 0 or new_port > 65535:
		connection_status.text = "IP o puerto inválidos."
		connection_status.modulate = Color(1.0, 0.4, 0.4)
		return
	UDPClient.target_ip = new_ip
	UDPClient.target_port = new_port
	UDPClient.save_config()
	_update_status_label()

func _update_status_label() -> void:
	connection_status.text = "Destino: %s:%d" % [UDPClient.target_ip, UDPClient.target_port]
	connection_status.modulate = Color(0.4, 1.0, 0.55)

func _on_back_button_pressed() -> void:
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
