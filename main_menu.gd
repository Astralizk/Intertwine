
extends Control

@export var game_scene: PackedScene

@onready var title: Label = $INTERTWINE
@onready var click_label: Label = $ClickAnything

var letters := []
var original_positions := []
var time_passed := 0.0
var started := false


func _ready():
	# indiviual letters
	var font = title.get_theme_font("font")
	var font_size = title.get_theme_font_size("font_size")
	var font_color = title.get_theme_color("font_color")

	var total_width = 0.0

	for i in range(title.text.length()):
		var letter_text = title.text[i]
		var letter = Label.new()

		letter.text = letter_text
		letter.add_theme_font_override("font", font)
		letter.add_theme_font_size_override("font_size", font_size)
		letter.add_theme_color_override("font_color", font_color)

		var letter_width = font.get_string_size(letter_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		letter.size = Vector2(letter_width + 2, title.size.y)

		add_child(letter)
		letters.append(letter)
		original_positions.append(Vector2.ZERO)

		total_width += letter_width + 2

	# centre
	var start_x = title.position.x + (title.size.x - total_width) / 2
	var current_x = start_x

	for i in range(letters.size()):
		letters[i].position = Vector2(current_x, title.position.y)
		original_positions[i] = letters[i].position
		current_x += letters[i].size.x

	title.visible = false


func _process(delta):
	time_passed += delta

	for i in range(letters.size()):
		var wave = sin(time_passed * 3.0 - i * 0.6)
		letters[i].position = original_positions[i] + Vector2(0, wave * 8.0)


func _input(event):
	if started:
		return

	# key press
	if event is InputEventMouseButton and event.pressed:
		start_game()

	elif event is InputEventKey and event.pressed and not event.echo:
		start_game()

	elif event is InputEventJoypadButton and event.pressed:
		start_game()


func start_game():
	if started:
		return

	started = true

	if game_scene:
		get_tree().change_scene_to_packed(game_scene)
	else:
		push_error("Assign game scene!")
