extends Path2D

@onready var path_follow = $"robot follow" # Make sure this name matches your node

@export var current_scene: String = "world"

# Optimization: Stores the last path we drew so we don't redraw it every frame
var last_path_cache: Array[Vector2] = []

var flowerpot_scene: PackedScene = preload("res://scenes/flowerpot.tscn")
var carried_pot: Node2D = null

@export var carrying_pot_offset: Vector2 = Vector2(0, -25)
@export var carrying_pot_z_index: int = 1

func _ready() -> void:
	print("[Robot] _ready() called")
	print("[Robot] Initial current_scene value: ", current_scene)
	
	# Instantiate carried pot
	carried_pot = flowerpot_scene.instantiate()
	carried_pot.visible = true
	carried_pot.position = carrying_pot_offset
	carried_pot.z_index = carrying_pot_z_index
	path_follow.add_child(carried_pot)
	# initially hide the plant inside
	if carried_pot.has_node("crop"):
		carried_pot.get_node("crop").visible = false
	
	# Dynamically determine scene name based on parent greenhouse (if in greenhouse scene)
	var parent = get_parent()
	print("[Robot] Parent node: ", parent.name if parent else "null")
	
	# Try to access gh_data directly (it's a script variable, not a node property)
	if parent and parent.get("gh_data"):
		var gh_data = parent.get("gh_data")
		print("[Robot] Parent has gh_data: ", gh_data)
		
		# Check if greenhouse_location exists
		if gh_data and "greenhouse_location" in gh_data and gh_data.greenhouse_location != null:
			print("[Robot] gh_data.greenhouse_location = ", gh_data.greenhouse_location)
			if gh_data.greenhouse_location == Greenhouse.GhLocation.Left:
				current_scene = "greenhouse_left"
			else:
				current_scene = "greenhouse_right"
			print("[Robot] Dynamically set scene to: ", current_scene)
		else:
			# Fallback: detect from GameManager.current_greenhouse_path
			var path = GameManager.current_greenhouse_path
			print("[Robot] No greenhouse_location, using path: ", path)
			if "left" in path.to_lower():
				current_scene = "greenhouse_left"
			elif "right" in path.to_lower():
				current_scene = "greenhouse_right"
			else:
				# Keep current value
				print("[Robot] Could not detect from path, keeping: ", current_scene)
			print("[Robot] Scene detected from path: ", current_scene)
	else:
		print("[Robot] Parent has no gh_data, keeping current_scene = ", current_scene)
	
	print("[Robot] Final current_scene = ", current_scene)
	print("[Robot] RobotManager.current_scene = ", RobotManager.current_scene)
	
	# Register self with the manager
	RobotManager.register_robot(current_scene, self)
	
	# Initial sync (draws the robot at idle position or current job position)
	sync_with_manager()

func _exit_tree() -> void:
	# Unregister when this scene unloads
	RobotManager.unregister_robot()

func sync_with_manager():
	# --- 1. DETERMINE VISIBILITY ---
	# Determine visibility: show if Manager's current scene matches this robot's scene
	var should_be_visible = (RobotManager.current_scene == current_scene)
	
	if visible != should_be_visible:
		print("[Robot:", current_scene, "] Visibility changing: ", visible, " -> ", should_be_visible)
		print("  Reason: RobotManager.current_scene='", RobotManager.current_scene, "' vs robot.current_scene='", current_scene, "'")
		visible = should_be_visible
	
	# CRITICAL: Do NOT return early if invisible!
	# Invisible robots must still update their position so they're ready when they become visible again.
	
	# --- 2. HANDLE MOVING STATE ---
	if RobotManager.is_busy and RobotManager.current_task.get("type") == RobotManager.TaskType.MOVE:
		# Only rebuild curve if the path has actually changed
		if RobotManager.current_path != last_path_cache:
			rebuild_curve(RobotManager.current_path)
			last_path_cache = RobotManager.current_path.duplicate()
		
		# Apply movement progress
		path_follow.progress_ratio = clamp(RobotManager.move_progress, 0.0, 0.9999)
	
	# --- 3. HANDLE IDLE STATE ---
	else:
		# Robot is idle - position at last_known_position
		var target_pos = RobotManager.last_known_position
		
		# Only rebuild the idle curve if needed (optimization)
		if curve.point_count == 0 or (curve.point_count > 0 and curve.get_point_position(0) != to_local(target_pos)):
			curve.clear_points()
			last_path_cache.clear() # Clear cache so moving again works later
			
			# Create a valid micro-path with 2 points (PathFollow2D requires at least 2 points)
			var local_target = to_local(target_pos)
			curve.add_point(local_target)
			curve.add_point(local_target + Vector2(0.1, 0)) # Tiny offset for valid path
			
			# Position at the start (the actual target position)
			path_follow.progress_ratio = 0.0

func rebuild_curve(points: Array[Vector2]):
	curve.clear_points()
	
	for global_point in points:
		# Convert Global (Manager) -> Local (Visual Node)
		var local_point = to_local(global_point)
		curve.add_point(local_point)

func carry_plant(plant_info: Resource):
	if carried_pot and carried_pot.has_method("setup"):
		carried_pot.setup(plant_info)
		print("[Robot] Visual: Carrying plant ", plant_info.plant_name)

func drop_plant():
	if carried_pot and carried_pot.has_node("crop"):
		carried_pot.get_node("crop").visible = false
		print("[Robot] Visual: Dropped plant")
