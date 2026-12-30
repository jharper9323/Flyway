extends Area3D

## Thermal updraft: lifts the bird and refills stamina while inside the column.
## The scene root is this Area3D; Core (glowing mesh) and the shape are children.

@export var radius: float = 3.0
@export var strength: float = 14.0
## Stamina points restored per second inside the column.
@export var stamina_refill: float = 40.0

@export_group("Effects")
@export var lift_upward: bool = true
@export var pull_toward_centre: bool = true

var _body: CharacterBody3D = null

func _ready() -> void:
	monitoring = true
	monitorable = true
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)

func _on_area_entered(area: Area3D) -> void:
	if _body != null:
		return
	var body := _get_body(area)
	if body != null:
		_body = body

func _on_area_exited(area: Area3D) -> void:
	var body := _get_body(area)
	if body != null and body == _body:
		_body = null

func _get_body(area: Area3D) -> CharacterBody3D:
	if area.get_collision_object_count() > 0 and area.get_collision_object(0) is CharacterBody3D:
		return area.get_collision_object(0)
	return null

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