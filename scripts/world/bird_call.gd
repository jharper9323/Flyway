class_name BirdCallHandler
extends Node

## Diegetic [C] bugle call. Registers InputMap at runtime.

func _ready() -> void:
	if not InputMap.has_action("bird_call"):
		InputMap.add_action("bird_call")
		var key := InputEventKey.new()
		key.keycode = KEY_C
		InputMap.action_add_event("bird_call", key)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("bird_call"):
		_call()

func _call() -> void:
	var audio := AudioStreamPlayer.new()
	add_child(audio)
	# safe guard if stream unassigned
	if audio.stream != null:
		audio.play()
	# answer logic would go here; omitted minimal
