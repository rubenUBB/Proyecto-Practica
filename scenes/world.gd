extends Node2D

@onready var robot = $"robot"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if GameManager.plants.is_empty():
		call_deferred("show_initial_form")

func show_initial_form():
	HUD.show_form()
