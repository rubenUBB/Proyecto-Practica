extends Node

enum AppMode { SIMULATION, REAL_ROBOT }

var app_mode: AppMode = AppMode.SIMULATION

const GH_LEFT_SIM_PATH  = "res://resources/Greenhouse/gh_left.tres"
const GH_RIGHT_SIM_PATH = "res://resources/Greenhouse/gh_right.tres"
const GH_LEFT_REAL_PATH  = "res://resources/Greenhouse/gh_left_real.tres"
const GH_RIGHT_REAL_PATH = "res://resources/Greenhouse/gh_right_real.tres"

var plants: Array = []

var gh_left_data: Greenhouse = preload("res://resources/Greenhouse/gh_left.tres")
var gh_right_data: Greenhouse = preload("res://resources/Greenhouse/gh_right.tres")

# Call this before changing scene to switch between simulation and real-robot data.
func switch_mode(new_mode: AppMode) -> void:
	app_mode = new_mode
	# Reset session state that is mode-specific
	active_batch.clear()
	batch_harvest_offsets.clear()
	transfer_log.clear()
	completed_transfer_log.clear()
	min_required_columns.clear()
	greenhouse_positions.clear()
	if app_mode == AppMode.SIMULATION:
		gh_left_data  = load(GH_LEFT_SIM_PATH)
		gh_right_data = load(GH_RIGHT_SIM_PATH)
	else:
		gh_left_data  = load(GH_LEFT_REAL_PATH)
		gh_right_data = load(GH_RIGHT_REAL_PATH)
	load_batches_from_greenhouse(gh_left_data,  gh_left_data.resource_path)
	load_batches_from_greenhouse(gh_right_data, gh_right_data.resource_path)

var active_batch: Array[Dictionary] = []

const SECONDS_PER_WEEK: float = 10.0

# Store pre-calculated positions by greenhouse resource path
var greenhouse_positions: Dictionary = {}  # path -> Array[Vector2]

# Harvest Queue
var pending_harvests: Array[PlantBatch] = []

# Track "phantom" filled slots during a session { batch_resource: int (count) }
var batch_harvest_offsets: Dictionary = {} 

# Minimum columns required per greenhouse (used when manually assigning slots)
# { gh_resource_path: int }  — 1-based column count
var min_required_columns: Dictionary = {}

# Log of transfers that have been dispatched to the robot (populated by queue_plant_collection,
# removed by remove_plant_from_batch when the plant is physically picked up).
# Each entry: { plant_name, plant_icon, source_slot_id, dest_slot_id, batch_ref }
var transfer_log: Array[Dictionary] = []
var completed_transfer_log: Array[Dictionary] = []

# Path to the greenhouse resource currently being viewed
var current_greenhouse_path: String = ""

# ============================================================
# SLOT IDENTIFICATION API
# ============================================================
# Slot naming convention (public-facing):
#   Row A = top row, Row B = bottom row
#   Numbered 1, 2, 3... from right (door side) to left
#   Examples: A-1 (top-right), B-1 (bottom-right), A-2, B-2, ...
#
# A-1 -> index 0 | B-1 -> index 1 | A-2 -> index 2 | B-2 -> index 3 ...
# Formula: index = (col_number - 1) * 2 + row   (row: A=0, B=1)
# ============================================================

# Parse a slot ID string ("A-3", "b-7") into its components.
# Returns { "row": 0|1, "col_1based": int, "col_0based": int }
# Returns {} on invalid input.
static func parse_slot_id(slot_id: String) -> Dictionary:
	var upper = slot_id.strip_edges().to_upper()
	var dash_pos = upper.find("-")
	if dash_pos < 0:
		return {}
	var row_str = upper.substr(0, dash_pos)
	var col_str = upper.substr(dash_pos + 1)
	if row_str != "A" and row_str != "B":
		return {}
	var col_num = col_str.to_int()
	if col_num <= 0:
		return {}
	return {
		"row": 0 if row_str == "A" else 1,
		"col_1based": col_num,
		"col_0based": col_num - 1
	}

# Convert a slot ID ("A-1", "B-3") to a linear pot index (0-based).
# A-1 -> 0, B-1 -> 1, A-2 -> 2, B-2 -> 3, A-N -> (N-1)*2, B-N -> (N-1)*2+1
# Returns -1 on invalid input.
static func slot_id_to_index(slot_id: String) -> int:
	var parsed = parse_slot_id(slot_id)
	if parsed.is_empty():
		return -1
	return parsed["col_0based"] * 2 + parsed["row"]

