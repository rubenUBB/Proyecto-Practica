extends PanelContainer

signal context_requested(slot: Node, global_pos: Vector2)

var plant_info: Plant
var batch_ref: PlantBatch
var pot_pos: Vector2
var is_marked: bool = false
var base_color: Color = Color(0.2, 0.2, 0.2, 1)

@onready var icon: TextureRect = $Icon
@onready var weeks_label: Label = $WeeksLabel

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func setup(plant: Plant, batch: PlantBatch, pos: Vector2, color: Color, weeks_left: int) -> void:
	plant_info = plant
	batch_ref = batch
	pot_pos = pos
	base_color = color
	if plant_info:
		icon.texture = plant_info.plant_icon
	weeks_label.text = str(weeks_left)
	_apply_style()

func set_marked(value: bool) -> void:
	is_marked = value
	_apply_style()

func _apply_style() -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = base_color
	style.set_border_width_all(2)
	style.border_color = Color(1, 0.85, 0.2, 1) if is_marked else Color(0.1, 0.1, 0.1, 0.8)
	add_theme_stylebox_override("panel", style)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		emit_signal("context_requested", self, get_global_mouse_position())
