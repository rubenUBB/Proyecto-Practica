extends Node2D

@onready var crop_sprite: Sprite2D = $crop/Sprite2D

# Frame mapping for different plants (based on crops.png spritesheet)
# You can expand this dictionary as you add more plant types
const PLANT_FRAMES = {
	"Tomate": 29,
	"Zanahoria": 17,
	# Add more plants here as needed
}

func setup(plant: Plant) -> void:
	if plant and plant.plant_name in PLANT_FRAMES:
		crop_sprite.frame = PLANT_FRAMES[plant.plant_name]
		crop_sprite.visible = true
	else:
		# Unknown plant or null - hide the crop
		crop_sprite.visible = false
