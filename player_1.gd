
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
@onready var hammer_attack: Sprite2D = $HammerAttack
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
var impact_original_move_duration := move_duration

var health := 100
var game_over := false

# Aiming
var aiming := false
var aim_direction := Vector2i.DOWN
var selected_ability := 0

# Charge border
var charge_visual_active := false
var charge_ability := 0

# Hammer attack tween
var hammer_tween: Tween
var hammer_rest_position: Vector2
var hammer_rest_rotation: float


func _ready():
	grid_position = grid_manager.world_to_grid(position)
	position = grid_manager.grid_to_world(grid_position)
	grid_manager.register_player(self, grid_position)

	hammer_rest_position = hammer_attack.position
	hammer_rest_rotation = hammer_attack.rotation
	hammer_attack.visible = false


func hit_snake(tile: Vector2i, damage: int) -> bool:
	print("snakehit attempt yay: ", tile, " damage: ", damage)
	if snake_boss == null or not is_instance_valid(snake_boss):
		print("wtf???? no snake???")
		return false

	var result = snake_boss.damage_segment_at(tile, damage)
	print("yayyyy snake hit result: ", result)
	return result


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

	# Handle aiming first.
	if handle_aiming():
		update_sprite(Vector2i.ZERO)
		queue_redraw()
		return

	# Start aiming with abilities 1-4.
	handle_hammer_abilities()

	if aiming:
		update_sprite(Vector2i.ZERO)
		queue_redraw()
		return

	var direction := get_input_direction()

	handle_sledgehammer(delta)
	handle_nail(delta)
	handle_smash(delta)
	handle_impact(delta)
	handle_wolfs_smash(delta)

	if charge_visual_active:
		queue_redraw()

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


# HAMMER ATTACK ANIMATIONS

func animate_hammer(ability: int):
	if hammer_tween and hammer_tween.is_running():
		hammer_tween.kill()

	hammer_attack.visible = true
	hammer_attack.position = hammer_rest_position
	hammer_attack.rotation = hammer_rest_rotation
	hammer_attack.scale = Vector2.ONE

	var direction := Vector2(facing_direction)
	var angle := direction.angle() + PI / 2.0

	hammer_tween = create_tween()
	hammer_tween.set_trans(Tween.TRANS_BACK)
	hammer_tween.set_ease(Tween.EASE_OUT)

	match ability:
		1: # Sledgehammer
			hammer_tween.tween_property(hammer_attack, "rotation", angle - 1.4, 0.2)
			hammer_tween.tween_property(hammer_attack, "rotation", angle + 1.0, 0.10)

		2: # Impact
			hammer_tween.tween_property(hammer_attack, "scale", Vector2(1.5, 0.7), 0.15)
			hammer_tween.tween_property(hammer_attack, "scale", Vector2(0.8, 1.3), 0.1)

		3: # Nail
			hammer_tween.tween_property(hammer_attack, "position", hammer_rest_position + direction * 20.0, 0.12)
			hammer_tween.tween_property(hammer_attack, "position", hammer_rest_position, 0.18)

		4: # Smash
			hammer_tween.tween_property(hammer_attack, "position", hammer_rest_position - direction * 12.0, 0.15)
			hammer_tween.tween_property(hammer_attack, "position", hammer_rest_position + direction * 16.0, 0.10)

		5: # Wolf's Smash
			hammer_tween.tween_property(hammer_attack, "scale", Vector2(0.7, 1.3), 0.12)
			hammer_tween.tween_property(hammer_attack, "position", hammer_rest_position + direction * 18.0, 0.12)

	hammer_tween.tween_property(hammer_attack, "position", hammer_rest_position, 0.15)
	hammer_tween.parallel().tween_property(hammer_attack, "rotation", hammer_rest_rotation, 0.15)
	hammer_tween.parallel().tween_property(hammer_attack, "scale", Vector2.ONE, 0.15)
	hammer_tween.tween_callback(func(): hammer_attack.visible = false)


