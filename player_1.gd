extends CharacterBody2D

@export var player_number := 1
@export var move_duration := 0.11
@export var repeat_delay := 0.12

@export var sledgehammer_charge_time := 2.0
@export var sledgehammer_max_damage := 100
@export var impact_max_charge := 2.0
@export var impact_damage := 60
@export var nail_charge_time := 1.5
@export var smash_charge_time := 2.0
@export var wolfs_smash_cooldown := 5.0

@export var impact_miss_stun_time := 0.5
@export var max_health := 100

@onready var grid_manager = get_parent().get_node("GridManager")
@onready var windrunner = get_parent().get_node("Player2")
@onready var player_sprite: AnimatedSprite2D = $PlayerSprite
@onready var snake_boss = get_parent().get_node_or_null("SnekBoss")

var grid_position: Vector2i
var is_moving := false
var move_timer := 0.0
var last_direction := Vector2i.ZERO

var is_charging := false
var charge_timer := 0.0
var facing_direction := Vector2i.DOWN

var wolfs_smash_timer := 0.0
var smash_charging := false
var smash_timer := 0.0
var nail_charging := false
var nail_timer := 0.0
var impact_charging := false
var impact_timer := 0.0
var impact_stunned := false
var impact_original_speed := repeat_delay
var health := 100
var game_over := false

var idle_up = preload("res://assets/sprites/hammer/truehammer.png")
var idle_down = preload("res://assets/sprites/hammer/hammernormal.png")

func _ready():
	grid_position = grid_manager.world_to_grid(position)
	position = grid_manager.grid_to_world(grid_position)
	grid_manager.register_player(self, grid_position)
func hit_snake(tile: Vector2i, damage: int) -> bool:
	if snake_boss == null or not is_instance_valid(snake_boss):
		return false
	return snake_boss.damage_segment_at(tile, damage)
	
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
	if impact_stunned:
		return
	
	var direction := get_input_direction()
	handle_sledgehammer(delta)
	handle_nail(delta)
	handle_smash(delta)
	handle_impact(delta)
	handle_wolfs_smash(delta)
	
	if direction != last_direction:
		move_timer = 0.0
		last_direction = direction
	if direction != Vector2i.ZERO:
		facing_direction = direction
	update_sprite(direction)
		
		
	if is_moving:
		return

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
	
func handle_sledgehammer(delta):
	if Input.is_action_just_pressed("HAMMER 1"):
		is_charging = true
		charge_timer = 0.0
		
	if is_charging:
		charge_timer += delta
		
	if Input.is_action_just_released("HAMMER 1") and is_charging:
		release_sledgehammer()
		
func release_sledgehammer():
	is_charging = false
	
	var charge_ratio = clampf(charge_timer / sledgehammer_charge_time, 0.0, 1.0)
	var damage = int(charge_ratio * sledgehammer_max_damage)
	
	var target_tile = grid_position + facing_direction
	
	print("sledge")
	print("Target tile: ", target_tile)
	print("Charge: ", charge_ratio * 100, "%")
	print("Damage: ", damage)
	
	if damage > 0 and hit_snake(target_tile, damage):
		print("SLEDGEHAMMER HIT SNAKE!")
	else:
		impact_stunned = true
		await get_tree().create_timer(impact_miss_stun_time).timeout
		impact_stunned = false
	
	charge_timer = 0.0
	
func handle_impact(delta):
	if Input.is_action_just_pressed("HAMMER 2") and not impact_charging:
		impact_charging = true
		impact_timer = 0.0
		
	if impact_charging:
		impact_timer += delta
		repeat_delay = 0.4
		move_duration = 0.35
		
		if impact_timer >= impact_max_charge:
			release_impact()
			
	if Input.is_action_just_released("HAMMER 2") and impact_charging:
		release_impact()
 
func release_impact():
	impact_charging = false
	repeat_delay = impact_original_speed
	move_duration = 0.11

	
	var charge_ratio = clampf(impact_timer / impact_max_charge, 0.0, 1.0)
	var damage = impact_damage * charge_ratio
	
	var target = grid_position + facing_direction
	
	if hit_snake(target, int(damage)):
		print("IMPACT HIT SNAKE")
	else:
		impact_stunned = true
		await get_tree().create_timer(impact_miss_stun_time).timeout
		impact_stunned = false
	
	print("impact relaesed:")
	print("target:", target)
	print("damage:", damage)
	
	impact_timer = 0.0
