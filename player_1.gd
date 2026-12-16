extends CharacterBody2D

@export var player_number := 1
@export var move_speed := 180.0

func _physics_process(_delta):
	var direction := Vector2.ZERO
	
	if player_number == 1:
		direction.x = Input.get_axis("P1 LEFT", "P1 RIGHT")
		direction.y = Input.get_axis("P1 UP", "P1 DOWN")
	else:
		direction.x = Input.get_axis("P2 LEFT", "P2 RIGHT")
		direction.y = Input.get_axis("P2 UP", "P2 DOWN")
		
	direction = direction.normalized()
	
	velocity = direction * move_speed
	move_and_slide()
