
extends CharacterBody2D

@export var player_number := 1
@export var move_duration := 0.11
@export var repeat_delay := 0.07

@export var wind_cooldown := 0.3
@export var cloak_cooldown := 2.0
@export var lords_wind_cooldown := 10.0
@export var breezes_curse_cooldown := 15.0
@export var curse_max_range := 7
@export var curse_step_delay := 0.35
@export var max_health := 100


@onready var grid_manager = get_parent().get_node("GridManager")
@onready var snake_boss = get_parent().get_node_or_null("SnekBoss")
@onready var player_sprite: AnimatedSprite2D = $PlayerSprite
@onready var wind_attack: AnimatedSprite2D = $WindAttack


var grid_position: Vector2i
var is_moving := false
var move_timer := 0.0
var last_direction := Vector2i.ZERO
var facing_direction := Vector2i.DOWN
var wind_cooldowns := {}
var aerial_tiles: Dictionary = {}
var curse_path: Array[Vector2i] = []
var lords_wind_timer := 0.0
var breezes_curse_timer := 0.0
var health := 100
var game_over := false

var aiming := false
var aim_direction := Vector2i.DOWN
var selected_ability := 0


func _ready():
	grid_position = grid_manager.world_to_grid(position)
	position = grid_manager.grid_to_world(grid_position)
	grid_manager.register_player(self, grid_position)

	wind_attack.visible = false
	wind_attack.animation_finished.connect(_on_wind_attack_animation_finished)


# WIND SPRITE ANIMATION

func animate_wind(ability: int):
	wind_attack.stop()
	wind_attack.frame = 0
	wind_attack.visible = true
	wind_attack.play("default")


func _on_wind_attack_animation_finished():
	wind_attack.stop()
	wind_attack.visible = false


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
	if lords_wind_timer > 0.0:
		lords_wind_timer = maxf(0.0, lords_wind_timer - delta)

	if breezes_curse_timer > 0.0:
		breezes_curse_timer = maxf(0.0, breezes_curse_timer - delta)

	if handle_aiming():
		update_sprite(Vector2i.ZERO)
		queue_redraw()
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

	if not grid_manager.is_inside_arena(target_tile):
		return

	if snake_boss != null and is_instance_valid(snake_boss):
		if target_tile in snake_boss.bombs:
			snake_boss.bombs.erase(target_tile)
			snake_boss.queue_redraw()
			take_damage(snake_boss.bomb_damage)
			return

		if target_tile == snake_boss.head_position:
			snake_boss.damage_player(self, snake_boss.player_damage, true)
			return

		if target_tile in snake_boss.body_positions:
			snake_boss.damage_player(self, snake_boss.player_damage, false)
			return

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
	if ability == 5 and breezes_curse_timer > 0.0:
		print("d acurse is on cd")
		return

	if not aiming:
		aim_direction = facing_direction

	if ability == 5:
		curse_path.clear()
		curse_path.append(grid_position)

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

	if snake_boss != null and is_instance_valid(snake_boss):
		# apple move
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
			if grid_manager.is_tile_occupied(destination):
				return false

			snake_boss.apples[apple_index] = destination
			snake_boss.queue_redraw()
			return true

		#bomb move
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

			if grid_manager.is_tile_occupied(destination):
				return false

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

		grid_manager.occupied_tiles.erase(tile)
		grid_manager.occupied_tiles[destination] = true
		pushed_player.grid_position = destination

		var tween: Tween = pushed_player.create_tween()
		tween.tween_property(pushed_player, "position", grid_manager.grid_to_world(destination), curse_step_delay)
		return true

	if grid_manager.is_tile_occupied(destination):
		return false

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
		tween.tween_property(object, "position", grid_manager.grid_to_world(destination), curse_step_delay)

	return true


#tecmove
func tectonic_movement():
	animate_wind(1)

	var target := get_front_tile()

	if snake_boss != null and is_instance_valid(snake_boss):
		if snake_boss.head_position == target:
			push_snake(facing_direction)
			return

	move_object(target, facing_direction)


