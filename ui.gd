
extends CanvasLayer

@onready var player1 = get_parent().get_node("Player1")
@onready var player2 = get_parent().get_node("Player2")
@onready var snake = get_parent().get_node("SnekBoss")

@onready var player1_bar: ProgressBar = $Player1HP
@onready var player2_bar: ProgressBar = $Player2HP
@onready var snake_bar: ProgressBar = $SnakeHP

func _process(_delta):
	if is_instance_valid(player1):
		player1_bar.value = float(player1.health) / player1.max_health * 100.0

	if is_instance_valid(player2):
		player2_bar.value = float(player2.health) / player2.max_health * 100.0

	if is_instance_valid(snake):
		snake_bar.value = snake.get_health_percent()
