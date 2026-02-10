extends Node

var plants: Array = []

@export var gh_left_data = preload("res://resources/Greenhouse/gh_left.tres")
@export var gh_right_data = preload("res://resources/Greenhouse/gh_right.tres")

var active_batch: Array[Dictionary] = []

# NEW: Store pre-calculated positions by greenhouse resource path
var greenhouse_positions: Dictionary = {}  # path -> Array[Vector2]

# Path to the greenhouse resource currently being viewed
var current_greenhouse_path: String = ""

# Greenhouse door positions
const GH_LEFT_DOOR_INSIDE = Vector2(552, 182)   # Inside left greenhouse at y=182
const GH_RIGHT_DOOR_INSIDE = Vector2(392, 182)  # Inside right greenhouse at y=182
const GH_LEFT_DOOR_WORLD = Vector2(152, 160)    # World entrance to left greenhouse
const GH_RIGHT_DOOR_WORLD = Vector2(488, 160)   # World entrance to right greenhouse

func open_greenhouse(resource_path: String) -> void:
	current_greenhouse_path = resource_path
	print("[GameManager] open_greenhouse called with path: ", resource_path)
	print("[GameManager] Available positions in dictionary:")
	for key in greenhouse_positions.keys():
		print("  - ", key, " -> ", greenhouse_positions[key].size(), " positions")
	get_tree().change_scene_to_file("res://scenes/greenhouse.tscn")

var start_to_gh_right: Array[Vector2] = [
	Vector2(328, 336),
	Vector2(328, 200),
	Vector2(488, 200),
	Vector2(488, 160)
]
var start_to_gh_left: Array[Vector2] = [
	Vector2(328, 336),
	Vector2(328, 200),
	Vector2(152, 200),
	Vector2(152, 160)
]
var gh_left_to_start: Array[Vector2] = [
	Vector2(152, 160),
	Vector2(152, 200),
	Vector2(328, 200),
	Vector2(328, 336)
]
var gh_right_to_gh_left: Array[Vector2] = [
	Vector2(488, 160),
	Vector2(488, 200),
	Vector2(152, 200),
	Vector2(152, 160)
]

var gh_straigt_path: Array[Vector2] = [
	Vector2(552, 182),
	Vector2(392, 182)
]
var gh_straigt_path_back: Array[Vector2] = [
	Vector2(392, 182),
	Vector2(552, 182)
]

func _ready() -> void:
	# Load BOTH greenhouses and calculate positions at startup
	load_batches_from_greenhouse(gh_left_data, gh_left_data.resource_path)
	load_batches_from_greenhouse(gh_right_data, gh_right_data.resource_path)
	
	for plant in gh_left_data.plant_batches:
		print("Plant: ", plant.plant_info.plant_name)
		print("Amount: ", plant.batch_amount, " of ", plant.plant_info.plant_name)
		print("Time: ", plant.batch_time, " seconds")
		print()

func _process(delta: float) -> void:
	for i in range(active_batch.size() - 1, -1, -1):
		var order = active_batch[i]
		
		# Only count down if it's currently growing
		if order["status"] == "GROWING":
			order["time_left"] -= delta
			
			if order["time_left"] <= 0:
				print("[GameManager] Batch ready: ", order["plant_res"].plant_name, " x", order["amount"])
				order["status"] = "READY"
				
				# Extract X coordinates from pre-calculated positions
				var plant_x_coords: Array[float] = []
				for pos in order.get("pot_positions", []):
					plant_x_coords.append(pos.x)
				
				# Safety check
				if plant_x_coords.is_empty():
					print("[GameManager] ERROR: No pot positions found for batch!")
					continue
				
				# Determine destination (opposite greenhouse)
				var destination = get_opposite_greenhouse(order["origin_loc"])
				
				# Queue collection for each plant
				for j in range(plant_x_coords.size()):
					queue_plant_collection(
						plant_x_coords[j],
						order["origin_loc"],
						destination,
						null  # No flowerpot node needed anymore
					)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("right_click"):
		test3()

func test():
	RobotManager.queue_move(start_to_gh_right, "world")
	RobotManager.queue_wait(1.0)
	RobotManager.queue_move(gh_right_to_gh_left, "world")

func test2():
	RobotManager.queue_move(gh_straigt_path, "greenhouse_left")
	RobotManager.queue_wait(1.0)
	RobotManager.queue_move(gh_straigt_path_back, "greenhouse_left")
	RobotManager.queue_wait(1.0)
	RobotManager.queue_move(gh_right_to_gh_left, "world")
	RobotManager.queue_wait(1.0)

func test3():
	RobotManager.queue_move(start_to_gh_left, "world")
	RobotManager.queue_wait(0.5)
	RobotManager.queue_move(gh_straigt_path, "greenhouse_left")
	RobotManager.queue_wait(1.0)
	RobotManager.queue_move(gh_straigt_path_back, "greenhouse_left")
	RobotManager.queue_wait(0.5)
	RobotManager.queue_move(gh_left_to_start, "world")

func _on_plant_timer_timeout(plant_id):
	print("Timer triggered! Dispatching robot....")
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


