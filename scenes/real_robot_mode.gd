extends CanvasLayer

const INVENTORY_VIEW_SCENE = preload("res://scenes/inventory_view.tscn")
const ROBOT_MENU_SCENE = preload("res://scenes/robot_menu.tscn")

@onready var main_panel: Control = %MainPanel

func _ready() -> void:
	HUD.visible = false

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
