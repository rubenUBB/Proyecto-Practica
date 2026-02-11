extends HBoxContainer

var batch_ref: PlantBatch
var is_left_gh: bool = true

@onready var icon_rect: TextureRect = %IconRect
@onready var quantity_input: LineEdit = %QuantityInput
@onready var time_input: LineEdit = %TimeInput
@onready var time_container: HBoxContainer = %TimeContainer

func setup(batch: PlantBatch, is_left: bool):
	batch_ref = batch
	is_left_gh = is_left
	
	if batch.plant_info:
		icon_rect.texture = batch.plant_info.plant_icon
		tooltip_text = batch.plant_info.plant_name
	
	quantity_input.text = str(batch.batch_amount)
	if is_left_gh:
		var remaining_seconds = GameManager.get_remaining_seconds_for_batch(batch)
		if remaining_seconds >= 0.0:
			var weeks_left = int(ceil(remaining_seconds / GameManager.SECONDS_PER_WEEK))
			time_input.text = str(weeks_left)
		else:
			time_input.text = str(batch.batch_time)
	else:
		time_input.text = str(batch.batch_time)
	
	# Hide time input if it's the right greenhouse
	time_container.visible = is_left_gh

func get_updated_data() -> Dictionary:
	return {
		"plant_info": batch_ref.plant_info,
		"quantity": int(quantity_input.text),
		"time": int(time_input.text) if is_left_gh else batch_ref.batch_time
	}

func _on_delete_button_pressed() -> void:
	queue_free()
