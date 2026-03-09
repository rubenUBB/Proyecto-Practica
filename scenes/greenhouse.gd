extends Node2D

const START_X = 536
const START_Y = 166
const X_GAP = -16
const Y_GAP = 32

@export var EDGE_COLUMN_X: int = 21

@onready var flowerpot = preload("res://scenes/flowerpot.tscn")

@onready var pots_container = $flowerpots

var gh_data: Greenhouse

const DEFAULT_COLUMNS = 14

@export var pot_scene: PackedScene 
@export var floor_layer: TileMapLayer
@export var wall_layer: TileMapLayer

func _ready() -> void:
	# Get the resource path from GameManager (set when clicking greenhouse in world)
	var path = GameManager.current_greenhouse_path
	if path.is_empty():
		push_error("[Greenhouse] No greenhouse path set in GameManager!")
		return
	
	# Load the specific greenhouse resource (left or right)
	gh_data = load(path) as Greenhouse
	if not gh_data:
		push_error("[Greenhouse] Failed to load greenhouse resource: " + path)
		return
	
	# Determine scene name for RobotManager
	var scene_name = ""
	
	print("[Greenhouse] Determining scene name for path: ", path)
	print("[Greenhouse] gh_data has greenhouse_location: ", "greenhouse_location" in gh_data)
	
	# Try to use greenhouse_location if it exists
	if "greenhouse_location" in gh_data and gh_data.greenhouse_location != null:
		print("[Greenhouse] Using greenhouse_location: ", gh_data.greenhouse_location)
		if gh_data.greenhouse_location == Greenhouse.GhLocation.Left:
			scene_name = "greenhouse_left"
		else:
			scene_name = "greenhouse_right"
	else:
		# Fallback: detect from filename
		print("[Greenhouse] No greenhouse_location, detecting from path")
		print("[Greenhouse] path.to_lower() = ", path.to_lower())
		print("[Greenhouse] 'left' in path = ", "left" in path.to_lower())
		print("[Greenhouse] 'right' in path = ", "right" in path.to_lower())
		
		if "left" in path.to_lower():
			scene_name = "greenhouse_left"
			print("[Greenhouse] Matched 'left'")
		elif "right" in path.to_lower():
			scene_name = "greenhouse_right"
			print("[Greenhouse] Matched 'right'")
		else:
			scene_name = "greenhouse_left"  # Default
			print("[Greenhouse] No match, using default")
		print("[Greenhouse] WARNING: greenhouse_location not set, detected from path: ", scene_name)
	
	print("[Greenhouse] Loaded: ", path, " as scene: ", scene_name)
	# NOTE: Don't set RobotManager.current_scene here - that tracks where the robot IS working,
	# not which greenhouse you're viewing. Robot tasks set it via check_queue().
	
	# CRITICAL: Find the robot in this scene and set its current_scene to match this greenhouse
	var robot = find_child("robot", true, false)
	if robot and robot.has_method("set"):
		var old_scene = robot.current_scene
		robot.current_scene = scene_name
		print("[Greenhouse] Changed robot.current_scene from ", old_scene, " to ", scene_name)
		
		# CRITICAL: Re-register the robot with the new scene name
		RobotManager.unregister_robot()
		RobotManager.register_robot(scene_name, robot)
		print("[Greenhouse] Re-registered robot with scene: ", scene_name)
	else:
		print("[Greenhouse] WARNING: Could not find robot node!")
	
	# Handle empty greenhouses (no plant batches)
	if not gh_data.plant_batches or gh_data.plant_batches.size() == 0:
		print("[Greenhouse] No plant batches, greenhouse is empty")
		return
	
	var total_pots_count = 0
	for batch in gh_data.plant_batches:
		total_pots_count += batch.batch_amount
		
	check_and_expand_room(total_pots_count)
	
	# Get all pre-calculated positions from GameManager using the resource path
	var all_positions = GameManager.get_greenhouse_pot_positions_by_path(path)
	
	if all_positions.is_empty():
		print("[Greenhouse] No pre-calculated positions available for: ", path)
		return
	
	# Spawn pots using pre-calculated positions
	var pos_index = 0
	for batch in gh_data.plant_batches:
		for j in range(batch.batch_amount):
			if pos_index < all_positions.size():
				spawn_pot(all_positions[pos_index], batch)
				pos_index += 1

