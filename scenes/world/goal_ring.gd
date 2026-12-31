extends Area3D

## Flyway goal gate. Flying through the Area3D completes the current leg, which
## advances GameState to the next stopover; the gate then relocates to that
## stopover and disables itself once the whole route is flown. Only the trigger
## remains: the visible torus mesh is gone, so the gate reads as open sky.

## Ring position for each stopover, in route order.
@export var stop_positions: PackedVector3Array = PackedVector3Array()

var _passed: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	GameState.current_stop_index_changed.connect(_on_stop_index_changed)
	# Every fresh flight starts at the first stopover with a fresh clock.
	if GameState.current_stop_index < 0 or GameState.is_migration_complete():
		GameState.reset_stops()
	else:
		_place_ring()

func _on_body_entered(body: Node3D) -> void:
	if _passed or not body is CharacterBody3D:
		return
	_passed = true
	GameState.advance_stop()

func _on_stop_index_changed(_index: int) -> void:
	_place_ring()

func _place_ring() -> void:
	var index := maxi(GameState.current_stop_index, 0)
	if index >= stop_positions.size():
		visible = false
		set_deferred("monitoring", false)
		return
	global_position = stop_positions[index]
	visible = true
	_passed = false
	set_deferred("monitoring", true)
