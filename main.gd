
extends Node2D

@export var quit_hold_time := 1.5

@onready var paused_label: Label = $UI/PausedLabel
@onready var quitting_label: Label = $UI/QuittingLabel

var esc_timer := 0.0
var esc_was_pressed := false
var pause_requested := false


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	paused_label.process_mode = Node.PROCESS_MODE_ALWAYS
	quitting_label.process_mode = Node.PROCESS_MODE_ALWAYS

	paused_label.visible = false
	quitting_label.visible = false


func _process(delta):
	if Input.is_key_pressed(KEY_ESCAPE):
		esc_timer += delta

		if esc_timer > 0.15:
			paused_label.visible = false
			quitting_label.visible = true

		if esc_timer >= quit_hold_time:
			get_tree().quit()
	else:
		esc_timer = 0.0
		quitting_label.visible = false
		paused_label.visible = get_tree().paused


func _input(event):
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		if event.pressed and not event.echo:
			if not esc_was_pressed:
				esc_was_pressed = true
				pause_requested = !get_tree().paused
				get_tree().paused = pause_requested

		elif not event.pressed:
			esc_was_pressed = false
