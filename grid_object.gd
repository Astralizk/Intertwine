extends Node2D


@onready var grid_manager = get_parent().get_node("GridManager")

var grid_position: Vector2i

func _ready():
	grid_position = grid_manager.world_to_grid(position)
	position = grid_manager.grid_to_world(grid_position)
	if not grid_manager.register_object(self, grid_position):
		queue_free()