func check_and_expand_room(total_pots: int):
	var columns_from_pots = ceil(total_pots / 2.0)

	# Check if any pinned (assigned) batch requires more columns than sequential fill would
	var columns_from_assigned = 0
	if gh_data and gh_data.plant_batches:
		for batch in gh_data.plant_batches:
			if batch.assigned_slot_index >= 0:
				var last_index = batch.assigned_slot_index + batch.batch_amount - 1
				var col_needed = last_index / 2 + 1  # 1-based column count
				columns_from_assigned = max(columns_from_assigned, col_needed)

	# Also respect manual slot reservations from GameManager (e.g. in-flight transfers)
	var manual_min_cols: int = 0
	if gh_data and gh_data.resource_path != "":
		manual_min_cols = GameManager.min_required_columns.get(gh_data.resource_path, 0)

	var columns_needed = max(max(columns_from_pots, columns_from_assigned), manual_min_cols)

	if columns_needed > DEFAULT_COLUMNS:
		var extra_cols = (columns_needed - DEFAULT_COLUMNS) + 1
		print("Expanding room by ", extra_cols, " columns (auto=", columns_from_pots,
			", assigned=", columns_from_assigned, ", manual_min=", manual_min_cols,
			", Source X: ", EDGE_COLUMN_X, ")")
		expand_tilemaps(extra_cols)

func expand_tilemaps(extra_columns: int):
	var center_y_map = floor_layer.local_to_map(Vector2(START_X, START_Y)).y
	
	var scan_range = range(center_y_map - 10, center_y_map + 10)
	
	for i in range(1, extra_columns + 1):
		var target_x = EDGE_COLUMN_X - i # 20, 19, 18...
		
		for y in scan_range:
			var source_pos = Vector2i(EDGE_COLUMN_X, y)
			var target_pos = Vector2i(target_x, y)
			copy_tile(floor_layer, source_pos, target_pos)

		for y in scan_range:
			var source_pos = Vector2i(EDGE_COLUMN_X, y)
			var target_pos = Vector2i(target_x, y)
			copy_tile(wall_layer, source_pos, target_pos)

func copy_tile(layer: TileMapLayer, source: Vector2i, target: Vector2i):
	var source_id = layer.get_cell_source_id(source)
	
	if source_id != -1:
		var atlas = layer.get_cell_atlas_coords(source)
		var alt = layer.get_cell_alternative_tile(source)
		
		layer.set_cell(target, source_id, atlas, alt)

func spawn_pot(position: Vector2, batch_data: PlantBatch):
	var new_pot = pot_scene.instantiate()
	
	pots_container.add_child(new_pot)
	
	# Use the pre-calculated position
	new_pot.position = position
	new_pot.get_node("crop/Sprite2D").frame_coords = Vector2i(5, batch_data.plant_info.sprite_coord)

func remove_pot_at(pos: Vector2):
	# Find pot in children closest to this position
	var threshold = 5.0 # pixels
	
	for child in pots_container.get_children():
		if child.position.distance_to(pos) < threshold:
			print("[Greenhouse] Hiding crop at ", pos)
			var crop_node = child.get_node_or_null("crop")
			if crop_node:
				crop_node.visible = false
			return
	
	print("[Greenhouse] WARNING: No pot found at ", pos)

func spawn_empty_pot(pos: Vector2):
	# Check if pot already exists at this position
	var threshold = 5.0
	for child in pots_container.get_children():
		if child.position.distance_to(pos) < threshold:
			return # Already exists
			
	var new_pot = pot_scene.instantiate()
	pots_container.add_child(new_pot)
	new_pot.position = pos
	
	# Hide crop initially
	var crop = new_pot.get_node_or_null("crop")
	if crop:
		crop.visible = false
	print("[Greenhouse] Spawned empty pot at ", pos)

func fill_pot_at(pos: Vector2, plant_info: Resource):
	var threshold = 5.0
	for child in pots_container.get_children():
		if child.position.distance_to(pos) < threshold:
			var crop = child.get_node_or_null("crop")
			if crop:
				crop.visible = true
				if plant_info:
					# Assuming crop has a Sprite2D child
					var sprite = crop.get_node_or_null("Sprite2D")
					if sprite:
						sprite.frame_coords = Vector2i(5, plant_info.sprite_coord)
			print("[Greenhouse] Filled pot at ", pos)
			return
	print("[Greenhouse] WARNING: Could not find pot to fill at ", pos)
