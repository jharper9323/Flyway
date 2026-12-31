extends Area3D

## Thermal updraft: lifts the bird and refills stamina while inside the column.
## The scene root is this Area3D; Core (glowing mesh) and the shape are children.

@export var radius: float = 3.0
@export var strength: float = 14.0
## Stamina points restored per second inside the column.
@export var stamina_refill: float = 40.0
## Stable id for this thermal, used by the Catch the Draft chain bonus.
@export var thermal_id: String = ""
## Chain-tracking id; falls back to the node name when not set.
var _chain_id: String = ""

@export_group("Effects")
@export var lift_upward: bool = true
@export var pull_toward_centre: bool = true

var _body: CharacterBody3D = null

func _ready() -> void:
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_chain_id = thermal_id if not thermal_id.is_empty() else name

func _on_body_entered(body: Node3D) -> void:
	if _body != null:
		return
	if body is CharacterBody3D:
		_body = body
		# Catch the Draft: extend the chain of unique thermals entered in a row.
		var gs := _find_game_state()
		if gs != null and gs.has_method("register_thermal_entry"):
			gs.register_thermal_entry(_chain_id)

func _on_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D and body == _body:
		_body = null

func _physics_process(delta: float) -> void:
	if _body == null:
		return
	if pull_toward_centre:
		var offset := _body.global_position - global_position
		var horizontal := Vector3(offset.x, 0.0, offset.z)
		if horizontal.length() > 0.001:
			_body.global_position += horizontal.normalized() * minf(horizontal.length(), strength * delta)
	if lift_upward:
		_body.velocity.y += strength * delta
	# Refill stamina from the updraft.
	var gs := _find_game_state()
	if gs != null and gs.has_method("refill_stamina"):
		gs.refill_stamina(stamina_refill * delta)

func _find_game_state() -> Node:
	return get_tree().root.get_node_or_null("/root/GameState")