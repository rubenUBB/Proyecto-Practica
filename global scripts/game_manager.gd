extends Node

var plants: Array = []

@export var gh_left_data = preload("res://resources/Greenhouse/gh_left.tres")
@export var gh_right_data = preload("res://resources/Greenhouse/gh_right.tres")

var active_batch: Array[Dictionary] = []

const SECONDS_PER_WEEK: float = 10.0

# NEW: Store pre-calculated positions by greenhouse resource path
var greenhouse_positions: Dictionary = {}  # path -> Array[Vector2]

# NEW: Harvest Queue
var pending_harvests: Array[PlantBatch] = []

# NEW: Track "phantom" filled slots during a session { batch_resource: int (count) }
var batch_harvest_offsets: Dictionary = {} 

# Path to the greenhouse resource currently being viewed

# Path to the greenhouse resource currently being viewed
var current_greenhouse_path: String = ""

# Greenhouse door positions
const GH_LEFT_DOOR_INSIDE = Vector2(552, 182)   # Inside left greenhouse at y=182
const GH_RIGHT_DOOR_INSIDE = Vector2(552, 182)  # Inside right greenhouse at y=182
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
var gh_left_to_gh_right: Array[Vector2] = [
	Vector2(152, 160),
	Vector2(152, 200),
	Vector2(488, 200),
	Vector2(488, 160)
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
				
				# Determine destination (opposite greenhouse)
				var destination = get_opposite_greenhouse(order["origin_loc"])
				
				# Add to pending harvests queue instead of dispatching immediately
				var batch_res = order.get("batch_resource")
				if batch_res:
					for k in range(order["amount"]):
						pending_harvests.append(batch_res)
					print("[GameManager] Queued ", order["amount"], " harvests for ", batch_res.plant_info.plant_name)
				else:
					print("[GameManager] ERROR: No batch resource for ready order!")
	
	# Process the queue if robot is idle
	process_harvest_queue()

func process_harvest_queue():
	# 1. Check if robot is completely idle
	if not RobotManager.task_queue.is_empty() or RobotManager.is_busy:
		return
		
	# 2. Check if we have pending harvests
	if pending_harvests.is_empty():
		return
		
	# 3. Pop the next harvest
	var batch_res = pending_harvests.pop_front()
	
	# 4. Calculate Just-in-Time position (Targeting the NEXT available plant in Forward Order)
	var result = calculate_next_plant_position(batch_res)
	if result.has("position"):
		var pos = result["position"]
		var origin_loc = result["origin_loc"]
		
		# Create a temporary 'active_batch' like dict for the existing function
		# We use the resource directly now
		var dummy_order = {
			"batch_resource": batch_res,
			"amount": 1, # Not really used since we pass manual vector
			"plant_res": batch_res.plant_info,
			"origin_loc": origin_loc
		}
		
		# Determine destination
		var destination = get_opposite_greenhouse(origin_loc)
		
		# Dispatch
		queue_plant_collection(
			pos,
			origin_loc,
			destination,
			null,
			dummy_order
		)
	else:
		print("[GameManager] WARNING: Could not calculate position for batch ", batch_res.plant_info.plant_name, " - maybe empty?")



func calculate_next_plant_position(batch: PlantBatch) -> Dictionary:
	# Find which greenhouse this batch belongs to
	var gh_data: Greenhouse = null
	if gh_left_data.plant_batches.has(batch):
		gh_data = gh_left_data
	elif gh_right_data.plant_batches.has(batch):
		gh_data = gh_right_data
	
	if not gh_data:
		return {}
		
	# Calculate global index start using ORIGINAL size (current amount + offset)
	var pot_index = 0
	for b in gh_data.plant_batches:
		if b == batch:
			break
		# Use (amount + offset) to skip over the full visual space this batch occupies
		var b_offset = batch_harvest_offsets.get(b, 0)
		pot_index += b.batch_amount + b_offset
		
	# Target the NEXT plant (start + offset)
	# This targets the first visually available plant
	var my_offset = batch_harvest_offsets.get(batch, 0)
	
	# If batch is logically empty, we shouldn't be here (unless queue desync)
	if batch.batch_amount <= 0:
		return {}
		
	var target_index = pot_index + my_offset
	var positions = calculate_batch_pot_positions(null, target_index, 1)
	
	if positions.is_empty():
		return {}
		
	return {
		"position": positions[0],
		"origin_loc": gh_data.greenhouse_location
	}

func calculate_next_free_pos(gh_data: Greenhouse) -> Dictionary:
	if not gh_data:
		return {}
		
	var total_plants = 0
	if gh_data.plant_batches:
		for b in gh_data.plant_batches:
			total_plants += b.batch_amount
			
	# We also need to account for PENDING arrivals to this greenhouse to avoid stacking
	# But since we process 1 by 1 and only calculate when the previous is done (idle),
	# the "current" state should be accurate enough for the *next* move.
	# However, if we queue multiple, we might have an issue.
	# But `process_harvest_queue` only runs when idle, so it's serialized.
	
	var positions = calculate_batch_pot_positions(null, total_plants, 1)
	
	if positions.is_empty():
		return {}
		
	return {
		"position": positions[0],
		"greenhouse_loc": gh_data.greenhouse_location
	}

# Cleanup empty batches and reset offsets (Call this on Scene Ready)
func cleanup_and_reset_greenhouse(gh_data: Greenhouse):
	if not gh_data: return
	
	print("[GameManager] Cleaning up greenhouse ", gh_data.resource_path)
	
	# 1. Remove empty batches
	var batches_to_remove = []
	if gh_data.plant_batches:
		for batch in gh_data.plant_batches:
			if batch.batch_amount <= 0:
				batches_to_remove.append(batch)
				
		for batch in batches_to_remove:
			gh_data.plant_batches.erase(batch)
			# Also clean from offsets if present
			if batch_harvest_offsets.has(batch):
				batch_harvest_offsets.erase(batch)
			# Remove any queued harvests for this batch
			for i in range(pending_harvests.size() - 1, -1, -1):
				if pending_harvests[i] == batch:
					pending_harvests.remove_at(i)
			print("[GameManager] Removed empty batch: ", batch)
			
	# 2. Reset offsets for remaining batches (since visuals are reset)
	if gh_data.plant_batches:
		for batch in gh_data.plant_batches:
			if batch_harvest_offsets.has(batch):
				batch_harvest_offsets.erase(batch)
				
	# 3. Reload positions? Potentially needed if used elsewhere
	load_batches_from_greenhouse(gh_data, gh_data.resource_path)

	# 4. Persist cleanup to disk
	if gh_data.resource_path != "":
		ResourceSaver.save(gh_data, gh_data.resource_path)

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
		greenhouse_positions[resource_path] = [] as Array[Vector2]  # Store empty typed array
		return

	# Preserve remaining time for existing batches in this greenhouse
	var preserved_times: Dictionary = {}
	if gh_data.plant_batches:
		for order in active_batch:
			var batch_res = order.get("batch_resource")
			if batch_res and gh_data.plant_batches.has(batch_res):
				preserved_times[batch_res] = max(order.get("time_left", 0.0), 0.0)

		# Remove existing active orders for this greenhouse to avoid duplicates
		var filtered: Array[Dictionary] = []
		for order in active_batch:
			var batch_res = order.get("batch_resource")
			if not (batch_res and gh_data.plant_batches.has(batch_res)):
				filtered.append(order)
		active_batch = filtered
	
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
		var remaining_time = preserved_times.get(batch, batch.batch_time * SECONDS_PER_WEEK)
		var new_order = {
			"plant_res": batch.plant_info,
			"amount": batch.batch_amount,
			"time_left": remaining_time,
			"origin_loc": gh_data.greenhouse_location if "greenhouse_location" in gh_data else null,
			"status": "READY" if remaining_time <= 0.0 else "GROWING",
			"pot_positions": batch_positions,  # ✅ Pre-calculated positions!
			"batch_resource": batch # Store reference to the actual resource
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

func get_remaining_seconds_for_batch(batch: PlantBatch) -> float:
	if not batch:
		return -1.0
	for order in active_batch:
		if order.get("batch_resource") == batch:
			return max(order.get("time_left", 0.0), 0.0)
	return -1.0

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
func queue_plant_collection(pot_pos: Vector2, origin_greenhouse, destination_greenhouse, flowerpot_node: Node, batch_order: Dictionary):
	var origin_door_world = get_world_door(origin_greenhouse)
	var origin_door_inside = get_inside_door(origin_greenhouse)
	var dest_door_world = get_world_door(destination_greenhouse)
	
	# Determine scene names for RobotManager
	var origin_scene_name = "greenhouse_left" if origin_greenhouse == Greenhouse.GhLocation.Left else "greenhouse_right"
	var dest_scene_name = "greenhouse_left" if destination_greenhouse == Greenhouse.GhLocation.Left else "greenhouse_right"
	var origin_path = gh_left_data.resource_path if origin_greenhouse == Greenhouse.GhLocation.Left else gh_right_data.resource_path
	
	# === PHASE 1: Go to origin greenhouse ===
	var start_pos = RobotManager.get_predicted_position()
	var path_to_origin: Array[Vector2] = []
	
	var current_node = _get_closest_world_node(start_pos)
	var target_node = "LEFT" if origin_greenhouse == Greenhouse.GhLocation.Left else "RIGHT"
	
	if current_node == "START":
		if target_node == "LEFT": path_to_origin = start_to_gh_left
		else: path_to_origin = start_to_gh_right
	elif current_node == "LEFT":
		if target_node == "RIGHT": path_to_origin = gh_left_to_gh_right
		# Else already there
	elif current_node == "RIGHT":
		if target_node == "LEFT": path_to_origin = gh_right_to_gh_left
		# Else already there
	
	if not path_to_origin.is_empty():
		# Move to outside door (World)
		RobotManager.queue_move(path_to_origin, "world")
		
		# FIX: Snap position to INSIDE door AND scene before waiting
		RobotManager.queue_execute(func():
			RobotManager.last_known_position = origin_door_inside
			RobotManager.current_scene = origin_scene_name
		)
		
		RobotManager.queue_wait(0.5)  # Enter animation/teleport wait
		
	# === PHASE 2.5: Move inside origin greenhouse ===
	elif current_node != target_node:
		# Fallback if unknown position
		RobotManager.queue_move([start_pos, origin_door_world], "world")
		RobotManager.queue_wait(0.5)
	
	# === PHASE 2: Collect plant ===
	# Visual position for robot (walkable Y) vs Actual pot position
	var robot_target_pos = Vector2(pot_pos.x, 182) 
	
	RobotManager.queue_move([origin_door_inside, robot_target_pos], origin_scene_name)
	RobotManager.queue_wait(1.0)  # Pick up animation
	
	# Hide flowerpot (plant is picked up) AND remove from batch
	RobotManager.queue_execute(func(): 
		# Try to remove visually from the current scene using ACTUAL pot position
		var current_scene = get_tree().current_scene
		if current_scene.has_method("remove_pot_at"):
			# Pass the actual pot Y, not the robot Y
			current_scene.remove_pot_at(pot_pos)
		else:
			print("[GameManager] Current scene does not support remove_pot_at")

		# Decrement from source batch AND remove position from tracking
		remove_plant_from_batch(batch_order)
		# remove_position_from_greenhouse(origin_path, pot_pos) # NO LONGER NEEDED with dynamic JIT calculation
		print("[GameManager] Removed plant from source batch")
		
		# Visual update: Show plant on robot
		print("[GameManager] Calling RobotManager.set_carried_plant with ", batch_order["plant_res"].plant_name)
		RobotManager.set_carried_plant(batch_order["plant_res"])
	)
	
	# === PHASE 3: Exit greenhouse ===
	RobotManager.queue_move([robot_target_pos, origin_door_inside], origin_scene_name)
	
	# FIX: Snap position to WORLD door AND scene before waiting to exit
	RobotManager.queue_execute(func():
		RobotManager.last_known_position = origin_door_world
		RobotManager.current_scene = "world"
	)
	
	RobotManager.queue_wait(0.5)  # Exit animation/teleport wait
	
	# === PHASE 4: Deliver to destination ===
	var path_to_dest: Array[Vector2] = []
	if origin_greenhouse == Greenhouse.GhLocation.Left:
		# Going Left -> Right
		path_to_dest = gh_left_to_gh_right
	else:
		# Going Right -> Left
		path_to_dest = gh_right_to_gh_left
		
	var dest_door_inside = get_inside_door(destination_greenhouse)
		
	# Calculate destination position
	var dest_gh_data = gh_left_data if destination_greenhouse == Greenhouse.GhLocation.Left else gh_right_data
	var dest_result = calculate_next_free_pos(dest_gh_data)
	var dest_pot_pos = Vector2.ZERO
	
	if dest_result.has("position"):
		dest_pot_pos = dest_result["position"]
	else:
		print("[GameManager] WARNING: Could not calculate destination position!")
		
	# Move to destination door (World)
	RobotManager.queue_move(path_to_dest, "world")
	
	# FIX: Snap position to INSIDE door AND scene before waiting
	RobotManager.queue_execute(func():
		RobotManager.last_known_position = dest_door_inside
		RobotManager.current_scene = dest_scene_name
	)
	
	RobotManager.queue_wait(0.5)  # Enter destination
	
	if dest_pot_pos != Vector2.ZERO:
		# Move INSIDE destination
		# 1. Enter door
		var robot_dest_pos = Vector2(dest_pot_pos.x, 182)
		RobotManager.queue_move([dest_door_inside], dest_scene_name)
		
		# 2. Spawn empty pot (Visual)
		RobotManager.queue_execute(func():
			var current_scene = get_tree().current_scene
			if current_scene.name == dest_scene_name or current_scene.name == dest_scene_name.capitalize() or (current_scene.has_method("spawn_empty_pot")): 
				if current_scene.has_method("spawn_empty_pot"):
					current_scene.spawn_empty_pot(dest_pot_pos)
		)
		
		# 3. Walk to pot
		RobotManager.queue_move([dest_door_inside, robot_dest_pos], dest_scene_name)
		RobotManager.queue_wait(0.5)
	
	# Logic to ADD plant to destination AND fill pot visually
	RobotManager.queue_execute(func():
		add_plant_to_greenhouse(destination_greenhouse, batch_order["plant_res"])
		
		# Visual update: Fill the pot
		var current_scene = get_tree().current_scene
		if current_scene.has_method("fill_pot_at"):
			current_scene.fill_pot_at(dest_pot_pos, batch_order["plant_res"])
			
		# Visual update: Hide plant on robot
		RobotManager.clear_carried_plant()
			
		print("[GameManager] Delivered plant to destination")
	)
	
	# === PHASE 5: Exit Destination (Walk back to door and disappear) ===
	if dest_pot_pos != Vector2.ZERO:
		var robot_dest_pos = Vector2(dest_pot_pos.x, 182)
		var dest_world_door = get_world_door(destination_greenhouse)
		
		# Walk back to door
		RobotManager.queue_move([robot_dest_pos, dest_door_inside], dest_scene_name)
		
		# FIX: Snap position to WORLD door AND scene before waiting to exit
		RobotManager.queue_execute(func():
			RobotManager.last_known_position = dest_world_door
			RobotManager.current_scene = "world"
		)
		
		RobotManager.queue_wait(0.5) # Exit animation/teleport wait

# Helper to remove a used position to prevent shifting on reload
func remove_position_from_greenhouse(resource_path: String, pos_to_remove: Vector2):
	if greenhouse_positions.has(resource_path):
		var positions = greenhouse_positions[resource_path]
		# Find and remove. Since Vector2 is precise, we might need approximate matching, 
		# but since we use the exact stored vector, 'erase' *should* work if it's the same instance or value.
		# Safer to find closest.
		var closest_idx = -1
		var min_dist = 1.0 # Pixel tolerance
		
		for i in range(positions.size()):
			if positions[i].distance_to(pos_to_remove) < min_dist:
				closest_idx = i
				break
		
		if closest_idx != -1:
			positions.remove_at(closest_idx)
			print("[GameManager] Removed position ", pos_to_remove, " from ", resource_path)
		else:
			print("[GameManager] WARNING: Could not find position ", pos_to_remove, " to remove from ", resource_path)

# Remove 1 plant from the batch (both resource and runtime dict)
func remove_plant_from_batch(order: Dictionary):
	# 1. Update runtime dictionary
	if order.has("amount"):
		order["amount"] -= 1
		print("[GameManager] Decremented order amount to: ", order["amount"])
		
	# 2. Update actual resource
	if order.has("batch_resource") and order["batch_resource"] is PlantBatch:
		var batch = order["batch_resource"]
		batch.batch_amount -= 1
		print("[GameManager] Decremented resource batch amount to: ", batch.batch_amount)
		
		# --- NEW LOGIC: Forward Harvest ---
		# Increment offset instead of deleting immediately
		if not batch_harvest_offsets.has(batch):
			batch_harvest_offsets[batch] = 0
		batch_harvest_offsets[batch] += 1
		print("[GameManager] Batch offset incr to: ", batch_harvest_offsets[batch])
		
		# DEFER DELETION: Do not remove batch here. 
		# It will be removed in cleanup_and_reset_greenhouse on scene load.
		if batch.batch_amount <= 0:
			print("[GameManager] Batch finished (logically). Waiting for scene reload to delete.")

# Add 1 plant to destination greenhouse (find existing batch or create new)
func add_plant_to_greenhouse(location, plant_info: Plant):
	var gh_data = gh_left_data if location == Greenhouse.GhLocation.Left else gh_right_data
	
	# Check if a batch with this plant exists
	var target_batch: PlantBatch = null
	
	if gh_data.plant_batches == null:
		gh_data.plant_batches = []
		
	for batch in gh_data.plant_batches:
		if batch.plant_info == plant_info:
			target_batch = batch
			break
	
	if target_batch:
		# Increment existing
		target_batch.batch_amount += 1
		print("[GameManager] Incremented existing batch for ", plant_info.plant_name, " to ", target_batch.batch_amount)
	else:
		# Create new
		var new_batch = PlantBatch.new()
		new_batch.plant_info = plant_info
		new_batch.batch_amount = 1
		new_batch.batch_time = 0 # Or default?
		gh_data.plant_batches.append(new_batch)
		print("[GameManager] Created NEW batch for ", plant_info.plant_name, " amount=1")
		
	# --- NEW LOGIC: Calculate position for the added plant ---
	var resource_path = gh_data.resource_path
	if not greenhouse_positions.has(resource_path):
		greenhouse_positions[resource_path] = [] as Array[Vector2]
	
	var all_positions = greenhouse_positions[resource_path]
	var new_total_pots = 0
	for batch in gh_data.plant_batches:
		new_total_pots += batch.batch_amount
	
	# The index for the new plant is total - 1 (since it's 0-indexed)
	var new_pot_index = new_total_pots - 1
	var new_positions = calculate_batch_pot_positions(null, new_pot_index, 1)
	
	if not new_positions.is_empty():
		all_positions.append(new_positions[0])
		print("[GameManager] Added new position ", new_positions[0], " for ", resource_path)
	else:
		print("[GameManager] ERROR: Failed to calculate position for new plant")

func _get_closest_world_node(pos: Vector2) -> String:
	var start_pos = Vector2(328, 336)
	var dist_start = pos.distance_to(start_pos)
	var dist_left = pos.distance_to(GH_LEFT_DOOR_WORLD)
	var dist_right = pos.distance_to(GH_RIGHT_DOOR_WORLD)
	
	# If very close to one, pick it
	if dist_start < 50: return "START"
	if dist_left < 50: return "LEFT"
	if dist_right < 50: return "RIGHT"
	
	# Otherwise, pick closest
	if dist_start < dist_left and dist_start < dist_right: return "START"
	if dist_left < dist_right: return "LEFT"
	return "RIGHT"
