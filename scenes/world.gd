extends Node2D

@onready var robot = $"robot"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if Input.is_action_just_pressed("left_click"):
		var robot_pos = robot.position
		var door_pos = Vector2(488, 160)
		
		RobotManager.start_move_job(robot_pos, door_pos, "world")
		
		robot.sync_with_manager()
