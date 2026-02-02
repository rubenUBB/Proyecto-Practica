extends Camera2D

@onready var left_area = $"areas/left area"
@onready var right_area = $"areas/right area"
@onready var left_sprite = left_area.find_child("Sprite2D")
@onready var right_sprite = right_area.find_child("Sprite2D")

@export var arrow_texture: Texture2D
@export var disable_texture: Texture2D

var left_fade_tween: Tween
var right_fade_tween: Tween
var move_tween: Tween

var fade_duration: float = 0.2
var move_step: float = 40.0
var left_limit: float = 200.0
var right_limit: float = 470.0

var left_mouse: bool = false
var right_mouse: bool = false
var back_mouse: bool = false

func _ready() -> void:
	left_sprite.modulate.a = 0.0
	right_sprite.modulate.a = 0.0

func set_limits(new_left: float, new_right: float) -> void:
	left_limit = new_left
	right_limit = new_right
	# Ensure camera is within new limits
	position.x = clamp(position.x, left_limit, right_limit)

func _process(_delta: float) -> void:
	if position.x == left_limit:
		left_sprite.texture = disable_texture
	else:
		left_sprite.texture = arrow_texture
	
	if position.x == right_limit:
		right_sprite.texture = disable_texture
	else:
		right_sprite.texture = arrow_texture

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("left_click"):
		if left_mouse:
			smooth_move(-move_step)
		elif right_mouse:
			smooth_move(move_step)
		elif back_mouse:
			RobotManager.current_scene = "world"
			get_tree().change_scene_to_file("res://scenes/world.tscn")

func smooth_move(amount: float) -> void:
	var target_x = clamp(position.x + amount, left_limit, right_limit)
	if move_tween: move_tween.kill()
	move_tween = create_tween()
	move_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	move_tween.tween_property(self, "position:x", target_x, 0.3)
	
func animate_fade(sprite: Sprite2D, target_alpha: float):
	var tween = create_tween()
	tween.tween_property(sprite, "modulate:a", target_alpha, fade_duration)


func _on_left_area_mouse_entered() -> void:
	left_mouse = true
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	animate_fade(left_sprite, 1.0)
func _on_left_area_mouse_exited() -> void:
	left_mouse = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	animate_fade(left_sprite, 0.0)

func _on_right_area_mouse_entered() -> void:
	right_mouse = true
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	animate_fade(right_sprite, 1.0)
func _on_right_area_mouse_exited() -> void:
	right_mouse = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	animate_fade(right_sprite, 0.0)


func _on_back_button_area_mouse_entered() -> void:
	back_mouse = true
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
func _on_back_button_area_mouse_exited() -> void:
	back_mouse = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
