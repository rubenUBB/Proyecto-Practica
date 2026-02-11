extends CanvasLayer

@onready var control: Control = $Control
@onready var grid: GridContainer = %Grid
@onready var context_menu: PopupMenu = %ContextMenu
@onready var accept_button: Button = %AcceptButton
@onready var close_button: Button = %CloseButton

const SLOT_SCENE = preload("res://scenes/robot_inventory_slot.tscn")

var pending_slots: Array = []
var context_slot: Node = null
var batch_colors: Dictionary = {}

var palette: Array = [
	Color(0.27, 0.43, 0.57, 1),
	Color(0.52, 0.36, 0.52, 1),
	Color(0.38, 0.52, 0.33, 1),
	Color(0.63, 0.46, 0.29, 1),
	Color(0.32, 0.52, 0.56, 1),
	Color(0.56, 0.32, 0.32, 1),
	Color(0.35, 0.35, 0.58, 1),
	Color(0.58, 0.58, 0.32, 1)
]

func _ready() -> void:
	control.modulate.a = 0
	var tween = create_tween()
	tween.tween_property(control, "modulate:a", 1.0, 0.2)

	context_menu.clear()
	context_menu.add_item("Trasladar", 0)
	context_menu.id_pressed.connect(_on_context_menu_id_pressed)

	accept_button.pressed.connect(_on_accept_button_pressed)
	close_button.pressed.connect(_on_close_button_pressed)

	_build_grid()

func _build_grid() -> void:
	for child in grid.get_children():
		child.queue_free()

	pending_slots.clear()
	batch_colors.clear()

	var gh = GameManager.gh_left_data
	if not gh or not gh.plant_batches or gh.plant_batches.is_empty():
		_add_empty_label()
		return

	var color_index = 0
	var global_index = 0
	var slot_count = 0

	for batch in gh.plant_batches:
		if not batch:
			continue

		var offset = GameManager.batch_harvest_offsets.get(batch, 0)
		var remaining_seconds = GameManager.get_remaining_seconds_for_batch(batch)
		var weeks_left = batch.batch_time
		if remaining_seconds >= 0.0:
			weeks_left = int(ceil(remaining_seconds / GameManager.SECONDS_PER_WEEK))
		if batch.batch_amount > 0:
			var start_index = global_index + offset
			var positions = GameManager.calculate_batch_pot_positions(null, start_index, batch.batch_amount)
			if not batch_colors.has(batch):
				batch_colors[batch] = palette[color_index % palette.size()]
				color_index += 1

			for pos in positions:
				var slot = SLOT_SCENE.instantiate()
				grid.add_child(slot)
				slot.setup(batch.plant_info, batch, pos, batch_colors[batch], weeks_left)
				slot.context_requested.connect(_on_slot_context_requested)
				slot_count += 1

		global_index += batch.batch_amount + offset

	if slot_count == 0:
		_add_empty_label()

func _add_empty_label() -> void:
	var label = Label.new()
	label.text = "Sin plantas en el invernadero izquierdo."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(label)


func _on_slot_context_requested(slot: Node, global_pos: Vector2) -> void:
	context_slot = slot
	context_menu.popup(Rect2(global_pos, Vector2.ZERO))

func _on_context_menu_id_pressed(id: int) -> void:
	if id != 0:
		return
	if not context_slot:
		return
	if context_slot.is_marked:
		return

	context_slot.set_marked(true)
	pending_slots.append(context_slot)

func _on_accept_button_pressed() -> void:
	for slot in pending_slots:
		var order = {
			"batch_resource": slot.batch_ref,
			"plant_res": slot.plant_info,
			"amount": 1
		}
		GameManager.queue_plant_collection(
			slot.pot_pos,
			Greenhouse.GhLocation.Left,
			Greenhouse.GhLocation.Right,
			null,
			order
		)

	_close_view()

func _on_close_button_pressed() -> void:
	_close_view()

func _close_view() -> void:
	var tween = create_tween()
	tween.tween_property(control, "modulate:a", 0.0, 0.2)
	tween.finished.connect(queue_free)
