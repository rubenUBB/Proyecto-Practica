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
var active_robot: Path2D = null # The robot script registers itself here

# --- SHARED DATA (For Visuals) ---
var current_path: Array[Vector2] = []
var move_progress: float = 0.0
var move_speed: float = 1.0
var wait_timer: float = 0.0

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

func check_queue():
	if is_busy:
		return
	
	if task_queue.size() > 0:
		start_next_task()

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
	print("Manager: Task Finished.")
	is_busy = false
	
	# If we just finished moving, update the idle position to the end of the path
	if current_task.type == TaskType.MOVE and current_path.size() > 0:
		last_known_position = current_path.back()
	
	current_task = {}
	check_queue()

# --- SIMULATION LOOP ---

func _process(delta: float):
	if not is_busy:
		return
		
	match current_task.get("type"):
		TaskType.MOVE:
			move_progress += delta * move_speed
			
			# Notify visuals
			if active_robot: 
				active_robot.sync_with_manager()
			
			if move_progress >= 1.0:
				finish_task()
				
		TaskType.WAIT:
			wait_timer -= delta
			if wait_timer <= 0:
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
