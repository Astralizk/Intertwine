extends CharacterBody2D

@export var player_number := 1
@export var move_duration := 0.11
@export var repeat_delay := 0.07

@export var wind_cooldown := 0.3
@export var cloak_cooldown := 2.0
@export var curse_max_range := 7


@onready var grid_manager = get_parent().get_node("GridManager")


var grid_position: Vector2i
var is_moving := false
var move_timer := 0.0
var last_direction := Vector2i.ZERO
var facing_direction := Vector2i.DOWN
var wind_cooldowns := {}
var aerial_tiles: Dictionary = {}
var curse_path: Array[Vector2i] = []


func _ready():
	grid_position = grid_manager.world_to_grid(position)
	position = grid_manager.grid_to_world(grid_position)
	grid_manager.register_player(self, grid_position)

func get_input_direction() -> Vector2i:
	var direction := Vector2i.ZERO
	if player_number == 1:
		direction.x = int(Input.is_action_pressed("P1 RIGHT")) - int(Input.is_action_pressed("P1 LEFT"))
		direction.y = int(Input.is_action_pressed("P1 DOWN")) - int(Input.is_action_pressed("P1 UP"))
	else:
		direction.x = int(Input.is_action_pressed("P2 RIGHT")) - int(Input.is_action_pressed("P2 LEFT"))
		direction.y = int(Input.is_action_pressed("P2 DOWN")) - int(Input.is_action_pressed("P2 UP"))
	if direction.x != 0:
		direction.y = 0
		
	return direction

func _process(delta):
	var direction := get_input_direction()
	if direction != last_direction:
		move_timer = 0.0
		last_direction = direction
		
	if direction != Vector2i.ZERO:
		facing_direction = direction
		
	if is_moving:
		return
	handle_wind_abilities()
	if direction == Vector2i.ZERO:
		move_timer = 0.0
		return
			
	move_timer -= delta
	if move_timer <= 0.0:
		move_to_tile(direction)
		move_timer = repeat_delay
			
func move_to_tile(direction: Vector2i):
	var target_tile := grid_position + direction
	
	if not grid_manager.move_player(grid_position, target_tile):
		return
		
	is_moving = true
	
	var tween := create_tween()
	tween.tween_property(self, "position", grid_manager.grid_to_world(target_tile), move_duration)
	await tween.finished
	
	grid_position = target_tile
	is_moving = false
	move_timer = 0.0

func handle_wind_abilities():
	if Input.is_action_just_pressed("WIND 1"):
		tectonic_movement()
		
	if Input.is_action_just_pressed("WIND 2"):
		aerial_draft()
		
	if Input.is_action_just_pressed("WIND 3"):
		windmasters_cloak()
		
	if Input.is_action_just_pressed("WIND 4"):
		lords_wind()
		
	if Input.is_action_just_pressed("WIND 5"):
		breezes_curse()
		
func get_front_tile() -> Vector2i:
	return grid_position + facing_direction
	
#tecmove
func tectonic_movement():
	var target = get_front_tile()
	var destination = target + facing_direction
	
	if not grid_manager.is_tile_occupied(target):
		return
		
	if not grid_manager.is_inside_arena(destination):
		return
		
	var object = grid_manager.occupied_tiles[target]
	
	if object is bool or object == self:
		return
		
	if grid_manager.is_tile_occupied(destination):
		return
		
	grid_manager.occupied_tiles.erase(target)
	grid_manager.occupied_tiles[destination] = object
	
	object.grid_position = destination
	var tween = create_tween()
	tween.tween_property(object, "position", grid_manager.grid_to_world(destination), 0.2)

#updraft
func aerial_draft():
	print("AERIAL DRAFT ACTIVATED")
	var target = get_front_tile()
	print("target:", target)
	print("occupied: ", grid_manager.is_tile_occupied(target))
	if not grid_manager.is_tile_occupied(target):
		return
		
	var object = grid_manager.occupied_tiles[target]
	
	if object is bool or object == self:
		return
		
	if aerial_tiles.has(target):
		return
		
	aerial_tiles[target] = object
	object.position.y -= 48
	
	print("aerotile created: ", target)
#windmadsterds cloak

func windmasters_cloak():
	var destination = grid_position
	
	for i in range(1, 5):
		var next_tile = grid_position + facing_direction * i
		if not grid_manager.is_inside_arena(next_tile):
			break
			
		if grid_manager.is_tile_occupied(next_tile):
			break
			
		destination = next_tile
		
	if destination == grid_position:
		return
		
	var old_tile = grid_position
	
	grid_manager.occupied_tiles.erase(old_tile)
	grid_manager.occupied_tiles[destination] = true
	grid_position = destination
	
	var tween = create_tween()
	tween.tween_property(self, "position", grid_manager.grid_to_world(destination), 0.15)
	
#lord in yellows wind 
func lords_wind():
	for i in range(1, 4):
		var target = grid_position + facing_direction * i
		var destination = target + facing_direction
		
		if not grid_manager.is_inside_arena(target):
			break
			
		if not grid_manager.is_tile_occupied(target):
			continue
			
		var object = grid_manager.occupied_tiles[target]
		
		if object == true or object == self:
			continue
			
		if not grid_manager.is_inside_arena(destination):
			continue
			
		if grid_manager.is_tile_occupied(destination):
			continue
			
		grid_manager.occupied_tiles.erase(target)
		grid_manager.occupied_tiles[destination] = object
		
		object.grid_position = destination
		var tween = create_tween()
		tween.tween_property(object, "position", grid_manager.grid_to_world(destination), 0.12)
		
#BREEZE CYRSE
func breezes_curse():
	var target = get_front_tile()
	curse_path.clear()
	
	for i in range(1, curse_max_range + 1):
		var tile = grid_position + facing_direction * i
		if not grid_manager.is_inside_arena(tile):
			break
			
		curse_path.append(tile)
		
	for i in range(curse_path.size() - 1, -1, -1):
		var tile = curse_path[i]
		var destination = tile + facing_direction
		
		if not grid_manager.is_tile_occupied(tile):
			continue
			
		var object = grid_manager.occupied_tiles[tile]
		if object == true or object == self:
			continue
			
		if not grid_manager.is_inside_arena(destination):
			continue
			
		if grid_manager.is_tile_occupied(destination):
			continue
			
		grid_manager.occupied_tiles.erase(tile)
		grid_manager.occupied_tiles[destination] = object
		
		object.grid_position = destination
		var tween = create_tween()
		tween.tween_property(object, "position", grid_manager.grid_to_world(destination), 0.12)