# HAMMER AIMING

func handle_hammer_abilities():
	for i in range(1, 5):
		var action = "HAMMER " + str(i)

		if Input.is_action_just_pressed(action):
			start_aiming(i)
			return


func start_aiming(ability: int):
	if not aiming:
		aim_direction = facing_direction

	selected_ability = ability
	aiming = true
	queue_redraw()


func handle_aiming() -> bool:
	if not aiming:
		return false

	for i in range(1, 5):
		var action = "HAMMER " + str(i)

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
		selected_ability = 0

	queue_redraw()
	return true


func confirm_aim():
	charge_ability = selected_ability
	charge_visual_active = true

	match selected_ability:
		1:
			is_charging = true
			charge_timer = 0.0

		2:
			impact_charging = true
			impact_timer = 0.0

		3:
			nail_charging = true
			nail_timer = 0.0

		4:
			smash_charging = true
			smash_timer = 0.0

	selected_ability = 0
	queue_redraw()


# SLEDGEHAMMER

func handle_sledgehammer(delta):
	if Input.is_action_just_pressed("HAMMER 1") and not is_charging:
		is_charging = true
		charge_timer = 0.0

	if is_charging:
		charge_timer += delta

	if Input.is_action_just_released("HAMMER 1") and is_charging:
		release_sledgehammer()


func release_sledgehammer():
	is_charging = false
	charge_visual_active = false
	queue_redraw()

	animate_hammer(1)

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


# IMPACT

func handle_impact(delta):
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
	charge_visual_active = false
	queue_redraw()

	animate_hammer(2)

	repeat_delay = impact_original_speed
	move_duration = impact_original_move_duration

	var charge_ratio = clampf(impact_timer / impact_max_charge, 0.0, 1.0)
	var damage = int(impact_damage * charge_ratio)

	var target = grid_position + facing_direction

	if hit_snake(target, int(damage)):
		print("IMPACT HIT SNAKE")
	else:
		impact_stunned = true
		await get_tree().create_timer(impact_miss_stun_time).timeout
		impact_stunned = false

	print("impact released:")
	print("target:", target)
	print("damage:", damage)

	impact_timer = 0.0


# NAIL

func handle_nail(delta):
	if nail_charging:
		nail_timer += delta

	if Input.is_action_just_released("HAMMER 3") and nail_charging:
		nail_charging = false
		charge_visual_active = false
		queue_redraw()

		animate_hammer(3)

		var target = grid_position + facing_direction
		var charge = clampf(nail_timer / nail_charge_time, 0.0, 1.0)

		if windrunner.aerial_tiles.has(target):
			var object = windrunner.aerial_tiles[target]
			var destination = target + facing_direction * 3
			var damage = int(charge * 50)
			var snake_hit := false

			for i in range(1, 4):
				var projectile_tile = target + facing_direction * i
				if hit_snake(projectile_tile, damage):
					snake_hit = true
					break

			if snake_hit:
				windrunner.aerial_tiles.erase(target)
				grid_manager.occupied_tiles.erase(target)
				object.queue_free()
				print("NAIL HIT SNAKE!")
				nail_timer = 0.0
				return

			if not grid_manager.is_inside_arena(destination):
				print("nails outta range")
				nail_timer = 0.0
				return

			if grid_manager.is_tile_occupied(destination):
				print("nail: destination is blocked damn")
				nail_timer = 0.0
				return

			windrunner.aerial_tiles.erase(target)
			grid_manager.occupied_tiles.erase(target)

			var tween = create_tween()
			tween.tween_property(object, "position", grid_manager.grid_to_world(destination), 0.2)
			await tween.finished

			grid_manager.occupied_tiles[destination] = object
			print("nail launched! damage:", int(charge * 50))

		nail_timer = 0.0


# SMASH

