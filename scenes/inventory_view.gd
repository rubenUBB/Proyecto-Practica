extends CanvasLayer

@onready var left_list: VBoxContainer = %LeftBatchList
@onready var right_list: VBoxContainer = %RightBatchList
@onready var control: Control = $Control

const BATCH_ROW_SCENE = preload("res://scenes/inventory_batch_row.tscn")
const PLANTING_ROW_SCENE = preload("res://scenes/inventory_planting_row.tscn")

func _gh_left_path() -> String:
	return GameManager.gh_left_data.resource_path

func _gh_right_path() -> String:
	return GameManager.gh_right_data.resource_path

func _ready() -> void:
	control.modulate.a = 0
	var tween = create_tween()
	tween.tween_property(control, "modulate:a", 1.0, 0.3)
	load_data()

func _on_new_plant_button_pressed() -> void:
	var row = PLANTING_ROW_SCENE.instantiate()
	left_list.add_child(row)


func load_data():
	_cleanup_empty_batches(_gh_left_path())
	_cleanup_empty_batches(_gh_right_path())
	_fill_list(_gh_left_path(), left_list, true)
	_fill_list(_gh_right_path(), right_list, false)

func _cleanup_empty_batches(path: String):
	var gh = load(path) as Greenhouse
	if not gh:
		return
	GameManager.cleanup_and_reset_greenhouse(gh)

func _fill_list(path: String, container: VBoxContainer, is_left: bool):
	for child in container.get_children(): child.queue_free()
	
	var gh = load(path) as Greenhouse
	if not gh: return
	
	for batch in gh.plant_batches:
		if batch.batch_amount <= 0:
			continue
		var row = BATCH_ROW_SCENE.instantiate()
		container.add_child(row)
		row.setup(batch, is_left)

func _on_save_button_pressed() -> void:
	_save_greenhouse(_gh_left_path(), left_list)
	_save_greenhouse(_gh_right_path(), right_list)
	print("Cambios guardados exitosamente.")
	close_view()

func _save_greenhouse(path: String, container: VBoxContainer):
	var gh = load(path) as Greenhouse
	if not gh: return
	
	var new_batches: Array[PlantBatch] = []
	
	for row in container.get_children():
		if row.is_queued_for_deletion(): continue
		
		var data = row.get_updated_data()
		# We create a new PlantBatch resource or update the existing one
		# To be safe and clean, let's update existing ref or create new
		var batch = PlantBatch.new()
		batch.plant_info = data.plant_info
		batch.batch_amount = data.quantity
		batch.batch_time = data.time
		
		# Only add if quantity > 0
		if batch.batch_amount > 0:
			new_batches.append(batch)
	
	gh.plant_batches = new_batches
	ResourceSaver.save(gh, path)
	
	GameManager.load_batches_from_greenhouse(GameManager.gh_left_data, GameManager.gh_left_data.resource_path)
	GameManager.load_batches_from_greenhouse(GameManager.gh_right_data, GameManager.gh_right_data.resource_path)

func _on_close_button_pressed() -> void:
	close_view()

func close_view():
	var tween = create_tween()
	tween.tween_property(control, "modulate:a", 0.0, 0.2)
	tween.finished.connect(queue_free)
