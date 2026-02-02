extends Node2D

@export_file("*.tres") var greenhouse_resource_path: String

var mouse_inside: bool = false

func _unhandled_input(event: InputEvent) -> void:
	if mouse_inside and event.is_action_pressed("left_click"):
		open_detailed_view()

func open_detailed_view():
	if greenhouse_resource_path == "":
		print("Error: No se ha asignado una ruta de recurso al invernadero.")
		return
		
	GameManager.current_greenhouse_path = greenhouse_resource_path
	get_tree().change_scene_to_file("res://scenes/greenhouse_view.tscn")

func _on_click_area_mouse_entered() -> void:
	mouse_inside = true
	# Opcional: Podrías añadir un efecto visual aquí, como un brillo
	modulate = Color(1.2, 1.2, 1.2)

func _on_click_area_mouse_exited() -> void:
	mouse_inside = false
	modulate = Color(1, 1, 1)
