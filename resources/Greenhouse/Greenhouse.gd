extends Resource
class_name Greenhouse

enum GhLocation {Left, Right}
@export var greenhouse_location: GhLocation
@export var plant_batches: Array[PlantBatch]
