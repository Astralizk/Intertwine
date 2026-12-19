
extends CharacterBody2D

@export var player_number := 1
@export var move_duration := 0.11
@export var repeat_delay := 0.07

@export var wind_cooldown := 0.3
@export var cloak_cooldown := 2.0
@export var curse_max_range := 7
@export var max_health := 100


@onready var grid_manager = get_parent().get_node("GridManager")
@onready var snake_boss = get_parent().get_node_or_null("SnekBoss")
@onready var player_sprite: AnimatedSprite2D = $PlayerSprite


var grid_position: Vector2i
var is_moving := false
var move_timer := 0.0
var last_direction := Vector2i.ZERO
var facing_direction := Vector2i.DOWN
var wind_cooldowns := {}
var aerial_tiles: Dictionary = {}
var curse_path: Array[Vector2i] = []
var health := 100
var game_over := false

var aiming := false
var aim_direction := Vector2i.DOWN
var selected_ability := 0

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
	
	if handle_aiming():
		update_sprite(Vector2i.ZERO)
		return
		
	var direction := get_input_direction()
	if direction != last_direction:
		move_timer = 0.0
		last_direction = direction

	if direction != Vector2i.ZERO:
		facing_direction = direction
		update_sprite(direction)
	else:
		update_sprite(Vector2i.ZERO)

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
		start_aiming(1)

	if Input.is_action_just_pressed("WIND 2"):
		start_aiming(2)

	if Input.is_action_just_pressed("WIND 3"):
		start_aiming(3)

	if Input.is_action_just_pressed("WIND 4"):
		start_aiming(4)

	if Input.is_action_just_pressed("WIND 5"):
		start_aiming(5)
		
func start_aiming(ability: int):
	if not aiming:
		aim_direction = facing_direction
	selected_ability = ability
	aiming = true
	queue_redraw()

func get_front_tile() -> Vector2i:
	return grid_position + facing_direction

func push_snake(direction: Vector2i):
	if snake_boss == null or not is_instance_valid(snake_boss):
		return false

	return snake_boss.push_snake(direction)


func move_object(tile: Vector2i, direction: Vector2i) -> bool:
	var destination := tile + direction

	if not grid_manager.is_inside_arena(destination):
		return false

	if grid_manager.is_tile_occupied(destination):
		if snake_boss == null or not is_instance_valid(snake_boss):
			return false

		if destination not in snake_boss.body_positions and destination != snake_boss.head_position:
			return false
		# Move apples.
	var apple_index = snake_boss.apples.find(tile)
	if apple_index != -1:
		if destination == snake_boss.head_position:
			return false
		if destination in snake_boss.body_positions:
			return false
		if destination in snake_boss.apples or destination in snake_boss.bombs:
			return false
		if destination in snake_boss.released_tiles:
			return false
			
		snake_boss.apples[apple_index] = destination
		snake_boss.queue_redraw()
		return true

		# Move bombs.
	var bomb_index = snake_boss.bombs.find(tile)
	if bomb_index != -1:
		if destination in snake_boss.apples or destination in snake_boss.bombs:
			return false
		if destination in snake_boss.released_tiles:
			return false
	
	#bomb hit snake yay
		if destination == snake_boss.head_position or destination in snake_boss.body_positions:
			snake_boss.bombs.erase(tile)
			snake_boss.consume_bomb_at(destination)
			snake_boss.queue_redraw()
			return true
		
		snake_boss.bombs[bomb_index] = destination
		snake_boss.queue_redraw()
		return true
	
	#noticing
	if destination == snake_boss.head_position:
		return false
		
	if destination in snake_boss.body_positions:
		return false
		
	if not grid_manager.is_tile_occupied(tile):
		return false

	var object = grid_manager.occupied_tiles[tile]
	
	#player pushing
	var player1 = get_parent().get_node_or_null("Player1")
	var player2 = get_parent().get_node_or_null("Player2")
	var pushed_player: Node2D = null

	if player1 != null and player1 != self and player1.grid_position == tile:
		pushed_player = player1
	elif player2 != null and player2 != self and player2.grid_position == tile:
		pushed_player = player2

	if pushed_player != null:
		if pushed_player.is_moving:
			return false

		if grid_manager.is_tile_occupied(destination):
			return false

		if snake_boss != null and is_instance_valid(snake_boss):
			if destination == snake_boss.head_position or destination in snake_boss.body_positions:
				return false

		grid_manager.occupied_tiles.erase(tile)
		grid_manager.occupied_tiles[destination] = true
		pushed_player.grid_position = destination

		var tween: Tween = pushed_player.create_tween()
		tween.tween_property(pushed_player, "position", grid_manager.grid_to_world(destination), 0.12)
		return true

	if object is bool or object == self:
		return false

	grid_manager.occupied_tiles.erase(tile)
	grid_manager.occupied_tiles[destination] = object

	#meta > grid
	if object.has_meta("grid_position"):
		object.set_meta("grid_position", destination)
	else:
		for property in object.get_property_list():
			if property.name == "grid_position":
				object.set("grid_position", destination)
				break

	if snake_boss != null and is_instance_valid(snake_boss):
		var released_index = snake_boss.released_tiles.find(tile)
		if released_index != -1:
			snake_boss.released_tiles[released_index] = destination

	if object is Node2D:
		var tween := create_tween()
		tween.tween_property(object, "position", grid_manager.grid_to_world(destination), 0.12)

	return true


