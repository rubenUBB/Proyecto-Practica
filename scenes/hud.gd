extends CanvasLayer

@onready var buttons_container: HBoxContainer = %ButtonsContainer

const INVENTORY_VIEW_SCENE = preload("res://scenes/inventory_view.tscn")
const ROBOT_MENU_SCENE = preload("res://scenes/robot_menu.tscn")

func _on_open_inventory_button_pressed() -> void:
	show_inventory()

func _on_open_robot_menu_button_pressed() -> void:
	show_robot_menu()

func show_inventory() -> void:
	if has_node("InventoryView"): return
	
	var inv = INVENTORY_VIEW_SCENE.instantiate()
	inv.name = "InventoryView"
	add_child(inv)
	
	buttons_container.hide()
	inv.tree_exited.connect(_on_menu_closed)

func show_robot_menu() -> void:
	if has_node("RobotMenu"): return
	
	var menu = ROBOT_MENU_SCENE.instantiate()
	menu.name = "RobotMenu"
	add_child(menu)
	
	buttons_container.hide()
	menu.tree_exited.connect(_on_menu_closed)

func _on_reset_button_pressed() -> void:
	_clear_gh(GameManager.gh_left_data.resource_path)
	_clear_gh(GameManager.gh_right_data.resource_path)
	print("Progreso reiniciado: Invernaderos vaciados.")
	
	# Optional: If the inventory is open, we might want to refresh it or close it.
	# For now, let's just emit a signal or reload the scene if needed.
	# But since it's a simple reset, clearing resources is enough.
	if has_node("InventoryView"):
		get_node("InventoryView").load_data()

func _clear_gh(path: String):
	var gh = load(path) as Greenhouse
	if gh:
		gh.plant_batches.clear()
		ResourceSaver.save(gh, path)

func _on_menu_closed():
	buttons_container.show()

func _on_main_menu_button_pressed() -> void:
	HUD.visible = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