# Convert a linear pot index (0-based) to a slot ID string.
# 0 -> "A-1", 1 -> "B-1", 2 -> "A-2", 3 -> "B-2", ...
static func index_to_slot_id(index: int) -> String:
	if index < 0:
		return ""
	var col = index / 2    # 0-based column
	var row = index % 2    # 0 = top (A), 1 = bottom (B)
	return ("A" if row == 0 else "B") + "-" + str(col + 1)

# Get the world (pixel) position for a given slot ID.
func slot_id_to_position(slot_id: String) -> Vector2:
	var index = slot_id_to_index(slot_id)
	if index < 0:
		push_error("[GameManager] Invalid slot ID: " + slot_id)
		return Vector2.ZERO
	var positions = calculate_batch_pot_positions(null, index, 1)
	return positions[0] if not positions.is_empty() else Vector2.ZERO

# Reverse-lookup: get a slot ID from a world position.
static func position_to_slot_id(pos: Vector2) -> String:
	const START_X = 536
	const START_Y = 166
	const X_GAP = -16
	const Y_GAP = 32
	var col = int(round((pos.x - START_X) / float(X_GAP)))  # 0-based
	var row = int(round((pos.y - START_Y) / float(Y_GAP)))  # 0 = A, 1 = B
	if col < 0 or row < 0 or row > 1:
		return ""
	return ("A" if row == 0 else "B") + "-" + str(col + 1)

# Get the slot ID of the next free (empty) position in a greenhouse.
func get_next_free_slot_id(gh_data: Greenhouse) -> String:
	var result = calculate_next_free_pos(gh_data)
	if result.has("position"):
		return position_to_slot_id(result["position"])
	return "A-1"

# Find the PlantBatch that occupies a given global pot index inside a greenhouse.
# Accounts for batch_harvest_offsets (already-harvested plants).
# Returns null if the slot is empty or out of bounds.
func find_batch_at_index(gh_data: Greenhouse, pot_index: int) -> PlantBatch:
	if not gh_data or not gh_data.plant_batches:
		return null
	var seq_index = 0
	for batch in gh_data.plant_batches:
		if batch.assigned_slot_index >= 0:
			# Pinned batch: only occupies its exact assigned range
			if pot_index >= batch.assigned_slot_index and pot_index < batch.assigned_slot_index + batch.batch_amount:
				return batch
			# Pinned batches do NOT advance the sequential counter
		else:
			# Sequential batch: respects harvest offsets
			var offset = batch_harvest_offsets.get(batch, 0)
			var visual_start = seq_index + offset
			var visual_end   = visual_start + batch.batch_amount
			if pot_index >= visual_start and pot_index < visual_end:
				return batch
			seq_index += batch.batch_amount + offset
	return null

# Convenience: find the batch at a given slot ID string ("A-3", "B-1", ...).
func find_batch_at_slot(gh_data: Greenhouse, slot_id: String) -> PlantBatch:
	var index = slot_id_to_index(slot_id)
	if index < 0:
		return null
	return find_batch_at_index(gh_data, index)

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
	# Initial load for simulation mode (default)
	load_batches_from_greenhouse(gh_left_data,  gh_left_data.resource_path)
	load_batches_from_greenhouse(gh_right_data, gh_right_data.resource_path)
	# Connect UDPClient signals to update transfer_log from protocol events
	UDPClient.task_done.connect(_on_robot_task_done)
	UDPClient.task_error.connect(_on_robot_task_error)
	UDPClient.connection_error.connect(_on_robot_connection_error)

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

		# Use the same path as manual "auto destination" transfers
		# so mature plants behave exactly like a transfer with no specific slot.
		var source_slot_id = position_to_slot_id(pos)
		if source_slot_id == "":
			print("[GameManager] WARNING: Could not resolve slot ID for matured plant at position ", pos)
			return

		var destination = get_opposite_greenhouse(origin_loc)
		queue_plant_transfer(origin_loc, source_slot_id, destination, "")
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

	# Build a set of all occupied pot indices (both sequential and assigned)
	var occupied: Dictionary = {}
	var seq_index = 0
	if gh_data.plant_batches:
		for b in gh_data.plant_batches:
			if b.assigned_slot_index >= 0:
				for k in range(b.batch_amount):
					occupied[b.assigned_slot_index + k] = true
			else:
				for k in range(b.batch_amount):
					occupied[seq_index + k] = true
				seq_index += b.batch_amount

	# Find first unoccupied index
	var next_index = 0
	while occupied.has(next_index):
		next_index += 1

	var positions = calculate_batch_pot_positions(null, next_index, 1)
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

