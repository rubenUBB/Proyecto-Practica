extends Node

<<<<<<< HEAD
var robot: Path2D = null
var plants: Array = []

=======
>>>>>>> eb79c4f1d050c0b610f7b81619d7034989757560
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

<<<<<<< HEAD
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("left_click") and robot != null:
		RobotManager.start_move_job(gh_right_to_gh_left, "world")
		
		robot.sync_with_manager()
=======
func _process(delta: float) -> void:
	if Input.is_action_just_pressed("left_click"):
		test()

func test():
	RobotManager.queue_move(start_to_gh_right, "world")
	RobotManager.queue_wait(1.0)
	RobotManager.queue_move(gh_right_to_gh_left, "world")

func _on_plant_timer_timeout(plant_id):
	print("Timer triggered! Dispatching robot..	.")
	# --- STEP 1: Go to the Plant ---
	#RobotManager.queue_move(path_base_to_gh_A, "greenhouse_a")
	
	# --- STEP 2: Pick it up (Visuals + Logic) ---
	RobotManager.queue_wait(1.0) # Robot pauses for 1 second to "grab"
	RobotManager.queue_execute(func(): 
		# This code runs AFTER the robot arrives and waits
		print("Robot picked up plant: ", plant_id)
		# Add code here to change the sprite to 'holding plant'
	)
	
	# --- STEP 3: Move to destination ---
	#RobotManager.queue_move(path_gh_A_to_gh_B, "greenhouse_b")
	
	# --- STEP 4: Drop it off ---
	RobotManager.queue_wait(1.0)
	RobotManager.queue_execute(func():
		print("Robot deposited plant.")
		# Add code here to empty the robot's hands
	)
	
	# --- STEP 5: Go Home ---
	#RobotManager.queue_move(path_gh_B_to_base, "world")
>>>>>>> eb79c4f1d050c0b610f7b81619d7034989757560
