
extends Node2D

#snek boss settings gng
@export var starting_segments := 4
@export var segment_health := 100
@export var head_health := 200
@export var normal_move_delay := 0.4
@export var frenzy_move_delay := 0.12
@export var apple_spawn_interval := 4.0
@export var bomb_spawn_interval := 6.0
@export var max_apples := 5
@export var max_bombs := 4
@export var apples_to_release_tile := 3
@export var healing_per_apple := 15
@export var player_damage := 5
@export var player_stun_time := 0.5
@export var bomb_damage := 25
@export var burrow_warning_time := 1.5
@export var burrow_damage := 20
@export var trick_dash_steps := 5

@export var bite_knockback_tiles := 1

const TILE_SIZE := 32

#referencesna
@onready var grid_manager = get_parent().get_node("GridManager")
@onready var player1 = get_parent().get_node("Player1")
@onready var player2 = get_parent().get_node("Player2")
@onready var snekhead: Sprite2D = $SnekHead
@onready var snekbody: Sprite2D = $SnekBody
@onready var snektail: Sprite2D = $SnekTail
@onready var snekbend: Sprite2D = $SnekBend
@onready var apple_texture: Texture2D = preload("res://assets/sprites/items/appleforme.png")
@onready var bomb_texture: Texture2D = preload("res://assets/sprites/items/bomb.png")

#snake data

var head_position: Vector2i
var body_positions: Array[Vector2i] = []
var body_health: Array[int] = []

var head_current_health := 300

var apples: Array[Vector2i] = []
var bombs: Array[Vector2i] = []
var released_tiles: Array[Vector2i] = []
var red_tiles: Array[Vector2i] = []

var apples_eaten := 0

var move_timer := 0.0
var bomb_timer := 0.0
var apple_timer := 0.0
var attack_timer := 0.0
var attack_step_timer := 0.0

var current_mood := "HUNTING"
var current_attack := ""

var attack_active := false
var attack_steps_remaining := 0
var attack_direction := Vector2i.ZERO

var burrow_timer := 0.0
var burrow_active := false

var invulnerable_to_bombs := false
var healing_enabled := true

var rng := RandomNumberGenerator.new()

const DIRECTIONS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var generated_body_sprites: Array[Sprite2D] = []
var generated_bend_sprites: Array[Sprite2D] = []

#initizalition this is the worst thing ever i hate this bsos FUFCK THIS THING

func _ready():
	rng.randomize()
	head_current_health = head_health
	snekbend.visible = false
	head_position = Vector2i(grid_manager.arena_width / 2, grid_manager.arena_height / 2)

	for i in range(starting_segments):
		body_positions.append(head_position + Vector2i(0, i + 1))
		body_health.append(segment_health)

	for i in range(3):
		spawn_apple()

	for i in range(2):
		spawn_bomb()

	update_snake_sprites()


func _process(delta):
	update_mood()

	apple_timer += delta
	bomb_timer += delta
	attack_timer += delta
	move_timer += delta

	if apple_timer >= apple_spawn_interval:
		apple_timer = 0.0
		if apples.size() < max_apples:
			spawn_apple()

	if bomb_timer >= bomb_spawn_interval:
		bomb_timer = 0.0
		if bombs.size() < max_bombs:
			spawn_bomb()

	if burrow_active:
		update_burrow(delta)
		update_snake_sprites()
		return

	if attack_active:
		update_attack(delta)
		update_snake_sprites()
		return

	if move_timer >= get_move_delay():
		move_timer = 0.0
		normal_movement()

	if attack_timer >= 5.0:
		attack_timer = 0.0
		try_start_attack()

	update_snake_sprites()


#MOOD SYSTEM YIPPIE

func get_health_percent() -> float:
	var current := float(head_current_health)

	for hp in body_health:
		current += float(hp)

	var maximum := float(head_health + starting_segments * segment_health)

	if maximum <= 0:
		return 0.0

	return current / maximum * 100.0


func update_mood():
	var hp := get_health_percent()

	if hp < 10.0:
		current_mood = "FRENZY"
		invulnerable_to_bombs = true
		healing_enabled = false

	elif hp <= 25.0:
		current_mood = "HUNGRY"
		invulnerable_to_bombs = false
		healing_enabled = true

	elif hp <= 50.0:
		current_mood = "FEARFUL"
		invulnerable_to_bombs = false
		healing_enabled = true

	else:
		current_mood = "HUNTING"
		invulnerable_to_bombs = false
		healing_enabled = true


