extends Node2D

enum GH {LEFT, RIGHT}
@export var greenhouse_side: GH

var mouse_over: bool = false

const GH_PATHS = {
	GH.LEFT: "res://resources/Greenhouse/gh_left.tres",
	GH.RIGHT: "res://resources/Greenhouse/gh_right.tres"
}

func _ready() -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	if mouse_over and event.is_action_pressed("left_click"):
		var path = GH_PATHS[greenhouse_side]
		GameManager.open_greenhouse(path)

func _on_click_area_mouse_entered() -> void:
	mouse_over = true

func _on_click_area_mouse_exited() -> void:
	mouse_over = false
