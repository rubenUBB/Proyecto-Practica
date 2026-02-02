extends Node2D

# Constants for positioning
const TILE_SIZE = 16
const INITIAL_COLUMNS = 14
const START_X = 34 # Rightmost column (tile coordinate)
const TOP_ROW_Y = 10 # Top row tile Y
const BOTTOM_ROW_Y = 12 # Bottom row tile Y
const WALL_TOP_Y = 8 # Top wall row
const WALL_BOTTOM_Y = 9 # Bottom wall row

# References
@onready var plant_slots: Node2D = $PlantSlots
@onready var floor_layer: TileMapLayer = $"tile layers/floor layer"
@onready var wall_layer: TileMapLayer = $"tile layers/wall layer"
@onready var camera: Camera2D = $camera

const FLOWERPOT_SCENE = preload("res://scenes/flowerpot.tscn")

var current_greenhouse: Greenhouse

func _ready() -> void:
	# Get the resource path from GameManager
	var path = GameManager.current_greenhouse_path
	if path.is_empty():
		push_error("No greenhouse path set in GameManager!")
		return
	
	current_greenhouse = load(path) as Greenhouse
	if not current_greenhouse:
		push_error("Failed to load greenhouse resource: " + path)
		return
	
	_populate_plants()

func _populate_plants() -> void:
	# Clear any existing flowerpots
	for child in plant_slots.get_children():
		child.queue_free()
	
	# Count total plants
	var total_plants = 0
	for batch in current_greenhouse.plant_batches:
		total_plants += batch.batch_amount
	
	# Calculate columns needed (minimum is INITIAL_COLUMNS)
	var columns_needed = max(INITIAL_COLUMNS, int(ceil(float(total_plants) / 2.0)))
	
	# Always update camera limits based on greenhouse size
	_update_camera_limits(columns_needed)
	
	if total_plants == 0:
		return
	
	# Expand floor and walls if needed
	if columns_needed > INITIAL_COLUMNS:
		_expand_greenhouse(columns_needed)
	
	# Place flowerpots
	var current_column = START_X
	var current_row = TOP_ROW_Y # Start at top row
	var plants_placed = 0
	
	for batch in current_greenhouse.plant_batches:
		for i in range(batch.batch_amount):
			# Create flowerpot
			var flowerpot = FLOWERPOT_SCENE.instantiate()
			plant_slots.add_child(flowerpot)
			
			# Position it (convert tile coords to pixels)
			var pos_x = current_column * TILE_SIZE + TILE_SIZE / 2
			var pos_y = current_row * TILE_SIZE + TILE_SIZE / 2 - 2 # Offset up by 2px
			flowerpot.position = Vector2(pos_x, pos_y)
			
			# Setup the plant visual
			flowerpot.setup(batch.plant_info)
			
			plants_placed += 1
			
			# Alternate: top -> bottom -> next column
			if current_row == TOP_ROW_Y:
				current_row = BOTTOM_ROW_Y
			else:
				current_row = TOP_ROW_Y
				current_column -= 1 # Move left

func _expand_greenhouse(columns: int) -> void:
	# Add floor and wall tiles for extra columns beyond the initial 14
	var extra_columns = columns - INITIAL_COLUMNS
	var leftmost_initial = START_X - INITIAL_COLUMNS + 1 # Tile 21
	
	for col in range(extra_columns):
		var tile_x = leftmost_initial - col - 1
		
		# Add floor tiles for all 3 rows (10, 11, 12)
		for row in range(3):
			var tile_y = TOP_ROW_Y + row
			# Set floor tile (using source 1, atlas coords 8, 23)
			floor_layer.set_cell(Vector2i(tile_x, tile_y), 1, Vector2i(8, 23))
		
		# Add wall tiles (top and bottom windows)
		# Top wall - using atlas coords from the existing wall layer
		wall_layer.set_cell(Vector2i(tile_x, WALL_TOP_Y), 0, Vector2i(7, 21))
		wall_layer.set_cell(Vector2i(tile_x, WALL_BOTTOM_Y), 0, Vector2i(7, 22))

func _update_camera_limits(columns: int) -> void:
	# Calculate greenhouse boundaries in pixels
	# Rightmost tile is START_X (34), leftmost depends on column count
	var rightmost_tile_x = START_X
	var leftmost_tile_x = START_X - columns + 1
	
	# Convert to pixel coordinates (center of tiles)
	var right_edge = (rightmost_tile_x + 1) * TILE_SIZE # Right edge of rightmost tile
	var left_edge = leftmost_tile_x * TILE_SIZE # Left edge of leftmost tile
	
	# Camera limits should keep the greenhouse visible
	# Assuming a viewport that shows ~180px width at 2.5x zoom (450px / 2.5)
	var half_viewport = 90.0
	
	var new_right_limit = right_edge - half_viewport
	var new_left_limit = left_edge + half_viewport
	
	# Set the limits
	camera.set_limits(new_left_limit, new_right_limit)
	
	# Position camera at the right side initially
	camera.position.x = new_right_limit

func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/world.tscn")
