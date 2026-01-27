extends Path2D

@onready var path_follow = $"robot follow"

@export var current_scene: String = "world"

func _ready() -> void:
	GameManager.robot = self
	
	sync_with_manager()

func _process(delta: float) -> void:
	if RobotManager.is_moving and RobotManager.current_scene == current_scene:
		path_follow.progress_ratio = RobotManager.current_progress

func _exit_tree() -> void:
	if GameManager.robot == self:
		GameManager.robot = null

func sync_with_manager():
	if RobotManager.current_scene == current_scene:
		# 1. Clear old line
		curve.clear_points()
		
		# 2. Loop through ALL points in the Manager's list
		for global_point in RobotManager.current_path:
			# Convert Global -> Local
			var local_point = to_local(global_point)
			
			# Add to the curve
			curve.add_point(local_point)
			
		# 3. Set position
		path_follow.progress_ratio = RobotManager.current_progress
		visible = true
	else:
		visible = false