func load_batches_from_greenhouse(gh_data: Greenhouse, resource_path: String):
	if not gh_data or not gh_data.plant_batches:
		print("[GameManager] Greenhouse ", resource_path, " has no plant batches")
		greenhouse_positions[resource_path] = []  # Store empty array
		return
	
	var pot_index = 0  # Track global pot index across all batches in this greenhouse
	var all_positions: Array[Vector2] = []
	
	for batch in gh_data.plant_batches:
		# Pre-calculate all pot positions for this batch
		var batch_positions = calculate_batch_pot_positions(
			null,  # greenhouse_loc not needed anymore
			pot_index,
			batch.batch_amount
		)
		
		# Store in all_positions for this greenhouse
		all_positions.append_array(batch_positions)
		
		# Create a new "Live Order" with pre-calculated positions
		var new_order = {
			"plant_res": batch.plant_info,
			"amount": batch.batch_amount,
			"time_left": batch.batch_time,
			"origin_loc": gh_data.greenhouse_location if "greenhouse_location" in gh_data else null,
			"status": "GROWING",
			"pot_positions": batch_positions  # ✅ Pre-calculated positions!
		}
		active_batch.append(new_order)
		print("Order Started: ", batch.plant_info.plant_name, " | Time: ", batch.batch_time, " | Positions: ", batch_positions.size())
		
		pot_index += batch.batch_amount  # Increment for next batch
	
	# Store all positions for this greenhouse by its resource path
	greenhouse_positions[resource_path] = all_positions
	print("[GameManager] Stored ", all_positions.size(), " positions for: ", resource_path)
	
	for plant in gh_left_data.plant_batches:
		print("Plant: ", plant.plant_info.plant_name)
		print("Amount: ", plant.batch_amount, " of ", plant.plant_info.plant_name)
		print("Time: ", plant.batch_time, " seconds")
		print()

# Calculate positions for all pots in a batch (pre-calculation, no spawning required)
func calculate_batch_pot_positions(greenhouse_loc, start_index: int, amount: int) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	
	# Constants from greenhouse.gd grid layout
	const START_X = 536
	const START_Y = 166
	const X_GAP = -16
	const Y_GAP = 32
	
	for i in range(amount):
		var pot_index = start_index + i
		var column = pot_index / 2  # Integer division
		var row = pot_index % 2
		
		var pos_x = START_X + (column * X_GAP)
		var pos_y = START_Y + (row * Y_GAP)
		
		positions.append(Vector2(pos_x, pos_y))
	
	return positions


# Get all pre-calculated pot positions for a specific greenhouse by resource path
func get_greenhouse_pot_positions_by_path(resource_path: String) -> Array[Vector2]:
	print("[GameManager] Looking up positions for path: ", resource_path)
	print("[GameManager] Available keys in greenhouse_positions: ", greenhouse_positions.keys())
	
	if greenhouse_positions.has(resource_path):
		print("[GameManager] FOUND! Returning ", greenhouse_positions[resource_path].size(), " positions")
		return greenhouse_positions[resource_path]
	else:
		print("[GameManager] WARNING: No positions found for path: ", resource_path)
		print("[GameManager] This means the path doesn't match any stored keys!")
		return []

# Get world door position for a greenhouse location
func get_world_door(greenhouse_location) -> Vector2:
	if greenhouse_location == Greenhouse.GhLocation.Left:
		return GH_LEFT_DOOR_WORLD
	else:
		return GH_RIGHT_DOOR_WORLD

# Get inside door position for a greenhouse location
func get_inside_door(greenhouse_location) -> Vector2:
	if greenhouse_location == Greenhouse.GhLocation.Left:
		return GH_LEFT_DOOR_INSIDE
	else:
		return GH_RIGHT_DOOR_INSIDE

# Get opposite greenhouse for delivery
func get_opposite_greenhouse(greenhouse_location):
	if greenhouse_location == Greenhouse.GhLocation.Left:
		return Greenhouse.GhLocation.Right
	else:
		return Greenhouse.GhLocation.Left

# Queue robot tasks to collect one plant and deliver it
func queue_plant_collection(plant_x: float, origin_greenhouse, destination_greenhouse, flowerpot_node: Node):
	var origin_door_world = get_world_door(origin_greenhouse)
	var origin_door_inside = get_inside_door(origin_greenhouse)
	var dest_door_world = get_world_door(destination_greenhouse)
	
	# Determine scene names for RobotManager
	var origin_scene_name = "greenhouse_left" if origin_greenhouse == Greenhouse.GhLocation.Left else "greenhouse_right"
	var dest_scene_name = "greenhouse_left" if destination_greenhouse == Greenhouse.GhLocation.Left else "greenhouse_right"
	
	# === PHASE 1: Go to origin greenhouse ===
	RobotManager.queue_move([RobotManager.last_known_position, origin_door_world], "world")
	RobotManager.queue_wait(0.5)  # Enter animation
	
	# === PHASE 2: Collect plant ===
	var plant_pos = Vector2(plant_x, 182)  # Robot moves at y=182
	RobotManager.queue_move([origin_door_inside, plant_pos], origin_scene_name)
	RobotManager.queue_wait(1.0)  # Pick up animation
	
	# Hide flowerpot (plant is picked up)
	RobotManager.queue_execute(func(): 
		if is_instance_valid(flowerpot_node):
			flowerpot_node.visible = false
			print("[GameManager] Picked up plant at x=", plant_x)
		# TODO: Change robot sprite to "carrying"
	)
	
	# === PHASE 3: Exit greenhouse ===
	RobotManager.queue_move([plant_pos, origin_door_inside], origin_scene_name)
	RobotManager.queue_wait(0.5)  # Exit animation
	
	# === PHASE 4: Deliver to destination ===
	RobotManager.queue_move([origin_door_world, dest_door_world], "world")
	RobotManager.queue_wait(0.5)  # Enter destination
	
	print("[GameManager] Queued collection: plant_x=", plant_x, " from=", origin_scene_name, " to=", dest_scene_name)
	
	# TODO: Place plant at destination greenhouse
