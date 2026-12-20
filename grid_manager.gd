extends Node2D
@export var arena_width := 40
@export var arena_height := 23

@export var show_grid := true

const tile_size := 32

var occupied_tiles: Dictionary = {}

func _ready():
	queue_redraw()
	
func world_to_grid(pos: Vector2) -> Vector2i:
	return Vector2i(roundi(pos.x / tile_size), round(pos.y / tile_size))
	
func grid_to_world(tile: Vector2i) -> Vector2:
	return Vector2(tile.x, tile.y) * tile_size
	
func is_tile_occupied(tile: Vector2i) -> bool:
	return occupied_tiles.has(tile)
	
func register_player(player: Node2D, tile: Vector2i):
	occupied_tiles[tile] = player
	
func move_player(old_tile: Vector2i, new_tile: Vector2i) -> bool:
	if is_tile_occupied(new_tile):
		return false
	
	if not is_inside_arena(new_tile):
		return false
		
	occupied_tiles.erase(old_tile)
	occupied_tiles[new_tile] = true
	return true
func is_inside_arena(tile: Vector2i) -> bool:
	return (tile.x >= 0 and tile.y >= 0 and tile.x < arena_width and tile.y < arena_height)

func _draw():
#this func draws the area lmao
	if not show_grid:
		return
		
	for x in range(arena_width + 1):
		var start := Vector2(x * tile_size, 0)
		var end := Vector2(x * tile_size, arena_height * tile_size)
		draw_line(start, end, Color(0.4, 0.4, 0.4, 0.5))
		
	for y in range(arena_height + 1):
		var start := Vector2(0, y * tile_size)
		var end := Vector2(arena_width * tile_size, y * tile_size)
		draw_line(start, end, Color(0.4, 0.4, 0.4, 0.5))
		
func register_object(object: Node2D, tile: Vector2i) -> bool:
	if not is_inside_arena(tile) or is_tile_occupied(tile):
		return false
		
	occupied_tiles[tile] = object
	return true
