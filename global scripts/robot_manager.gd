extends Node

# --- DEFINITIONS ---
enum TaskType { MOVE, WAIT, EXECUTE }

# --- STATE ---
var task_queue: Array[Dictionary] = []
var current_task: Dictionary = {}
var is_busy: bool = false

# --- ROBOT STATE ---
# Change this to your robot's actual starting pixel coordinates
var last_known_position: Vector2 = Vector2(328, 336) 
var current_scene: String = "world" # The scene the robot starts in

# --- REFERENCES ---
var active_robot: Node = null  # The currently loaded robot (changes when scenes switch)

# --- SHARED DATA (For Visuals) ---
var current_path: Array[Vector2] = []
var move_progress: float = 0.0
var move_speed: float = 1.0
var wait_timer: float = 0.0
var carried_plant: Resource = null # NEW: Track plant across scenes

# --- API: ADD TASKS HERE ---

func queue_move(path: Array[Vector2], scene: String):
	task_queue.append({
		"type": TaskType.MOVE,
		"path": path,
		"scene": scene
	})
	check_queue()

func queue_wait(seconds: float):
	task_queue.append({
		"type": TaskType.WAIT,
		"duration": seconds
	})
	check_queue()

func queue_execute(callable: Callable):
	task_queue.append({
		"type": TaskType.EXECUTE,
		"action": callable
	})
	check_queue()

# --- THE BRAIN (Processing) ---

func get_predicted_position() -> Vector2:
	# 1. Check queued tasks in reverse
	for i in range(task_queue.size() - 1, -1, -1):
		var task = task_queue[i]
		if task.get("type") == TaskType.MOVE and task.has("path") and not task.path.is_empty():
			return task.path.back()
			
	# 2. Check current task
	if is_busy and current_task.get("type") == TaskType.MOVE and not current_path.is_empty():
		return current_path.back()
		
	# 3. Fallback to last known
	return last_known_position

func check_queue():
	if task_queue.is_empty():
		print("[Manager] Queue empty, nothing to do")
		return
	
	# CRITICAL: Don't start a new task if one is already running!
	if is_busy:
		return
		
	is_busy = true
	current_task = task_queue.pop_front()
	print("[Manager] Starting task type=", current_task.get("type"), " scene=", current_task.get("scene", "N/A"))
	
	# --- RESET VARIABLES HERE ---
	move_progress = 0.0
	wait_timer = 0.0
	
	# Load task-specific data and setup based on type
	if current_task.has("scene"):
		current_scene = current_task.scene
	
	# IMPORTANT: For MOVE tasks, call setup_move_task to calculate proper speed
	if current_task.get("type") == TaskType.MOVE:
		setup_move_task(current_task)
		print("[Manager] MOVE task: speed=", move_speed, " path_length=", current_path.size())
	elif current_task.has("path"):
		# Fallback: load path directly if not a MOVE task but has path
		current_path = current_task.path

func start_next_task():
	is_busy = true
	current_task = task_queue.pop_front()
	
	match current_task.type:
		TaskType.MOVE:
			setup_move_task(current_task)
		TaskType.WAIT:
			wait_timer = current_task.duration
			print("Manager: Waiting for ", wait_timer, " seconds...")
		TaskType.EXECUTE:
			print("Manager: Executing logic...")
			current_task.action.call()
			call_deferred("finish_task")

func finish_task():
	print("[Manager] Task Finished: type=", current_task.get("type"))
	
	# Save the final position so the next time the robot spawns, it appears here.
	if current_task.type == TaskType.MOVE and current_path.size() > 0:
		last_known_position = current_path.back()
		print("[Manager] Saved position: ", last_known_position)
	
	is_busy = false
	current_task = {}
	check_queue()

func register_robot(scene_name: String, robot_node: Node):
	active_robot = robot_node
	print("[Manager] Robot registered for scene: ", scene_name)
	print("[Manager] Active robot is now: ", active_robot)
	
	# Immediately sync the newly registered robot
	if is_instance_valid(active_robot):
		active_robot.sync_with_manager()
		# Sync visual carried state newly registered robot
		if carried_plant != null and active_robot.has_method("carry_plant"):
			active_robot.carry_plant(carried_plant)
		elif carried_plant == null and active_robot.has_method("drop_plant"):
			active_robot.drop_plant()

func unregister_robot():
	print("[Manager] Robot unregistered")
	active_robot = null

# --- SIMULATION LOOP ---

func _process(delta: float):
	# --- 1. SYNC ACTIVE ROBOT (if it exists) ---
	if is_instance_valid(active_robot):
		active_robot.sync_with_manager()
			
	if not is_busy:
		return

	# --- 2. RUN THE TASK LOGIC ---
	match current_task.get("type"):
		TaskType.MOVE:
			move_progress += delta * move_speed
			
			if move_progress >= 1.0:
				finish_task()

		TaskType.WAIT:
			wait_timer += delta
			if wait_timer >= current_task.get("duration", 0.0):
				finish_task()
				
		TaskType.EXECUTE:
			var act = current_task.get("action")
			if act:
				act.call()
			else:
				print("Manager: WARNING: No action found in EXECUTE task")
			finish_task()

func setup_move_task(task_data):
	current_path = task_data.path
	current_scene = task_data.scene
	
	# Constant Speed Logic (Pixels per second)
	var pixels_per_sec = 150.0
	var total_dist = 0.0
	for i in range(current_path.size() - 1):
		total_dist += current_path[i].distance_to(current_path[i+1])
	
	if total_dist > 0:
		move_speed = 1.0 / (total_dist / pixels_per_sec)
	else:
		move_speed = 1.0 # Instant if distance is 0
		
	move_progress = 0.0

func set_carried_plant(plant_info: Resource):
	carried_plant = plant_info
	if is_instance_valid(active_robot) and active_robot.has_method("carry_plant"):
		active_robot.carry_plant(plant_info)

func clear_carried_plant():
	carried_plant = null
	if is_instance_valid(active_robot) and active_robot.has_method("drop_plant"):
		active_robot.drop_plant()
