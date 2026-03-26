extends CanvasLayer

func _ready() -> void:
	HUD.visible = false

func _on_sim_button_pressed() -> void:
	GameManager.switch_mode(GameManager.AppMode.SIMULATION)
	HUD.visible = true
	get_tree().change_scene_to_file("res://scenes/world.tscn")

func _on_real_robot_button_pressed() -> void:
	GameManager.switch_mode(GameManager.AppMode.REAL_ROBOT)
	get_tree().change_scene_to_file("res://scenes/real_robot_mode.tscn")