func get_move_delay() -> float:
	if current_mood == "FRENZY":
		return frenzy_move_delay

	return normal_move_delay


#snek movement

func normal_movement():
	var direction := choose_direction()

	if direction == Vector2i.ZERO:
		return

	move_snake(direction)


func choose_direction() -> Vector2i:
	var possible: Array[Vector2i] = []

	for direction in DIRECTIONS:
		var target: Vector2i = head_position + direction

		if not grid_manager.is_inside_arena(target):
			continue

		if target in bombs:
			continue

		if target in body_positions:
			continue

		possible.append(direction)

	if possible.is_empty():
		return Vector2i.ZERO

	var target_player = get_nearest_player()
	var target_position: Vector2i = get_player_tile(target_player)

	if current_mood == "HUNGRY" and not apples.is_empty():
		var apple_target := get_nearest_position(apples)
		return get_best_direction(apple_target, possible, false)

	if current_mood == "FEARFUL":
		return get_best_direction(target_position, possible, true)

	if current_mood == "FRENZY":
		return get_best_direction(target_position, possible, false)

	return get_best_direction(target_position, possible, false)


func get_best_direction(
	target: Vector2i,
	possible: Array[Vector2i],
	avoid: bool
) -> Vector2i:
	var best_direction := possible[0]
	var best_distance := -999999 if avoid else 999999

	for direction in possible:
		var next_position := head_position + direction
		var distance: int = abs(next_position.x - target.x) + abs(next_position.y - target.y)

		if avoid:
			if distance > best_distance:
				best_distance = distance
				best_direction = direction
		else:
			if distance < best_distance:
				best_distance = distance
				best_direction = direction

	return best_direction


func move_snake(direction: Vector2i):
	var target := head_position + direction

	if not grid_manager.is_inside_arena(target):
		return

	if target in body_positions:
		return

	#are you the coder because you code or do you code because your the coder?
	if target == get_player_tile(player1):
		damage_player(player1)
		return

	if target == get_player_tile(player2):
		damage_player(player2)
		return

	#when the snake touches the bombs
	if target in bombs:
		consume_bomb(target)
		return

	#object tile eating yum yum
	if grid_manager.is_tile_occupied(target):
		var object = grid_manager.occupied_tiles[target]

		if object is bool:
			return

		if rng.randf() <= 0.25:
			consume_object_tile(target)
		else:
			return

	#prev head pos
	body_positions.push_front(head_position)
	body_health.push_front(segment_health)

	#move head
	head_position = target

	#cecj aooke
	if target in apples:
		eat_apple(target)
	else:
		body_positions.pop_back()
		body_health.pop_back()

	#body follows
	check_body_contact()
	update_snake_sprites()


func check_body_contact():
	for tile in body_positions:
		if tile == get_player_tile(player1):
			damage_player(player1, player_damage, false)

		if tile == get_player_tile(player2):
			damage_player(player2, player_damage, false)


func push_snake(direction: Vector2i) -> bool:
	if direction == Vector2i.ZERO:
		return false
		
	var target := head_position + direction
	
	if not grid_manager.is_inside_arena(target):
		return false
		
	if target in body_positions:
		return false
		
	if target in bombs:
		return false
		
	if target == get_player_tile(player1) or target == get_player_tile(player2):
		return false
		
	if grid_manager.is_tile_occupied(target):
		return false
		
	body_positions.push_front(head_position)
	body_health.push_front(segment_health)
	
	head_position = target
	
	body_positions.pop_back()
	body_health.pop_back()
	
	update_snake_sprites()
	return true


func spawn_apple():
	var tile := get_random_free_tile()

	if tile == Vector2i(-999, -999):
		return

	apples.append(tile)


func eat_apple(tile: Vector2i):
	apples.erase(tile)
	apples_eaten += 1

	# growth spurt
	body_health.append(segment_health)

	#heal spurt
	if current_mood == "HUNGRY" and healing_enabled:
		heal_segments()

	# tileshit
	if apples_eaten >= apples_to_release_tile:
		apples_eaten = 0
		release_tile()


func heal_segments():
	for i in range(body_health.size()):
		body_health[i] = mini(
			body_health[i] + healing_per_apple,
			segment_health
		)

	update_snake_sprites()


