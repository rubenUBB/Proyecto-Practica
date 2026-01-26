extends Node

# robot states
var is_moving: bool = false
var current_progress: float = 0.0
var move_speed: float = 0.5 # 1.0 = instant, 0.1 = slow

# job data
var current_start_point: Vector2
var current_end_point: Vector2
# possible scenes: world, greenhouse_left, greenhouse_right
var current_scene:String = "world"

func _ready() -> void:
	pass


func _process(delta: float) -> void:
	if is_moving:
		# 1. CALCULATE PROGRESS (The Brain)
		# We add to progress based on time
		current_progress += delta * move_speed
		
		# 2. CHECK COMPLETION
		if current_progress >= 1.0:
			finish_job()

func start_move_job(start_pos: Vector2, end_pos: Vector2, scene_name: String):
	current_start_point = start_pos
	current_end_point = end_pos
	current_scene = scene_name
	
	current_progress = 0.0
	is_moving = true
	print("Manager: Started job from ", start_pos, " to ", end_pos)

func finish_job():
	current_progress = 1.0
	is_moving = false
	print("Manager: Job Finished. Robot is at destination.")
	# Here you can trigger the "Switch Scene" logic
	# e.g. if current_end_point == DOOR_POSITION: change_scene()
