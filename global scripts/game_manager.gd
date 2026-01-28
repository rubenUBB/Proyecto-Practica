extends Node

var robot: Path2D = null
var plants: Array = []

var start_to_gh_right: Array[Vector2] = [
	Vector2(328, 336),
	Vector2(328, 200),
	Vector2(488, 200),
	Vector2(488, 160)
]
var gh_right_to_gh_left: Array[Vector2] = [
	Vector2(488, 160),
	Vector2(488, 200),
	Vector2(152, 200),
	Vector2(152, 160)
]

func _ready() -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("left_click") and robot != null:
		RobotManager.start_move_job(gh_right_to_gh_left, "world")
		
		robot.sync_with_manager()