func release_tile():
	if body_positions.is_empty():
		return

	var tile: Vector2i = body_positions.back()

	body_positions.pop_back()
	body_health.pop_back()

	if not grid_manager.is_tile_occupied(tile):
		create_released_tile(tile)

	update_snake_sprites()


#released tileshit

func create_released_tile(tile: Vector2i):
	var object := Node2D.new()
	object.position = grid_manager.grid_to_world(tile)
	object.set_meta("grid_position", tile)

	add_child(object)

	released_tiles.append(tile)
	grid_manager.occupied_tiles[tile] = object

	#simple apperance
	var visual := Polygon2D.new()
	visual.polygon = PackedVector2Array([Vector2(0, 0), Vector2(32, 0), Vector2(32, 32), Vector2(0, 32)])
	visual.color = Color(0.45, 0.35, 0.25)
	object.add_child(visual)


func consume_object_tile(tile: Vector2i):
	if not grid_manager.is_tile_occupied(tile):
		return

	var object = grid_manager.occupied_tiles[tile]

	grid_manager.occupied_tiles.erase(tile)
	released_tiles.erase(tile)

	if object is Node2D:
		object.queue_free()


#bombs bombs bomb 

func spawn_bomb():
	var tile := get_random_free_tile()

	if tile == Vector2i(-999, -999):
		return

	bombs.append(tile)


func consume_bomb(tile: Vector2i):
	bombs.erase(tile)

	if invulnerable_to_bombs:
		return

	damage_tail_segment(bomb_damage)


func consume_bomb_at(tile: Vector2i):
	print("BOMB HIT: ", tile)
	print("BODY: ", body_positions)
	bombs.erase(tile)
	
	if invulnerable_to_bombs:
		print("BOSS IS BOMB INVULNERABLE")
		return
		
	for i in range(body_positions.size()):
		if body_positions[i] == tile:
			body_health[i] -= bomb_damage
			update_snake_sprites()
			print("SEGMENT HP: ", body_health[i])
			
			if body_health[i] <= 0:
				body_positions.remove_at(i)
				body_health.remove_at(i)
				update_snake_sprites()
				
			return
			
		if head_position == tile and body_positions.is_empty():
			head_current_health -= bomb_damage
			update_snake_sprites()
			print("HEAD HP: ", head_current_health)
			
			if head_current_health <= 0:
				die()


func damage_tail_segment(damage: int):
	if body_positions.is_empty():
		return

	var tail_index := body_positions.size() - 1

	body_health[tail_index] -= damage
	update_snake_sprites()

	if body_health[tail_index] <= 0:
		body_positions.remove_at(tail_index)
		body_health.remove_at(tail_index)
		update_snake_sprites()


func damage_snake_at(tile: Vector2i, damage: int):
	for i in range(body_positions.size()):
		if body_positions[i] == tile:
			body_health[i] -= damage
			update_snake_sprites()
			print("snake segment got hit.. hp left: ", body_health[i])

			if body_health[i] <= 0:
				body_positions.remove_at(i)
				body_health.remove_at(i)
				update_snake_sprites()

			return

	if head_position == tile and body_positions.is_empty():
		head_current_health -= damage
		update_snake_sprites()
		print("heh... snake head hit.. heh... hp left: ", head_current_health)

		if head_current_health <= 0:
			die()


func damage_segment_at(tile: Vector2i, damage: int) -> bool:
	for i in range(body_positions.size()):
		if body_positions[i] == tile:
			body_health[i] -= damage
			update_snake_sprites()

			if body_health[i] <= 0:
				body_positions.remove_at(i)
				body_health.remove_at(i)
				update_snake_sprites()

			return true

	if head_position == tile:
		if not body_positions.is_empty():
			return false

		head_current_health -= damage
		update_snake_sprites()

		if head_current_health <= 0:
			head_current_health = 0
			die()

		return true

	return false


func die():
	print("snake died yo")
	queue_free()


#player touches the snek yay

func damage_player(player: Node2D, damage_amount: int = -1, stun: bool = true):
	print("Player hit by snake!")

	var actual_damage := player_damage if damage_amount < 0 else damage_amount

	# placeholder
	if player.has_method("take_damage"):
		player.take_damage(actual_damage)

	#stun tung tung
	if stun:
		if player.has_method("apply_stun"):
			player.apply_stun(player_stun_time)

		knockback_player(player)


#GRID KNOCKBACK GNG

