extends Node

# robot states
var is_moving: bool = false
var current_progress: float = 0.0
var move_speed: float
var pixels_per_second: float = 100.0

# job data
var current_path: Array[Vector2] = []
# possible scenes: world, greenhouse_left, greenhouse_right
var current_scene:String = "world"

func _ready() -> void:
	pass


func _process(delta: float) -> void:
	if is_moving:
		current_progress += delta * move_speed
		
		if current_progress >= 1.0:
			finish_job()

func start_move_job(path_points: Array[Vector2], scene_name: String):
	current_path = path_points
	current_scene = scene_name
	
	var total_distance = 0.0
	for i in range(path_points.size() - 1):
		total_distance += path_points[i].distance_to(path_points[i+1])
	
	if total_distance > 0:
		var time_needed = total_distance / pixels_per_second
		move_speed = 1.0 / time_needed
	else:
		move_speed = 1.0
		
	current_progress = 0.0
	is_moving = true
	print("Manager: Started job with ", path_points.size(), " waypoints.")

func finish_job():
	current_progress = 1.0
	is_moving = false
	print("Manager: Job Finished. Robot is at destination.")
	# Here you can trigger the "Switch Scene" logic
	# e.g. if current_end_point == DOOR_POSITION: change_scene()
