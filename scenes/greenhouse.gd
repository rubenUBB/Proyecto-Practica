extends Node2D

enum GH {LEFT, RIGHT}
@export var greenhouse_side:GH

var mouse:bool = false

func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if mouse and Input.is_action_just_pressed("left_click"):
		# go to the respective greenhpuse scene, loading the greenhouse data
		pass


func _on_click_area_mouse_entered() -> void:
	mouse = true
func _on_click_area_mouse_exited() -> void:
	mouse = false
