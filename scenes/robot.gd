extends Path2D

@onready var path_follow = $"robot follow" # Make sure this name matches your node

@export var current_scene: String = "world"

# Optimization: Stores the last path we drew so we don't redraw it every frame
var last_path_cache: Array[Vector2] = []

func _ready() -> void:
	# Register self with the manager
	RobotManager.active_robot = self
	
	# Initial sync (draws the robot at idle position or current job position)
	sync_with_manager()

func _process(delta: float) -> void:
	# Only update progress if we are actively moving in this scene
	if RobotManager.is_busy and RobotManager.current_scene == current_scene:
		path_follow.progress_ratio = RobotManager.move_progress

func _exit_tree() -> void:
	# Clean up reference so Manager stops trying to talk to us
	if RobotManager.active_robot == self:
		RobotManager.active_robot = null

func sync_with_manager():
	# 1. Is the robot supposed to be in this scene?
	if RobotManager.current_scene == current_scene:
		visible = true
		
		# CASE A: MOVING (We have a path and are busy)
		if RobotManager.is_busy and RobotManager.current_path.size() > 0:
			# Only rebuild the curve if the path data actually changed
			if RobotManager.current_path != last_path_cache:
				rebuild_curve(RobotManager.current_path)
				last_path_cache = RobotManager.current_path.duplicate()
			
			path_follow.progress_ratio = RobotManager.move_progress
			
		# CASE B: IDLE (Not busy, just stand at the last known spot)
		else:
			curve.clear_points()
			# We add the point twice to create a "path" that is just a single dot
			var local_pos = to_local(RobotManager.last_known_position)
			curve.add_point(local_pos)
			curve.add_point(local_pos)
			path_follow.progress_ratio = 0.0
			# Reset cache so next move forces a rebuild
			last_path_cache = []

	else:
		# Robot is in another scene (Greenhouse A vs Greenhouse B)
		visible = false

func rebuild_curve(points: Array[Vector2]):
	curve.clear_points()
	
	for global_point in points:
		# Convert Global (Manager) -> Local (Visual Node)
		var local_point = to_local(global_point)
		curve.add_point(local_point)