func handle_nail(delta):
	if Input.is_action_just_pressed("HAMMER 3") and not nail_charging:
		nail_charging = true
		nail_timer = 0.0
		
	if nail_charging:
		nail_timer += delta

	if Input.is_action_just_released("HAMMER 3") and nail_charging:
		nail_charging = false
		
		var target = grid_position + facing_direction
		var charge = clampf(nail_timer / nail_charge_time, 0.0, 1.0)
		if windrunner.aerial_tiles.has(target):
			var object = windrunner.aerial_tiles[target]
			var destination = target + facing_direction * 3
			var damage = int(charge * 50)
			if hit_snake(destination, damage):
				windrunner.aerial_tiles.erase(target)
				grid_manager.occupied_tiles.erase(target)
				object.queue_free()
				print("NAIL HIT SNAKE!")
				nail_timer = 0.0
				return
			
			if not grid_manager.is_inside_arena(destination):
				print("nials outa range")
				nail_timer = 0.0
				return
				
			if grid_manager.is_tile_occupied(destination):
				print("nail: destination is blocked damn")
				nail_timer = 0.0
				return
				
			windrunner.aerial_tiles.erase(target)
			grid_manager.occupied_tiles.erase(target)
			object.grid_position = destination
			grid_manager.occupied_tiles[destination] = object
				
			var tween = create_tween()
			tween.tween_property(object, "position", grid_manager.grid_to_world(destination), 0.2)
				
			print("nail launched! damage:", int(charge * 50))
func handle_smash(delta):
	if Input.is_action_just_pressed("HAMMER 4"):
		smash_charging = true
		smash_timer = 0.0
		
	if smash_charging:
		smash_timer += delta
		
	if Input.is_action_just_released("HAMMER 4") and smash_charging:
		smash_charging = false
		
		if smash_timer >= smash_charge_time:
			var target = grid_position + facing_direction
			if hit_snake(target, 75):
				print("SMASH HIT SNAKE YAY")
				smash_timer = 0.0
				return
			
			if grid_manager.is_tile_occupied(target):
				var object = grid_manager.occupied_tiles[target]
				
				if not (object is bool):
					grid_manager.occupied_tiles.erase(target)
					object.queue_free()
					print("smashed")
				else:
					print("cant smash a play- ayo??")
			else:
				print("nothing to smash :<")
		else:
			print('smashed got canceled cuz not charged enough')
			
		smash_timer = 0.0
func handle_wolfs_smash(delta):
	if wolfs_smash_timer > 0.0:
		wolfs_smash_timer -= delta
		
	if Input.is_action_just_pressed("HAMMER 5") and wolfs_smash_timer <= 0.0:
		var landing_tile = grid_position + facing_direction * 2
		
		if not grid_manager.is_inside_arena(landing_tile):
			return
			
		if grid_manager.is_tile_occupied(landing_tile):
			return
			
		var old_tile = grid_position
		if grid_manager.move_player(old_tile, landing_tile):
			grid_position = landing_tile
			
			var tween = create_tween()
			tween.tween_property(self, "position", grid_manager.grid_to_world(landing_tile), move_duration)
			var strike_tile = landing_tile + facing_direction 
			if hit_snake(strike_tile, 100):
				print("WOLF'S SMASH HIT SNAKE YAY	")
			
			if grid_manager.is_tile_occupied(strike_tile):
				var object = grid_manager.occupied_tiles[strike_tile]
				
				if not (object is bool):
					grid_manager.occupied_tiles.erase(strike_tile)
					object.queue_free()
					print("wolfs smash destroyed crate or smth")
					
			wolfs_smash_timer = wolfs_smash_cooldown
			
func take_damage(amount: int):
	if game_over:
		return
		
	health -= amount
	print("HAMMER HP:", health)
	
	if health <= 0:
		end_run()
		
func end_run():
	if game_over:
		return
		
	game_over = true
	print('run is over gng')
	
	var player1 = get_parent().get_node_or_null("Player1")
	var player2 = get_parent().get_node_or_null("Player2")
	var boss = get_parent().get_node_or_null("SnekBoss")

	if player1:
		player1.set_process(false)
		player1.set_physics_process(false)

	if player2:
		player2.set_process(false)
		player2.set_physics_process(false)

	if boss:
		boss.queue_free()

	if player1:
		player1.queue_free()

	if player2:
		player2.queue_free()
		
func update_sprite(direction: Vector2i):
	if direction == Vector2i.ZERO:
		player_sprite.flip_v = false
		player_sprite.flip_h = facing_direction == Vector2i.LEFT
		
		if facing_direction == Vector2i.UP:
			player_sprite.play("idle_up")
		else:
			player_sprite.play("idle_down")
		return
	
		if facing_direction == Vector2i.UP:
			player_sprite.texture = idle_up
		elif facing_direction == Vector2i.DOWN:
			player_sprite.texture = idle_down
		elif facing_direction == Vector2i.LEFT:
			player_sprite.texture = idle_down
			player_sprite.flip_h = true
		elif facing_direction == Vector2i.RIGHT:
			player_sprite.texture = idle_down
			player_sprite.flip_h = false
		
		player_sprite.flip_v = false
		return
	
	player_sprite.flip_v = false
	if direction == Vector2i.UP:
		if player_sprite.animation != "walk_down" or not player_sprite.is_playing():
			player_sprite.play("walk_down")
		player_sprite.flip_v = true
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
