extends CanvasLayer

@onready var buttons_container: HBoxContainer = %ButtonsContainer

const INVENTORY_VIEW_SCENE = preload("res://scenes/inventory_view.tscn")

func _on_open_inventory_button_pressed() -> void:
	show_inventory()

func show_inventory() -> void:
	if has_node("InventoryView"): return
	
	var inv = INVENTORY_VIEW_SCENE.instantiate()
	inv.name = "InventoryView"
	add_child(inv)
	
	buttons_container.hide()
	inv.tree_exited.connect(_on_menu_closed)

func _on_menu_closed():
	buttons_container.show()
