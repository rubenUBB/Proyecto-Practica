extends Path2D

@onready var path_follow = $"robot follow"

@export var current_scene: String = "world"

func _ready() -> void:
	sync_with_manager()

func _process(delta: float) -> void:
	if RobotManager.is_moving and RobotManager.current_scene == current_scene:
		path_follow.progress_ratio = RobotManager.current_progress

func sync_with_manager():
	# Only draw if the robot is actually in this specific greenhouse
	if RobotManager.current_scene == current_scene:
		
		# 1. Get the GLOBAL points from the Manager
		var global_start = RobotManager.current_start_point
		var global_end = RobotManager.current_end_point
		
		# 2. Convert them to LOCAL coordinates relative to this node
		var local_start = to_local(global_start)
		var local_end = to_local(global_end)
		
		# 3. Draw the path using local points
		curve.clear_points()
		curve.add_point(local_start)
		curve.add_point(local_end)
		
		# 4. Set initial position
		path_follow.progress_ratio = RobotManager.current_progress
		visible = true
	else:
		visible = false
