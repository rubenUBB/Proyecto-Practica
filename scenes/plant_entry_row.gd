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
	
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		
		while file_name != "":
			if !dir.current_is_dir() and file_name.ends_with(".tres"):
				var res = load(path + file_name)
				if res is Plant:
					option_button.add_item(res.plant_name)
					# Store the resource path or name in metadata if needed
					option_button.set_item_metadata(option_button.item_count - 1, path + file_name)
			
			file_name = dir.get_next()
		dir.list_dir_end()
	else:
		print("An error occurred when trying to access the path: ", path)

func _on_delete_button_pressed() -> void:
	deleted.emit()
	queue_free()

# Data accessors for later use
func get_data() -> Dictionary:
	return {
		"type": option_button.get_item_text(option_button.selected),
		"quantity": int(quantity_input.text),
		"travel_time": int(time_input.text)
	}