# ============================================================
# UDPClient signal handlers (real robot mode)
# ============================================================
func _on_robot_task_done(cmd_id: int) -> void:
	# Apply transfer in data model and move it to completed log.
	for i in range(transfer_log.size() - 1, -1, -1):
		if transfer_log[i].get("cmd_id") == cmd_id:
			var entry = transfer_log[i]
			_apply_real_transfer_done(entry)
			completed_transfer_log.append({
				"cmd_id": cmd_id,
				"plant_name": entry.get("plant_name", "?"),
				"plant_icon": entry.get("plant_icon", null),
				"source_slot_id": entry.get("source_slot_id", "?"),
				"dest_slot_id": entry.get("dest_slot_id", "?"),
				"status": "done"
			})
			if completed_transfer_log.size() > 100:
				completed_transfer_log.remove_at(0)
			transfer_log.remove_at(i)
			break

func _apply_real_transfer_done(entry: Dictionary) -> void:
	var source_batch := entry.get("batch_ref") as PlantBatch
	if source_batch == null or source_batch.plant_info == null:
		push_warning("[GameManager] DONE without valid source batch for cmd %s" % str(entry.get("cmd_id", "?")))
		return

	# 1) Remove from source batch and runtime counters
	if source_batch.batch_amount > 0:
		source_batch.batch_amount -= 1
	if not batch_harvest_offsets.has(source_batch):
		batch_harvest_offsets[source_batch] = 0
	batch_harvest_offsets[source_batch] += 1
	for order in active_batch:
		if order.get("batch_resource") == source_batch:
			order["amount"] = max(order.get("amount", 1) - 1, 0)
			break

	# 2) Add to destination greenhouse at resolved destination slot
	var dest_gh = entry.get("dest_gh", Greenhouse.GhLocation.Right)
	var dest_slot_id = entry.get("dest_slot_id", "")
	var dest_slot_index = slot_id_to_index(dest_slot_id) if dest_slot_id != "" else -1
	add_plant_to_greenhouse(dest_gh, source_batch.plant_info, dest_slot_index)

	# 3) Persist resources after confirmed transfer
	if gh_left_data and gh_left_data.resource_path != "":
		ResourceSaver.save(gh_left_data, gh_left_data.resource_path)
	if gh_right_data and gh_right_data.resource_path != "":
		ResourceSaver.save(gh_right_data, gh_right_data.resource_path)

func _on_robot_task_error(cmd_id: int, reason: String) -> void:
	# Mark the task as failed so the UI can show it
	for entry in transfer_log:
		if entry.get("cmd_id") == cmd_id:
			entry["status"] = "error"
			entry["error_reason"] = reason
			break

