extends Node2D

@onready var robot = $"robot"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var gh_left = load("res://resources/Greenhouse/gh_left.tres") as Greenhouse
	if gh_left and gh_left.plant_batches.is_empty():
		call_deferred("show_initial_inventory")

func show_initial_inventory():
	HUD.show_inventory()