func knockback_player(player: Node2D):
	if player.is_moving:
		return

	var player_tile: Vector2i = player.grid_position
	var direction := player_tile - head_position

	if direction == Vector2i.ZERO:
		return

	if abs(direction.x) > abs(direction.y):
		direction = Vector2i(signi(direction.x), 0)
	else:
		direction = Vector2i(0, signi(direction.y))

	var target_tile := player_tile + direction * bite_knockback_tiles

	if not grid_manager.is_inside_arena(target_tile):
		return

	if target_tile == head_position or target_tile in body_positions:
		return

	if target_tile in bombs or target_tile in apples or target_tile in released_tiles:
		return

	if grid_manager.is_tile_occupied(target_tile):
		return

	grid_manager.occupied_tiles.erase(player_tile)
	grid_manager.occupied_tiles[target_tile] = true

	player.grid_position = target_tile
	player.is_moving = true
	player.move_timer = 0.0

	var tween := player.create_tween()
	tween.tween_property(player, "position", grid_manager.grid_to_world(target_tile), 0.11)
	await tween.finished

	player.is_moving = false
	player.move_timer = 0.0
func get_player_tile(player: Node2D) -> Vector2i:
	var player_grid_position = player.get("grid_position")

	if player_grid_position != null:
		return player_grid_position

	return grid_manager.world_to_grid(player.position)


func get_nearest_player() -> Node2D:
	var p1_tile := get_player_tile(player1)
	var p2_tile := get_player_tile(player2)

	var d1: int = abs(head_position.x - p1_tile.x) + abs(head_position.y - p1_tile.y)
	var d2: int = abs(head_position.x - p2_tile.x) + abs(head_position.y - p2_tile.y)

	if d1 <= d2:
		return player1

	return player2


#attack selection yay

func try_start_attack():
	if current_mood == "FEARFUL":
		return

	if current_mood == "HUNGRY":
		return

	if current_mood == "FRENZY":
		start_trick_dash()
		return

	var choice := rng.randi_range(0, 1)

	if choice == 0:
		start_burrow()
	else:
		start_trick_dash()


#trick dash

func start_trick_dash():
	current_attack = "TRICK_DASH"
	attack_active = true
	attack_steps_remaining = trick_dash_steps
	attack_step_timer = 0.0

	var target_player := get_nearest_player()
	var target := get_player_tile(target_player)

	attack_direction = get_direction_towards(target)


func update_attack(delta):
	if current_attack == "TRICK_DASH":
		attack_step_timer += delta

		if attack_step_timer < get_move_delay():
			return

		attack_step_timer = 0.0

		if attack_steps_remaining <= 0:
			end_attack()
			return

		if attack_direction == Vector2i.ZERO:
			end_attack()
			return

		move_snake(attack_direction)
		attack_steps_remaining -= 1

		if not attack_active:
			return

		if attack_steps_remaining <= 0:
			end_attack()


func end_attack():
	current_attack = ""
	attack_active = false
	attack_steps_remaining = 0
	attack_step_timer = 0.0


func get_direction_towards(target: Vector2i) -> Vector2i:
	var difference := target - head_position

	if abs(difference.x) > abs(difference.y):
		return Vector2i(signi(difference.x), 0)

	if difference.y != 0:
		return Vector2i(0, signi(difference.y))

	return Vector2i.ZERO


#burrow

func start_burrow():
	current_attack = "BURROW"
	burrow_active = true
	burrow_timer = 0.0

	red_tiles.clear()

	var center := get_player_tile(get_nearest_player())

	#random  warning pattern
	var attempts := 0

	while red_tiles.size() < 8 and attempts < 100:
		attempts += 1

		var offset := Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3))
		var tile := center + offset

		if grid_manager.is_inside_arena(tile) and not tile in red_tiles:
			red_tiles.append(tile)


func update_burrow(delta):
	burrow_timer += delta

	if burrow_timer >= burrow_warning_time:
		for tile in red_tiles:
			if tile == get_player_tile(player1):
				damage_player(player1, burrow_damage, false)

			if tile == get_player_tile(player2):
				damage_player(player2, burrow_damage, false)

		red_tiles.clear()
		burrow_active = false
		current_attack = ""
		burrow_timer = 0.0


#rtg (random tile gen)

