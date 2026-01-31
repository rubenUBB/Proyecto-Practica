extends HBoxContainer

@onready var option_button: OptionButton = %PlantSelector
@onready var quantity_input: LineEdit = %QuantityInput
@onready var time_input: LineEdit = %TimeInput

func _ready() -> void:
	load_plants()
	# Initial style: show only icon
	option_button.item_selected.connect(_on_plant_selected)

func load_plants() -> void:
	var path = "res://resources/Plant/"
	var dir = DirAccess.open(path)
	var popup = option_button.get_popup()
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if !dir.current_is_dir() and file_name.ends_with(".tres"):
				var res = load(path + file_name)
				if res is Plant:
					var index = option_button.item_count
					option_button.add_item(res.plant_name)
					option_button.set_item_icon(index, res.plant_icon)
					option_button.set_item_metadata(index, path + file_name)
					
					# Disable the selection checkmarks/dots
					popup.set_item_as_checkable(index, false)
					popup.set_item_as_radio_checkable(index, false)
					
			file_name = dir.get_next()
		dir.list_dir_end()
	
	# Narrow the button but keep popup wide
	popup.min_size.x = 120 # Width for the names in the list
	popup.add_theme_constant_override("h_separation", 10)
	popup.add_theme_font_size_override("font_size", 10) # Smaller font for plant names
	# Removes the reserved space for checks/dots
	popup.add_theme_constant_override("check_v_offset", 0)
	
	# Theme overrides to make the icon visible in a small square button
	option_button.add_theme_constant_override("h_separation", 0)
	option_button.add_theme_constant_override("arrow_margin", 0)
	# Remove internal paddings that push the icon out
	var empty_style = StyleBoxEmpty.new()
	option_button.add_theme_stylebox_override("normal", empty_style)
	option_button.add_theme_stylebox_override("hover", empty_style)
	option_button.add_theme_stylebox_override("pressed", empty_style)
	
	if option_button.item_count > 0:
		_on_plant_selected(0)

func _on_plant_selected(_index: int) -> void:
	# Hide text on the button itself but keep icon
	# We use a hack: set the text of the button to empty
	# Note: In Godot 4, OptionButton's text is updated automatically. 
	# To hide it, we can use theme colors or just clear it after the engine sets it.
	call_deferred("_clear_button_text")

func _clear_button_text():
	option_button.text = ""

func get_updated_data() -> Dictionary:
	var index = option_button.selected
	var plant_path = option_button.get_item_metadata(index)
	return {
		"plant_info": load(plant_path) if plant_path else null,
		"quantity": int(quantity_input.text),
		"time": int(time_input.text)
	}

func _on_delete_button_pressed() -> void:
	queue_free()