#updraft
func aerial_draft():
	animate_wind(2)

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
	animate_wind(3)

	var destination := grid_position
	is_moving = true

	for i in range(1, 5):
		var next_tile := grid_position + facing_direction

		if not grid_manager.is_inside_arena(next_tile):
			break

		if grid_manager.is_tile_occupied(next_tile):
			break

		grid_manager.occupied_tiles.erase(grid_position)
		grid_manager.occupied_tiles[next_tile] = true
		grid_position = next_tile
		destination = next_tile

		var tween := create_tween()
		tween.tween_property(self, "position", grid_manager.grid_to_world(destination), curse_step_delay)
		await tween.finished

	is_moving = false
	move_timer = 0.0


#lord in yellows wind
func is_in_lords_wind_lane(tile: Vector2i) -> bool:
	var side_direction := Vector2i(-facing_direction.y, facing_direction.x)
	var offset := tile - grid_position

	var forward_distance := offset.x * facing_direction.x + offset.y * facing_direction.y
	var side_distance := offset.x * side_direction.x + offset.y * side_direction.y

	return forward_distance > 0 and abs(side_distance) <= 1


func lords_wind():
	if lords_wind_timer > 0.0:
		print("LORD'S WIND IS ON COOLDOWN")
		return

	animate_wind(4)

	lords_wind_timer = lords_wind_cooldown

	var max_distance := maxi(grid_manager.arena_width, grid_manager.arena_height)

	#snake wind push
	if snake_boss != null and is_instance_valid(snake_boss):
		var snake_caught := is_in_lords_wind_lane(snake_boss.head_position)

		for segment in snake_boss.body_positions:
			if is_in_lords_wind_lane(segment):
				snake_caught = true
				break

		if snake_caught:
			for i in range(3):
				if not push_snake(facing_direction):
					break
				await get_tree().create_timer(curse_step_delay).timeout

	#push everything yay
	for distance in range(max_distance, 0, -1):
		for side in range(-1, 2):
			var side_direction := Vector2i(-facing_direction.y, facing_direction.x)
			var target := grid_position + facing_direction * distance + side_direction * side

			if not grid_manager.is_inside_arena(target):
				continue

			if snake_boss != null and is_instance_valid(snake_boss):
				if target == snake_boss.head_position or target in snake_boss.body_positions:
					continue

			var current_tile := target

			for step in range(3):
				if move_object(current_tile, facing_direction):
					await get_tree().create_timer(curse_step_delay).timeout
					current_tile += facing_direction
				else:
					break


#curse of breeze
func move_curse_object(tile: Vector2i, destination: Vector2i) -> bool:
	if tile == destination:
		return false

	if not grid_manager.is_inside_arena(destination):
		return false

	if snake_boss != null and is_instance_valid(snake_boss):
		var apple_index = snake_boss.apples.find(tile)
		if apple_index != -1:
			if destination in snake_boss.apples or destination in snake_boss.bombs:
				return false
			if grid_manager.is_tile_occupied(destination):
				return false
			if destination == snake_boss.head_position or destination in snake_boss.body_positions:
				return false

			snake_boss.apples[apple_index] = destination
			snake_boss.queue_redraw()
			return true

		var bomb_index = snake_boss.bombs.find(tile)
		if bomb_index != -1:
			if destination in snake_boss.apples or destination in snake_boss.bombs:
				return false
			if grid_manager.is_tile_occupied(destination):
				return false

			if destination == snake_boss.head_position or destination in snake_boss.body_positions:
				snake_boss.bombs.erase(tile)
				snake_boss.consume_bomb_at(destination)
				snake_boss.queue_redraw()
				return true

			snake_boss.bombs[bomb_index] = destination
			snake_boss.queue_redraw()
			return true

		if destination == snake_boss.head_position or destination in snake_boss.body_positions:
			return false

	if grid_manager.is_tile_occupied(destination):
		return false

	if not grid_manager.is_tile_occupied(tile):
		return false

	var object = grid_manager.occupied_tiles[tile]

	if object is bool or object == self:
		return false

	grid_manager.occupied_tiles.erase(tile)
	grid_manager.occupied_tiles[destination] = object

	if object.has_meta("grid_position"):
		object.set_meta("grid_position", destination)
	else:
		for property in object.get_property_list():
			if property.name == "grid_position":
				object.set("grid_position", destination)
				break

	if object is Node2D:
		var tween := create_tween()
		tween.tween_property(object, "position", grid_manager.grid_to_world(destination), curse_step_delay)

	return true