#tecmove
func tectonic_movement():
	var target := get_front_tile()

	if snake_boss != null and is_instance_valid(snake_boss):
		if snake_boss.head_position == target:
			push_snake(facing_direction)
			return

	move_object(target, facing_direction)


#updraft
func aerial_draft():
	print("AERIAL DRAFT ACTIVATED")
	var target := get_front_tile()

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
	var destination := grid_position

	for i in range(1, 5):
		var next_tile := grid_position + facing_direction * i

		if not grid_manager.is_inside_arena(next_tile):
			break

		if grid_manager.is_tile_occupied(next_tile):
			break

		destination = next_tile

	if destination == grid_position:
		return

	grid_manager.occupied_tiles.erase(grid_position)
	grid_manager.occupied_tiles[destination] = true
	grid_position = destination

	var tween := create_tween()
	tween.tween_property(self, "position", grid_manager.grid_to_world(destination), 0.15)


#lord in yellows wind
func lords_wind():
	if snake_boss != null and is_instance_valid(snake_boss):
		for i in range(1, 4):
			var target := grid_position + facing_direction * i

			if snake_boss.head_position == target:
				push_snake(facing_direction)
				break

	for i in range(3, 0, -1):
		var target := grid_position + facing_direction * i

		if not grid_manager.is_inside_arena(target):
			continue

		move_object(target, facing_direction)


#BREEZE CYRSE
func breezes_curse():
	curse_path.clear()

	for i in range(1, curse_max_range + 1):
		var tile := grid_position + facing_direction * i

		if not grid_manager.is_inside_arena(tile):
			break

		curse_path.append(tile)

	# Pull objects toward Windrunner.
	for i in range(curse_path.size()):
		var tile := curse_path[i]
		move_object(tile, -facing_direction)

	# Pull snake toward Windrunner.
	if snake_boss != null and is_instance_valid(snake_boss):
		var snake_head: Vector2i = snake_boss.head_position
		var distance: int = abs(snake_head.x - grid_position.x) + abs(snake_head.y - grid_position.y)

		if distance <= curse_max_range:
			push_snake(-facing_direction)
			
			
#damage taking
func take_damage(amount: int):
	if game_over:
		return
		
	health -= amount
	print("WINDRUNNER HP:", health)
	
	if health <= 0:
		var hammer = get_parent().get_node_or_null("Player1")
		if hammer and hammer.has_method("end_run"):
			hammer.end_run()
		else:
			queue_free()

func update_sprite(direction: Vector2i):
	if direction == Vector2i.ZERO:
		player_sprite.flip_v = false
		player_sprite.flip_h = facing_direction == Vector2i.LEFT
		
		if facing_direction == Vector2i.UP:
			player_sprite.play("idle_up")
		else:
			player_sprite.play("idle_down")
		return

	if direction == Vector2i.UP:
		player_sprite.play("walk_up")
		player_sprite.flip_v = false
		player_sprite.flip_h = false
	elif direction == Vector2i.DOWN:
		if player_sprite.animation != "walk_down" or not player_sprite.is_playing():
			player_sprite.play("walk_down")
		player_sprite.flip_h = false
	elif direction == Vector2i.RIGHT:
		if player_sprite.animation != "walk_down" or not player_sprite.is_playing():
			player_sprite.play("walk_down")
		player_sprite.flip_h = false
	elif direction == Vector2i.LEFT:
		if player_sprite.animation != "walk_down" or not player_sprite.is_playing():
			player_sprite.play("walk_down")
		player_sprite.flip_h = true
		
func handle_aiming() -> bool:
	if not aiming:
		return false
	for i in range(1, 6):
		var action = "WIND " + str(i)
		
		if Input.is_action_just_pressed(action):
			if selected_ability == i:
				facing_direction = aim_direction
				aiming = false
				confirm_aim()
			else:
				selected_ability = i
				
			queue_redraw()
			return true
		
	if not aiming:
		return false
		
	var up_action = "P1 UP" if player_number == 1 else "P2 UP"
	var down_action = "P1 DOWN" if player_number == 1 else "P2 DOWN"
	var left_action = "P1 LEFT" if player_number == 1 else "P2 LEFT"
	var right_action = "P1 RIGHT" if player_number == 1 else "P2 RIGHT"
	
	if Input.is_action_just_pressed(up_action):
		aim_direction = Vector2i.UP
	elif Input.is_action_just_pressed(down_action):
		aim_direction = Vector2i.DOWN
	elif Input.is_action_just_pressed(left_action):
		aim_direction = Vector2i.LEFT
	elif Input.is_action_just_pressed(right_action):
		aim_direction = Vector2i.RIGHT
		
	if Input.is_action_just_pressed("ui_cancel"):
		aiming = false
		
	queue_redraw()
	return true
	
func confirm_aim():
	match selected_ability:
		1:
			tectonic_movement()
		2:
			aerial_draft()
		3:
			windmasters_cloak()
		4:
			lords_wind()
		5:
			breezes_curse()
		
	selected_ability = 0
			
func _draw():
	if not aiming:
		return
		
	var size = grid_manager.tile_size
	var offset = Vector2(aim_direction.x, aim_direction.y) * size  + Vector2(size / 2.0, size / 2.0)
		
	draw_rect(Rect2(offset - Vector2(size / 2, size / 2), Vector2(size, size)), Color.CYAN, false, 3.0)
