extends Node2D

#snek boss settings gng
@export var starting_segments := 4
@export var segment_health := 100
@export var head_health := 300
@export var normal_move_delay := 0.25
@export var frenzy_move_delay := 0.07
@export var apple_spawn_interval := 4.0
@export var bomb_spawn_interval := 6.0
@export var max_apples := 5
@export var max_bombs := 4
@export var apples_to_release_tile := 3
@export var healing_per_apple := 15
@export var border_break_health_percent := 40.0
@export var player_damage := 10
@export var player_stun_time := 0.5
@export var bomb_damage := 25
@export var burrow_warning_time := 1.5
@export var burrow_damage := 20
@export var trick_dash_steps := 5

const TILE_SIZE := 32

#referencesna
@onready var grid_manager = get_parent().get_node("GridManager")
@onready var player1 = get_parent().get_node("Player1")
@onready var player2 = get_parent().get_node("Player2")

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

const DIRECTIONS :=[Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

#initizalition this is the worst thing ever i hate this bsos FUFCK THIS THING

func _ready():
	rng.randomize()
	head_current_health = head_health
	
	head_position = Vector2i(grid_manager.arena_width / 2, grid_manager.arena_height / 2)
	for i in range(starting_segments):
		body_positions.append(head_position + Vector2i(0, i + 1))
		body_health.append(segment_health)
		
	for i in range(3):
		spawn_apple()
		
	for i in range(2):
		spawn_bomb()
		
	queue_redraw()
	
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
		queue_redraw()
		return

	if attack_active:
		update_attack()
		queue_redraw()
		return

	if move_timer >= get_move_delay():
		move_timer = 0.0
		normal_movement()

	if attack_timer >= 5.0:
		attack_timer = 0.0
		try_start_attack()

	queue_redraw()
	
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
		var target : Vector2i = head_position + direction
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
		if rng.randf() <= 0.10:
			consume_object_tile(target)
		else:
			return
	#prev head pos
	body_positions.push_front(head_position)
	
	#move head
	head_position = target
	
	#cecj aooke
	if target in apples:
		eat_apple(target)
	else:
		body_positions.pop_back()
		
	#body follows
	queue_redraw()
	

func spawn_apple():
	var tile := get_random_free_tile()

	if tile == Vector2i(-999, -999):
		return

	apples.append(tile)


func eat_apple(tile: Vector2i):
	apples.erase(tile)
	apples_eaten += 1

	# growth spurt
	var tail_position: Vector2i = body_positions.back() if not body_positions.is_empty() else head_position
	
	body_positions.append(tail_position)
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
		
		
func release_tile():
	if body_positions.is_empty():
		return
		
	var tile: Vector2i = body_positions.back()
	
	body_positions.pop_back()
	body_health.pop_back()
	
	if not grid_manager.is_tile_occupied(tile):
		create_released_tile(tile)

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
		
#bombs bombs bomb it all until the tung tung falls skibidi skibidi

func spawn_bomb():
	var tile := get_random_free_tile()
	
	if tile == Vector2i(-999, -999):
		return
		
	bombs.append(tile)
	
func consume_bomb(tile: Vector2i):
	bombs.erase(tile)
	
	if invulnerable_to_bombs:
		return
		
	damage_snake_at(tile, bomb_damage)
	
func damage_snake_at(tile: Vector2i, damage: int):
	for i in range(body_positions.size()):
		if body_positions[i] == tile:
			body_health[i] -= damage
			
			if body_health[i] <= 0:
				body_positions.remove_at(i)
				body_health.remove_at(i)
				
			return
			
	if head_position == tile and body_positions.is_empty():
			head_current_health -= damage
			if head_current_health <= 0:
				die()
			
func damage_segment_at(tile: Vector2i, damage: int) -> bool:
	for i in range(body_positions.size()):
		if body_positions[i] == tile:
			body_health[i] -= damage
			
			if body_health[i] <= 0:
				body_positions.remove_at(i)
				body_health.remove_at(i)
				
			return true
			
	if head_position == tile:
		if not body_positions.is_empty():
			return false
			
		head_current_health -= damage
		if head_current_health <= 0:
			head_current_health = 0
			die()
			
		return true
		
	return false
	
func die():
	print("snake died yo")
	queue_free()
	
#player touches the snek yay
func damage_player(player: Node2D):
	print("Player hit by snake!")

	# placeholder
	if player.has_method("take_damage"):
		player.take_damage(player_damage)

	#stun tung tung
	if player.has_method("apply_stun"):
		player.apply_stun(player_stun_time)


func get_player_tile(player: Node2D) -> Vector2i:
	if player.has_method("get") and player.get("grid_position") != null:
		return player.grid_position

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
		
	#border braek
	if get_health_percent() <= border_break_health_percent:
		if is_at_border():
			start_border_break()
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

	var target_player := get_nearest_player()
	var target := get_player_tile(target_player)

	attack_direction = get_direction_towards(target)


func update_attack():
	if current_attack == "TRICK_DASH":
		if attack_steps_remaining <= 0:
			end_attack()
			return

		if attack_direction == Vector2i.ZERO:
			end_attack()
			return

		move_snake(attack_direction)
		attack_steps_remaining -= 1

	elif current_attack == "BORDER_BREAK":
		if attack_steps_remaining <= 0:
			end_attack()
			return

		move_snake(attack_direction)
		attack_steps_remaining -= 1
		
		
func end_attack():
	current_attack = ""
	attack_active = false
	attack_steps_remaining = 0
	
	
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
				damage_player(player1)
				
			if tile == get_player_tile(player2):
				damage_player(player2)
				
		red_tiles.clear()
		burrow_active = false
		current_attack = ""
		burrow_timer = 0.0
			
#true border break


func is_at_border() -> bool:
	return (
		head_position.x == 0
		or head_position.y == 0
		or head_position.x == grid_manager.arena_width - 1
		or head_position.y == grid_manager.arena_height - 1
	)


func start_border_break():
	current_attack = "BORDER_BREAK"
	attack_active = true

	if head_position.x == 0:
		attack_direction = Vector2i.LEFT
	elif head_position.x == grid_manager.arena_width - 1:
		attack_direction = Vector2i.RIGHT
	elif head_position.y == 0:
		attack_direction = Vector2i.UP
	else:
		attack_direction = Vector2i.DOWN

	expand_arena(attack_direction)

	attack_steps_remaining = 4


func expand_arena(direction: Vector2i):
	var amount := 4

	var offset := Vector2i.ZERO

	if direction == Vector2i.LEFT:
		offset = Vector2i(amount, 0)
		grid_manager.arena_width += amount
	elif direction == Vector2i.RIGHT:
		grid_manager.arena_width += amount
	elif direction == Vector2i.UP:
		offset = Vector2i(0, amount)
		grid_manager.arena_height += amount
	elif direction == Vector2i.DOWN:
		grid_manager.arena_height += amount

	# Shift everything if expanding left or up
	if offset != Vector2i.ZERO:
		head_position += offset

		for i in range(body_positions.size()):
			body_positions[i] += offset

		for i in range(apples.size()):
			apples[i] += offset

		for i in range(bombs.size()):
			bombs[i] += offset

		for i in range(red_tiles.size()):
			red_tiles[i] += offset

		for i in range(released_tiles.size()):
			released_tiles[i] += offset

		# Shift registered objects and players
		var new_occupied := {}

		for tile in grid_manager.occupied_tiles:
			var new_tile: Vector2i = tile + offset
			var object = grid_manager.occupied_tiles[tile]

			if object is Node2D:
				object.position += grid_manager.grid_to_world(offset)

				if object.get("grid_position") != null:
					object.grid_position = new_tile

			new_occupied[new_tile] = object

		grid_manager.occupied_tiles = new_occupied

		player1.grid_position += offset
		player2.grid_position += offset

		player1.position += grid_manager.grid_to_world(offset)
		player2.position += grid_manager.grid_to_world(offset)

	grid_manager.queue_redraw()

	print("ARENA EXPANDED!")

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
			
		if grid_manager.is_tile_occupied(tile):
			continue
			
		return tile
		
	return Vector2i(-999, 999)
	
func get_nearest_position(positions: Array[Vector2i]) -> Vector2i:
	var best := positions[0]
	var best_distance := 999999
	
	for tile in positions:
		var distance: int = abs(head_position.x - tile.x) + abs(head_position.y - tile.y)
		
		if distance < best_distance:
			best_distance = distance
			best = tile
			
	return best