func pull_curse_object_along_path(path: Array[Vector2i], start_index: int):
	var current_tile: Vector2i = path[start_index]

	for i in range(start_index + 1, path.size()):
		var next_tile: Vector2i = path[i]

		if not move_curse_object(current_tile, next_tile):
			break

		await get_tree().create_timer(curse_step_delay).timeout
		current_tile = next_tile


func breezes_curse():
	if breezes_curse_timer > 0.0:
		print("breezes curse is on cooldown gng")
		return

	if curse_path.size() < 2:
		print("breezes curse path isnt drawn gng..")
		return

	animate_wind(5)

	breezes_curse_timer = breezes_curse_cooldown

	var path: Array[Vector2i] = curse_path.duplicate()
	curse_path.clear()

	#drawn to end
	for i in range(path.size() - 2, 0, -1):
		await pull_curse_object_along_path(path, i)

	# pull da snake
	if snake_boss != null and is_instance_valid(snake_boss):
		var snake_index := path.find(snake_boss.head_position)

		if snake_index > 0:
			var pull_direction: Vector2i = path[snake_index - 1] - path[snake_index]
			push_snake(pull_direction)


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

	var up_action = "P1 UP" if player_number == 1 else "P2 UP"
	var down_action = "P1 DOWN" if player_number == 1 else "P2 DOWN"
	var left_action = "P1 LEFT" if player_number == 1 else "P2 LEFT"
	var right_action = "P1 RIGHT" if player_number == 1 else "P2 RIGHT"

	var direction := Vector2i.ZERO

	if Input.is_action_just_pressed(up_action):
		direction = Vector2i.UP
	elif Input.is_action_just_pressed(down_action):
		direction = Vector2i.DOWN
	elif Input.is_action_just_pressed(left_action):
		direction = Vector2i.LEFT
	elif Input.is_action_just_pressed(right_action):
		direction = Vector2i.RIGHT

	if selected_ability == 5 and direction != Vector2i.ZERO:
		if curse_path.size() < curse_max_range + 1:
			var next_tile: Vector2i = curse_path[-1] + direction

			if grid_manager.is_inside_arena(next_tile):
				curse_path.append(next_tile)
				aim_direction = direction

	elif direction != Vector2i.ZERO:
		aim_direction = direction

	if Input.is_action_just_pressed("ui_cancel"):
		aiming = false
		selected_ability = 0
		curse_path.clear()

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
	queue_redraw()


func _draw():
	if not aiming:
		return

	var size = grid_manager.tile_size

	if selected_ability == 5:
		var points := PackedVector2Array()

		for tile in curse_path:
			var point := Vector2(
				(tile.x - grid_position.x) * size + size / 2.0,
				(tile.y - grid_position.y) * size + size / 2.0
			)
			points.append(point)

		if points.size() > 1:
			draw_polyline(points, Color.CYAN, 4.0, true)

		for point in points:
			draw_circle(point, 5.0, Color.CYAN)

		return

	var offset = Vector2(aim_direction.x, aim_direction.y) * size + Vector2(size / 2.0, size / 2.0)

	draw_rect(Rect2(offset - Vector2(size / 2, size / 2), Vector2(size, size)), Color.CYAN, false, 3.0)
