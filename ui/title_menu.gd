class_name TitleMenu
extends CanvasLayer
## The title menu, over the start pasture of the run's first trip (no veil: the flock grazes
## behind, the camera zoomed on the shepherd and the dog): Play, Options, Credits, Quit. Options
## swaps the buttons for the player's volumes (`VolumeBar`s, saved at once), Credits for a text;
## both have Back (or Escape). Play fades the menu out, then `play_pressed`.

signal play_pressed

## Time (s) the menu takes to fade out once Play is clicked.
const FADE_TIME := 0.3

## Set once Play is clicked.
var _leaving: bool = false

@onready var _root: Control = $Root
@onready var _buttons: Control = %Buttons
@onready var _options: Control = %Options
@onready var _credits: Control = %Credits


func _ready() -> void:
	(%Play as Button).pressed.connect(_play)
	(%OptionsButton as Button).pressed.connect(_show.bind(_options))
	(%CreditsButton as Button).pressed.connect(_show.bind(_credits))
	(%Quit as Button).pressed.connect(_quit)
	(%OptionsBack as Button).pressed.connect(_show.bind(_buttons))
	(%CreditsBack as Button).pressed.connect(_show.bind(_buttons))


func _unhandled_input(event: InputEvent) -> void:
	if not _leaving and not _buttons.visible and event.is_action_pressed("pause"):
		_show(_buttons)
		get_viewport().set_input_as_handled()


## Shows one panel (buttons, options or credits) in place of the others.
func _show(panel: Control) -> void:
	if _leaving:
		return
	Sound.play(&"ui_click")
	for shown: Control in [_buttons, _options, _credits]:
		shown.visible = shown == panel



func _quit() -> void:
	if _leaving:
		return
	_leaving = true
	Sound.play(&"ui_click")
	get_tree().quit()


func _play() -> void:
	if _leaving:
		return
	_leaving = true
	Sound.play(&"ui_click")
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := create_tween()
	fade.tween_property(_root, "modulate:a", 0.0, FADE_TIME)
	await fade.finished
	play_pressed.emit()
	queue_free()