func get_random_free_tile() -> Vector2i:
	for i in range(100):
		var tile := Vector2i(
			rng.randi_range(0, grid_manager.arena_width - 1),
			rng.randi_range(0, grid_manager.arena_height - 1)
		)

		if tile == head_position:
			continue

		if tile in body_positions:
			continue

		if tile in apples or tile in bombs:
			continue

		if tile == get_player_tile(player1) or tile == get_player_tile(player2):
			continue

		if grid_manager.is_tile_occupied(tile):
			continue

		return tile

	return Vector2i(-999, -999)


func get_nearest_position(positions: Array[Vector2i]) -> Vector2i:
	var best := positions[0]
	var best_distance := 999999

	for tile in positions:
		var distance: int = abs(head_position.x - tile.x) + abs(head_position.y - tile.y)

		if distance < best_distance:
			best_distance = distance
			best = tile

	return best


func create_snake_sprite(texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	return sprite


func update_snake_sprites():
	var body_count := maxi(body_positions.size() - 1, 0)

	while generated_body_sprites.size() < body_count:
		var sprite := Sprite2D.new()
		sprite.texture = snekbody.texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)
		generated_body_sprites.append(sprite)

	while generated_body_sprites.size() > body_count:
		generated_body_sprites.pop_back().queue_free()
	
	while generated_bend_sprites.size() < body_count:
		var sprite := Sprite2D.new()
		sprite.texture = snekbend.texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)
		generated_bend_sprites.append(sprite)

	while generated_bend_sprites.size() > body_count:
		generated_bend_sprites.pop_back().queue_free()
	
	snekbody.visible = false
	snektail.visible = false
	
	for sprite in generated_body_sprites:
		sprite.visible = false
		
	for sprite in generated_bend_sprites:
		sprite.visible = false
	
	# head
	snekhead.position = grid_manager.grid_to_world(head_position) + Vector2(16, 16)

	if not body_positions.is_empty():
		var direction := Vector2(head_position - body_positions[0])
		snekhead.rotation = direction.angle() - PI
		snekhead.flip_v = direction.x > 0

	# body
		# body
	for i in range(body_positions.size()):
		var is_tail := i == body_positions.size() - 1
		var is_bend := false
		var previous := Vector2i.ZERO
		var next := Vector2i.ZERO
		if i == 0:
				previous = head_position - body_positions[i]
		else:
				previous = body_positions[i - 1] - body_positions[i]
		if not is_tail:
			next = body_positions[i + 1] - body_positions[i]
			is_bend = previous != -next

		var sprite: Sprite2D

		if is_tail:
			sprite = snektail
		elif is_bend:
			sprite = generated_bend_sprites[i]
		else:
			sprite = generated_body_sprites[i]

		sprite.visible = true
		sprite.position = grid_manager.grid_to_world(body_positions[i]) + Vector2(16, 16)

		if is_bend:
			if (previous == Vector2i.DOWN and next == Vector2i.LEFT) or (previous == Vector2i.LEFT and next == Vector2i.DOWN):
				sprite.rotation = 0.0
			elif (previous == Vector2i.LEFT and next == Vector2i.UP) or (previous == Vector2i.UP and next == Vector2i.LEFT):
				sprite.rotation = PI / 2
			elif (previous == Vector2i.UP and next == Vector2i.RIGHT) or (previous == Vector2i.RIGHT and next == Vector2i.UP):
				sprite.rotation = PI
			else:
				sprite.rotation = -PI / 2
		else:
			var direction := Vector2(previous)
			sprite.rotation = direction.angle() - PI
			
	queue_redraw()


func draw_health_bar(tile: Vector2i, current_hp: int, max_hp: int):
	var bar_pos: Vector2 = grid_manager.grid_to_world(tile) + Vector2(4, 28)
	var bar_size := Vector2(24, 3)
	var ratio := clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	
	draw_rect(Rect2(bar_pos, bar_size), Color.DARK_RED)
	draw_rect(Rect2(bar_pos, Vector2(bar_size.x * ratio, bar_size.y)), Color.LIME_GREEN)


func _draw():
	for tile in apples:
		draw_texture(apple_texture, grid_manager.grid_to_world(tile))
		
	for tile in bombs: 
		draw_texture(bomb_texture, grid_manager.grid_to_world(tile))
		
	# head health
	draw_health_bar(head_position, head_current_health, head_health)

	# individual segment health
	for i in range(body_positions.size()):
		draw_health_bar(body_positions[i], body_health[i], segment_health)