func handle_smash(delta):
	if smash_charging:
		smash_timer += delta

		if smash_timer >= smash_charge_time:
			smash_charging = false
			charge_visual_active = false
			queue_redraw()

			animate_hammer(4)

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

		smash_timer = 0.0


# WOLF'S SMASH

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

			animate_hammer(5)

			var tween = create_tween()
			tween.tween_property(self, "position", grid_manager.grid_to_world(landing_tile), move_duration)
			await tween.finished
			var strike_tile = landing_tile + facing_direction

			if hit_snake(strike_tile, 100):
				print("WOLF'S SMASH HIT SNAKE YAY")

			if grid_manager.is_tile_occupied(strike_tile):
				var object = grid_manager.occupied_tiles[strike_tile]

				if not (object is bool):
					grid_manager.occupied_tiles.erase(strike_tile)
					object.queue_free()
					print("wolfs smash destroyed crate or smth")

			wolfs_smash_timer = wolfs_smash_cooldown


# CHARGE BORDER

func get_charge_progress() -> float:
	match charge_ability:
		1:
			return clampf(charge_timer / sledgehammer_charge_time, 0.0, 1.0)
		2:
			return clampf(impact_timer / impact_max_charge, 0.0, 1.0)
		3:
			return clampf(nail_timer / nail_charge_time, 0.0, 1.0)
		4:
			return clampf(smash_timer / smash_charge_time, 0.0, 1.0)

	return 0.0


func _draw():
	var size = grid_manager.tile_size

	# Nail trajectory preview while aiming.
	if aiming and selected_ability == 3:
		var start_tile = aim_direction

		# Highlight the aerial object tile.
		var target_rect = Rect2(
			Vector2(start_tile.x * size, start_tile.y * size),
			Vector2(size, size)
		)

		draw_rect(target_rect, Color(1.0, 0.45, 0.05, 0.35), true)
		draw_rect(target_rect, Color(1.0, 0.45, 0.05), false, 3.0)

		# Show the three tiles the launched object will travel through.
		for i in range(1, 4):
			var projectile_tile = start_tile + aim_direction * i
			var projectile_rect = Rect2(
				Vector2(projectile_tile.x * size, projectile_tile.y * size),
				Vector2(size, size)
			)

			var alpha = 0.35 - (i - 1) * 0.08
			draw_rect(projectile_rect, Color(0.2, 0.8, 1.0, alpha), true)
			draw_rect(projectile_rect, Color(0.2, 0.8, 1.0, 0.9), false, 2.0)

		return

	if not aiming and not charge_visual_active:
		return

	var offset = Vector2(aim_direction.x, aim_direction.y) * size + Vector2(size / 2.0, size / 2.0)

	var rect = Rect2(
		offset - Vector2(size / 2.0, size / 2.0),
		Vector2(size, size)
	)

	# Background border
	draw_rect(rect, Color(1.0, 0.45, 0.05, 0.25), false, 3.0)

	if not charge_visual_active:
		return

	# Draw charge clockwise around the tile.
	var progress = get_charge_progress()
	var corners = [
		rect.position,
		rect.position + Vector2(size, 0),
		rect.position + Vector2(size, size),
		rect.position + Vector2(0, size),
		rect.position
	]

	var remaining = progress * size * 4.0
	var charge_color = Color(1.0, 0.55, 0.05)

	for i in range(4):
		var start = corners[i]
		var finish = corners[i + 1]
		var edge_length = start.distance_to(finish)

		if remaining >= edge_length:
			draw_line(start, finish, charge_color, 4.0, true)
			remaining -= edge_length
		elif remaining > 0.0:
			var end_point = start.lerp(finish, remaining / edge_length)
			draw_line(start, end_point, charge_color, 4.0, true)
			break
		else:
			break


# DAMAGE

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

	var death_screen = preload("res://death_screen.tscn").instantiate()
	get_tree().root.add_child(death_screen)

# SPRITES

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
