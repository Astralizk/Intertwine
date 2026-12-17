extends CharacterBody2D

@export var player_number := 1
@export var move_duration := 0.11
@export var repeat_delay := 0.07


@onready var grid_manager = get_parent().get_node("GridManager")

var grid_position: Vector2i
var is_moving := false
var move_timer := 0.0
var last_direction := Vector2i.ZERO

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
