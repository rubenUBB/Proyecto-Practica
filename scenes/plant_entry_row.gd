extends VBoxContainer

signal deleted

@onready var option_button: OptionButton = $HBoxContainer/OptionButton
@onready var quantity_input: LineEdit = $HBoxContainer/QuantityInput
@onready var time_input: LineEdit = $HBoxContainer/TimeInput

func _ready() -> void:
	# Hardcoded vegetables as requested
	var veggies = ["Tomate", "Lechuga", "Zanahoria"]
	for veg in veggies:
		option_button.add_item(veg)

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
