extends CanvasLayer

@onready var row_container: VBoxContainer = %RowContainer
@onready var animation_player: AnimationPlayer = $AnimationPlayer

const PLANT_ROW_SCENE = preload("res://scenes/plant_entry_row.tscn")

func _ready() -> void:
	# Start hidden and fade in
	$Control.modulate.a = 0
	var tween = create_tween()
	tween.tween_property($Control, "modulate:a", 1.0, 0.3)
	
	# Add one row by default? User said "when pressed", but usually good to start with one or empty.
	# Let's keep it empty as requested ("al apretarlo se despliegue").
	pass

func _on_new_plant_button_pressed() -> void:
	var new_row = PLANT_ROW_SCENE.instantiate()
	row_container.add_child(new_row)

func _on_close_button_pressed() -> void:
	close_form()

func _on_aceptar_button_pressed() -> void:
	# Cargar el recurso del invernadero izquierdo
	var gh_path = "res://resources/Greenhouse/gh_left.tres"
	var greenhouse = load(gh_path) as Greenhouse
	
	if greenhouse:
		# Recolectar datos de cada fila y añadirlos a los existentes
		for row in row_container.get_children():
			if row.has_method("get_data"):
				var batch = row.get_data()
				greenhouse.plant_batches.append(batch)
		
		# Guardar los cambios de forma persistente
		var error = ResourceSaver.save(greenhouse, gh_path)
		if error == OK:
			print("Datos añadidos y guardados exitosamente en: ", gh_path)
		else:
			print("Error al guardar el recurso: ", error)
			
	close_form()

func close_form() -> void:
	var tween = create_tween()
	tween.tween_property($Control, "modulate:a", 0.0, 0.2)
	tween.finished.connect(queue_free)
