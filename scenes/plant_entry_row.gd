extends VBoxContainer

signal deleted

@onready var option_button: OptionButton = $HBoxContainer/OptionButton
@onready var quantity_input: LineEdit = $HBoxContainer/QuantityInput
@onready var time_input: LineEdit = $HBoxContainer/TimeInput

func _ready() -> void:
	load_plants_from_resources()

func load_plants_from_resources() -> void:
	var path = "res://resources/Plant/"
	var dir = DirAccess.open(path)
	
	# Access the internal popup to customize it locally
	var popup = option_button.get_popup()
	
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		
		while file_name != "":
			if !dir.current_is_dir() and file_name.ends_with(".tres"):
				var res = load(path + file_name)
				if res is Plant:
					# Add item with name and icon
					var index = option_button.item_count
					option_button.add_item(res.plant_name)
					
					if res.plant_icon:
						option_button.set_item_icon(index, res.plant_icon)
					
					# Disable the selection checkmarks/dots for this specific item
					popup.set_item_as_checkable(index, false)
					popup.set_item_as_radio_checkable(index, false)
					
					# Store the resource path in metadata
					option_button.set_item_metadata(index, path + file_name)
			
			file_name = dir.get_next()
		dir.list_dir_end()
		
		# Local theme overrides: affecting ONLY this popup instance
		popup.add_theme_constant_override("h_separation", 8)
		# Removes the reserved space for checks/dots
		popup.add_theme_constant_override("check_v_offset", 0)
		
		option_button.add_theme_constant_override("icon_max_width", 16)
	else:
		print("An error occurred when trying to access the path: ", path)

func _on_delete_button_pressed() -> void:
	deleted.emit()
	queue_free()

# Data accessors for later use
func get_data() -> PlantBatch:
	var batch = PlantBatch.new()
	var plant_path = option_button.get_item_metadata(option_button.selected)
	
	if plant_path:
		batch.plant_info = load(plant_path)
	
	batch.batch_amount = int(quantity_input.text)
	batch.batch_time = int(time_input.text)
	
	return batch
