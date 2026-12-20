
extends Control

@export var main_menu_scene: PackedScene

@onready var part1: Label = $Part1
@onready var part2: Label = $Part2
@onready var intro_sound: AudioStreamPlayer2D = $IntroSound
@onready var parry: AudioStreamPlayer2D = $Flash

var flash: ColorRect


func _ready():
	# title
	part1.modulate.a = 0.0
	part2.modulate.a = 0.0

	# flash
	flash = ColorRect.new()
	flash.color = Color.WHITE
	flash.modulate.a = 0.0
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.z_index = 100
	add_child(flash)

	play_intro()



func play_intro():
	# INTER appears
	intro_sound.play()
	part1.modulate.a = 1.0

	await get_tree().create_timer(0.35).timeout

	# TWINE appears
	intro_sound.play()
	part2.modulate.a = 1.0

	await get_tree().create_timer(0.2).timeout

	# Flash
	parry.play()
	var flash_tween = create_tween()
	flash_tween.tween_property(flash, "modulate:a", 1.0, 0.03)
	flash_tween.tween_interval(0.06)
	flash_tween.tween_property(flash, "modulate:a", 0.0, 0.1)

	await flash_tween.finished

	# Main menu
	if main_menu_scene:
		get_tree().change_scene_to_packed(main_menu_scene)
	else:
		push_error("assign main menu")