func _on_robot_connection_error(cmd_id: int) -> void:
	for entry in transfer_log:
		if entry.get("cmd_id") == cmd_id:
			entry["status"] = "error"
			entry["error_reason"] = "sin_conexion"
			break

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
	
	var pot_index = 0  # Sequential counter — only advances for non-assigned batches
	var all_positions: Array[Vector2] = []
	
	for batch in gh_data.plant_batches:
		# Determine starting pot index for this batch
		var start_index: int
		if batch.assigned_slot_index >= 0:
			start_index = batch.assigned_slot_index  # Pinned position
			# Do NOT advance pot_index — assigned batches live outside the sequential flow
		else:
			start_index = pot_index
			pot_index += batch.batch_amount  # Advance only for sequential batches
		
		# Pre-calculate all pot positions for this batch
		var batch_positions = calculate_batch_pot_positions(
			null,
			start_index,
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
			"pot_positions": batch_positions,
			"batch_resource": batch
		}
		active_batch.append(new_order)
		print("Order Started: ", batch.plant_info.plant_name, " | Time: ", batch.batch_time, " | Positions: ", batch_positions.size())
	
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
# Transfer a plant to a specific slot (e.g. "A-3") or to the next free slot if dest_slot_id is empty.
func queue_plant_collection(pot_pos: Vector2, origin_greenhouse, destination_greenhouse, flowerpot_node: Node, batch_order: Dictionary, dest_slot_id: String = ""):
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
	var dest_pot_pos = Vector2.ZERO

	if dest_slot_id != "":
		# --- Manual slot assignment ---
		var parsed = parse_slot_id(dest_slot_id)
		if not parsed.is_empty():
			dest_pot_pos = slot_id_to_position(dest_slot_id)
			# Register the required column so greenhouse.gd expands on next load
			var col_needed: int = parsed["col_1based"]
			var dest_path = dest_gh_data.resource_path
			if not min_required_columns.has(dest_path) or min_required_columns[dest_path] < col_needed:
				min_required_columns[dest_path] = col_needed
				print("[GameManager] Slot ", dest_slot_id, ": min_required_columns[", dest_path, "] = ", col_needed)
		else:
			push_error("[GameManager] Invalid dest_slot_id: " + dest_slot_id)
	else:
		# --- Auto: next free position ---
		var dest_result = calculate_next_free_pos(dest_gh_data)
		if dest_result.has("position"):
			dest_pot_pos = dest_result["position"]
		else:
			print("[GameManager] WARNING: Could not calculate destination position!")

	# --- Log this transfer ---
	var _log_source = position_to_slot_id(pot_pos)
	var _log_dest: String
	if dest_slot_id != "":
		_log_dest = dest_slot_id
	elif dest_pot_pos != Vector2.ZERO:
		var _resolved = position_to_slot_id(dest_pot_pos)
		_log_dest = _resolved if _resolved != "" else "Automático"
	else:
		_log_dest = "Automático"
	var _log_plant = batch_order.get("plant_res") as Plant
	transfer_log.append({
		"plant_name": _log_plant.plant_name if _log_plant else "?",
		"plant_icon": _log_plant.plant_icon if _log_plant else null,
		"source_slot_id": _log_source,
		"dest_slot_id": _log_dest,
		"batch_ref": batch_order.get("batch_resource")
	})
	print("[GameManager] Logged transfer: ", _log_source, " -> ", _log_dest)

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
	
	# Capture dest_target_index before the lambda so it's baked in by value
	var dest_target_index: int = slot_id_to_index(dest_slot_id) if dest_slot_id != "" else -1

	# Logic to ADD plant to destination AND fill pot visually
	RobotManager.queue_execute(func():
		add_plant_to_greenhouse(destination_greenhouse, batch_order["plant_res"], dest_target_index)

		# Visual update: Fill the pot
		var current_scene = get_tree().current_scene
		if current_scene.has_method("fill_pot_at"):
			current_scene.fill_pot_at(dest_pot_pos, batch_order["plant_res"])

		print("[GameManager] Delivered plant to destination (slot_index=", dest_target_index, ")")
			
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

# ============================================================
# High-level transfer API
# ============================================================
# Transfer one plant from source_slot_id in the source greenhouse
# to dest_slot_id in the destination greenhouse.
# If dest_slot_id is omitted, the next free slot is used.
# If the destination column does not yet exist, it will be created
# automatically when the greenhouse scene next loads.
#
# Example:
#   GameManager.queue_plant_transfer(
#       Greenhouse.GhLocation.Left,  "A-3",
#       Greenhouse.GhLocation.Right, "B-5")
#
func queue_plant_transfer(
		origin_gh: Greenhouse.GhLocation,
		source_slot_id: String,
		dest_gh: Greenhouse.GhLocation,
		dest_slot_id: String = "") -> void:

	var source_data = gh_left_data if origin_gh == Greenhouse.GhLocation.Left else gh_right_data

	# Validate source slot
	var source_index = slot_id_to_index(source_slot_id)
	if source_index < 0:
		push_error("[GameManager] queue_plant_transfer: invalid source slot '" + source_slot_id + "'")
		return

	var source_pos = slot_id_to_position(source_slot_id)
	if source_pos == Vector2.ZERO:
		push_error("[GameManager] queue_plant_transfer: could not resolve position for '" + source_slot_id + "'")
		return

	# Find the batch that occupies this slot
	var target_batch = find_batch_at_index(source_data, source_index)
	if not target_batch:
		push_error("[GameManager] queue_plant_transfer: no plant at slot '" + source_slot_id + "' in source greenhouse")
		return

	print("[GameManager] Transferring '", target_batch.plant_info.plant_name,
		"' from ", source_slot_id, " -> ", dest_slot_id if dest_slot_id != "" else "<next free>")

	# In real robot mode, enqueue the UDP command and skip the simulation.
	if app_mode == AppMode.REAL_ROBOT:
		var dest_data = gh_left_data if dest_gh == Greenhouse.GhLocation.Left else gh_right_data
		var effective_dest = dest_slot_id if dest_slot_id != "" else get_next_free_slot_id(dest_data)
		var cmd_id = UDPClient.enqueue_transfer(source_slot_id, effective_dest)
		transfer_log.append({
			"plant_name":    target_batch.plant_info.plant_name,
			"plant_icon":    target_batch.plant_info.plant_icon,
			"source_slot_id": source_slot_id,
			"dest_slot_id":   effective_dest,
			"origin_gh":      origin_gh,
			"dest_gh":        dest_gh,
			"batch_ref":      target_batch,
			"cmd_id":         cmd_id,
			"status":         "queued"
		})
		return

	var dummy_order = {
		"batch_resource": target_batch,
		"amount": 1,
		"plant_res": target_batch.plant_info,
		"origin_loc": origin_gh
	}

	queue_plant_collection(source_pos, origin_gh, dest_gh, null, dummy_order, dest_slot_id)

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

		# Remove from transfer_log (one entry per pick-up)
		for _i in range(transfer_log.size() - 1, -1, -1):
			if transfer_log[_i].get("batch_ref") == batch:
				transfer_log.remove_at(_i)
				break

		# DEFER DELETION: Do not remove batch here. 
		# It will be removed in cleanup_and_reset_greenhouse on scene load.
		if batch.batch_amount <= 0:
			print("[GameManager] Batch finished (logically). Waiting for scene reload to delete.")

# Add 1 plant to destination greenhouse (find existing batch or create new)
# at_slot_index: if >= 0, pins the new plant to that specific pot index.
# If -1 (default), uses the next free sequential slot.
func add_plant_to_greenhouse(location, plant_info: Plant, at_slot_index: int = -1):
	var gh_data = gh_left_data if location == Greenhouse.GhLocation.Left else gh_right_data

	if gh_data.plant_batches == null:
		gh_data.plant_batches = []

	var resource_path = gh_data.resource_path
	if not greenhouse_positions.has(resource_path):
		greenhouse_positions[resource_path] = [] as Array[Vector2]
	var all_positions = greenhouse_positions[resource_path]

	if at_slot_index >= 0:
		# --- Pinned placement: create a standalone batch at the exact slot ---
		var new_batch = PlantBatch.new()
		new_batch.plant_info = plant_info
		new_batch.batch_amount = 1
		new_batch.batch_time = 0
		new_batch.assigned_slot_index = at_slot_index
		gh_data.plant_batches.append(new_batch)
		var slot_pos = calculate_batch_pot_positions(null, at_slot_index, 1)
		if not slot_pos.is_empty():
			all_positions.append(slot_pos[0])
		print("[GameManager] Placed '", plant_info.plant_name, "' at slot index ", at_slot_index)
	else:
		# --- Sequential placement ---
		# Compute next free position BEFORE modifying batches
		var next_free = calculate_next_free_pos(gh_data)

		# Find an existing sequential batch for the same plant to merge into
		var target_batch: PlantBatch = null
		for batch in gh_data.plant_batches:
			if batch.assigned_slot_index < 0 and batch.plant_info == plant_info:
				target_batch = batch
				break

		if target_batch:
			target_batch.batch_amount += 1
			print("[GameManager] Incremented batch '", plant_info.plant_name, "' to ", target_batch.batch_amount)
		else:
			var new_batch = PlantBatch.new()
			new_batch.plant_info = plant_info
			new_batch.batch_amount = 1
			new_batch.batch_time = 0
			new_batch.assigned_slot_index = -1
			gh_data.plant_batches.append(new_batch)
			print("[GameManager] Created batch for '", plant_info.plant_name, "'")

		if next_free.has("position"):
			all_positions.append(next_free["position"])
			print("[GameManager] Added position ", next_free["position"], " for ", resource_path)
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
