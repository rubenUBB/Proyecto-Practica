extends Path2D

@onready var path_follow = $"robot follow"

@export var current_scene: String = "world"

func _ready() -> void:
	sync_with_manager()

func _process(delta: float) -> void:
	if RobotManager.is_moving and RobotManager.current_scene == current_scene:
		path_follow.progress_ratio = RobotManager.current_progress

func sync_with_manager():
	if RobotManager.current_scene == current_scene:
		var global_start = RobotManager.current_start_point
		var global_end = RobotManager.current_end_point
		var local_start = to_local(global_start)
		var local_end = to_local(global_end)
		var local_corner = Vector2(local_end.x, local_start.y)
		
		curve.clear_points()
		curve.add_point(local_start)
		
		if local_start.x != local_end.x and local_start.y != local_end.y:
			curve.add_point(local_corner)
		
		curve.add_point(local_end)
		
		# 4. Set initial position
		path_follow.progress_ratio = RobotManager.current_progress
		visible = true
	else:
		visible = false
