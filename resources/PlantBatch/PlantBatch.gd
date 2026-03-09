extends Resource
class_name PlantBatch

@export var plant_info: Plant
@export var batch_amount: int
@export var batch_time: int
## -1 means sequential auto-fill; >= 0 means this batch is pinned to that exact pot index.
@export var assigned_slot_index: int = -1
