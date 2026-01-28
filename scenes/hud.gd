extends CanvasLayer

@onready var open_button: Button = %OpenPlantingButton

const PLANTING_FORM_SCENE = preload("res://scenes/planting_form.tscn")

func _on_open_planting_button_pressed() -> void:
	show_form()

func show_form() -> void:
	# Check if form is already open anywhere in the tree (searching by name)
	for child in get_children():
		if child.name == "PlantingForm":
			return
		
	var form = PLANTING_FORM_SCENE.instantiate()
	form.name = "PlantingForm"
	add_child(form)
	
	# Hide button when form is open
	open_button.hide()
	# Show button again when form is removed from tree
	form.tree_exited.connect(_on_form_closed)

func _on_form_closed():
	open_button.show()
