extends Node2D

enum GH {LEFT, RIGHT}
@export var greenhouse_side: GH

var mouse: bool = false

func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	if mouse and event.is_action_pressed("left_click"):
		# go to the respective greenhpuse scene, loading the greenhouse data
		pass


func _on_click_area_mouse_entered() -> void:
	mouse = true
func _on_click_area_mouse_exited() -> void:
	mouse = false
