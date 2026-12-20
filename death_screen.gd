
extends Control

@onready var title: Label = $Label
@onready var retry: Button = $RETRY
@onready var main_menu: Button = get_node("MAIN MENU")

var original_y := 0.0


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

	title.text = "YOU FELL"
	retry.text = "RETRY"
	main_menu.text = "MAIN MENU"

	original_y = title.position.y

	title.modulate.a = 0.0
	retry.modulate.a = 0.0
	main_menu.modulate.a = 0.0

	retry.pressed.connect(_on_retry_pressed)
	main_menu.pressed.connect(_on_main_menu_pressed)

	animate_screen()


func animate_screen():
	var intro := create_tween()
	intro.tween_property(title, "modulate:a", 1.0, 1.2)
	await intro.finished

	var bob := create_tween()
	bob.set_loops()
	bob.set_trans(Tween.TRANS_SINE)
	bob.set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(title, "position:y", original_y - 10.0, 1.4)
	bob.tween_property(title, "position:y", original_y + 10.0, 1.4)

	await get_tree().create_timer(1.0, true, false, true).timeout

	var buttons := create_tween()
	buttons.set_parallel(true)
	buttons.tween_property(retry, "modulate:a", 1.0, 1.0)
	buttons.tween_property(main_menu, "modulate:a", 1.0, 1.0)

	await buttons.finished

	retry.grab_focus()


func _on_retry_pressed():
	var tree = get_tree()
	tree.paused = false
	tree.reload_current_scene()
	queue_free()

func _on_main_menu_pressed():
	get_tree().paused = false
	get_tree().change_scene_to_file("res://MainMenu.tscn")
