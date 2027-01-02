extends Area3D

## Wind current zone: a standalone Area3D that pushes every CharacterBody3D
## overlapping it along wind_direction at boost_speed, and reduces the
## player's stamina drain while inside by stamina_drain_multiplier.
##
## Drop scenes/world/wind_current.tscn into a level and it works on its own:
## no project.godot, autoload, or existing scene changes are required.

@export var wind_direction: Vector3 = Vector3(0.0, 0.0, -1.0):
	set(value):
		wind_direction = value
		if wind_direction.length() > 0.0:
			wind_direction = wind_direction.normalized()
		if is_node_ready():
			_align_effects_to_wind()

@export var boost_speed: float = 10.0
## Stamina drain multiplier for the player while inside (1.0 = normal drain,
## 0.0 = no drain).
@export var stamina_drain_multiplier: float = 0.5

## CharacterBody3D bodies currently overlapping the zone.
var _bodies: Array[CharacterBody3D] = []
@onready var _ribbons: GPUParticles3D = $Ribbons
@onready var _motes: GPUParticles3D = $Motes

func _ready() -> void:
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_align_effects_to_wind()
	# The current can be rotated/moved after _ready() and wind_direction is
	# authored in world space, so re-align effects whenever the transform changes.
	set_notify_transform(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_node_ready():
		_align_effects_to_wind()

func _align_effects_to_wind() -> void:
	# wind_direction is authored in world space; express it in each effect's
	# local space so ribbons and motes stream with the actual push vector.
	_align_effect_to_wind(_ribbons)
	_align_effect_to_wind(_motes)

func _align_effect_to_wind(node: Node3D) -> void:
	if node == null:
		return
	if wind_direction.length_squared() < 0.0001:
		return
	var local_dir: Vector3 = (global_transform.basis.inverse() * wind_direction).normalized()
	if local_dir.length_squared() < 0.0001:
		return
	var up := Vector3.RIGHT if absf(local_dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	node.transform.basis = Basis.looking_at(local_dir, up)

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		_bodies.append(body)

func _on_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		_bodies.erase(body)

func _physics_process(delta: float) -> void:
	if _bodies.is_empty():
		return

	var push := wind_direction.normalized() * boost_speed * delta
	for body in _bodies:
		if _is_bird(body):
			# flight_controller rebuilds its velocity from input every frame, which
			# cancels a velocity-only push, so the current carries the bird instead.
			body.move_and_collide(push)
		else:
			body.velocity += push

	_apply_stamina_relief(delta)

## The player bird is the CharacterBody3D that exposes stamina.
func _is_bird(body: Node) -> bool:
	return body.get("stamina") is float

func _apply_stamina_relief(delta: float) -> void:
	var relief := 1.0 - clampf(stamina_drain_multiplier, 0.0, 1.0)
	if relief <= 0.0:
		return
	var bird := _find_bird()
	if bird == null or not _bodies.has(bird):
		return
	# Credit stamina each frame to offset the player's airborne drain while
	# inside the current. Rate matches flight_controller's regen scale.
	bird.stamina = clampf(bird.stamina + relief * 18.0 * delta, 0.0, bird.max_stamina)
	bird.stamina_changed.emit(bird.stamina / bird.max_stamina)

func _find_bird() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var node := tree.root.find_child("Player", true, false)
	if node == null or not node.get("stamina") is float:
		return null
	return node
