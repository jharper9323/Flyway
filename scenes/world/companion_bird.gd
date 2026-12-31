class_name CompanionBird
extends Node3D

## One of three lone companion birds the player can recruit into a trailing flock.
## Each companion rests at a quiet corner of Wood Buffalo until the player
## approaches or perches nearby, then hops into the air and falls into a
## V-formation slot behind the player. Reuses the Whooping Crane model at
## ~0.85x so no new .glb is needed.

const MODEL_PATH: String = "res://assets/models/whooping_crane.glb"
const SPECIES_PATH: String = "res://data/birds/whooping_crane.tres"
## Scale relative to the full-size Whooping Crane (~0.85x companions).
const COMPANION_SCALE: float = 0.85
## How close the player must come (or perch) to recruit the companion.
@export var recruit_radius: float = 8.0
## Unique id used so recruiting the same companion twice does not double-count.
@export var companion_id: String = ""
## Formation slot flown once recruited, relative to the player's basis (+Z is behind).
@export var slot: Vector3 = Vector3(-2.5, 0.5, 5.0)
## How quickly the companion eases toward its formation slot.
@export var follow_speed: float = 7.0
## Cruise flap beats per second while following, scaled by airspeed.
@export var cruise_flap_hz: float = 1.8

var _player: Node3D = null
var _proximity: Area3D = null
var _model: Node3D = null
var _collision_shape: CollisionShape3D = null
## Where this companion rests while unrecruited.
var _rest_position: Vector3 = Vector3.ZERO
var _rest_yaw: float = 0.0
var _joined: bool = false
## Hop/takeoff arc after recruitment.
var _hop_velocity: float = 0.0
var _hop_timer: float = 0.0
## Wing beat phase.
var _flap_phase: float = 0.0
## Slow orbit while the player is perched.
var _orbit_phase: float = 0.0
## Gentle idle bob while resting.
var _idle_phase: float = 0.0
var _wing_nodes: Array[Node3D] = []
var _wing_rest: Array[Vector3] = []
var _wing_sides: Array[float] = []

func _ready() -> void:
	_rest_position = global_position
	_rest_yaw = rotation.y
	_model = _load_model()
	_proximity = get_node_or_null("Proximity") as Area3D
	if _proximity != null:
		_proximity.body_entered.connect(_on_proximity_body_entered)
		_collision_shape = get_node_or_null("Proximity/Shape") as CollisionShape3D
		if _collision_shape != null and _collision_shape.shape is SphereShape3D:
			_collision_shape.shape.radius = recruit_radius
	_collect_wings(_model if _model != null else self)

func _process(delta: float) -> void:
	_idle_phase += delta * 2.0
	if _player == null:
		_find_player()
		if _player == null:
			return

	# FlightState.PERCHED == 1 (see flight_controller.gd).
	var perched: bool = _player.get("state") == 1

	if not _joined:
		_update_resting(delta)
		return

	if perched:
		_update_circling(delta)
	else:
		_update_following(delta)
	_apply_visuals(delta)

func _update_resting(_delta: float) -> void:
	# Idle bob on the ground until recruited.
	var bob := sin(_idle_phase) * 0.04
	global_position = Vector3(_rest_position.x, _rest_position.y + bob, _rest_position.z)
	rotation.y = _rest_yaw + sin(_idle_phase * 0.5) * 0.08
	if _model != null:
		_model.position = Vector3.ZERO
		_model.rotation = Vector3.ZERO

## Recruits this companion: hop into the air, then fall into formation.
func _join_flock() -> void:
	if _joined:
		return
	_joined = true
	var gs := _find_game_state()
	var id: String = companion_id if not companion_id.is_empty() else String(name)
	var count := 0
	if gs != null and gs.has_method("join_flock"):
		count = gs.join_flock(id)
	# Quick hop/takeoff into the air.
	_hop_velocity = 7.0
	_hop_timer = 0.7
	_flap_phase = 0.0
	print("CompanionBird %s joined the flock (%d / 3)" % [id, count])

func _update_following(delta: float) -> void:
	# Finish the takeoff arc before settling into the formation slot.
	if _hop_timer > 0.0:
		_hop_timer = maxf(_hop_timer - delta, 0.0)
		var t := 1.0 - _hop_timer / 0.7
		global_position.y = _rest_position.y + sin(t * PI) * 2.5
		if _hop_timer <= 0.0:
			global_position.y = _rest_position.y
		return

	var target := _player.global_position + _player.global_transform.basis * slot
	global_position = global_position.lerp(target, 1.0 - exp(-follow_speed * delta))

	# Fly in the same heading as the player.
	var target_yaw := _player.rotation.y
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-6.0 * delta))
	if _model != null:
		_model.rotation = Vector3.ZERO

## Circles loosely overhead while the player is perched, until takeoff.
func _update_circling(delta: float) -> void:
	_orbit_phase += delta * 0.9
	var centre := _player.global_position + Vector3.UP * 7.0
	var offset := Vector3(sin(_orbit_phase) * 5.0, 2.5, cos(_orbit_phase) * 5.0)
	var target := centre + offset
	global_position = global_position.lerp(target, 1.0 - exp(-follow_speed * delta))
	# Face toward the player.
	var dir := (_player.global_position - global_position)
	if dir.length() > 0.01:
		rotation.y = atan2(-dir.x, -dir.z)
	if _model != null:
		_model.rotation = Vector3.ZERO

func _apply_visuals(delta: float) -> void:
	var airspeed := 0.0
	if _player != null:
		# The controller keeps its airspeed private; fall back to 0 while it is absent.
		var current: Variant = _player.get("_airspeed")
		if current is float:
			airspeed = current
	var cruise := 15.0  # Matches the Whooping Crane cruise speed.
	var speed_fraction := clampf(airspeed / cruise, 0.0, 2.0)
	_flap_phase = fposmod(_flap_phase + TAU * cruise_flap_hz * speed_fraction * delta, TAU)
	var angle := sin(_flap_phase) * 0.3
	if _hop_timer > 0.0:
		angle += sin(_hop_timer * 24.0) * 0.6
	for i in _wing_nodes.size():
		_wing_nodes[i].rotation = Vector3(_wing_rest[i].x, _wing_rest[i].y, _wing_rest[i].z + _wing_sides[i] * angle)
	if _model != null:
		_model.position = Vector3(0.0, sin(_idle_phase * 3.0) * 0.05, 0.0)

func _on_proximity_body_entered(body: Node3D) -> void:
	if _joined:
		return
	if not _is_bird(body):
		return
	_join_flock()

## True for the player CharacterBody3D (exposes stamina).
func _is_bird(body: Node) -> bool:
	return body.get("stamina") is float

func _find_player() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var node := tree.root.find_child("Player", true, false)
	if node is Node3D:
		_player = node

func _find_game_state() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("/root/GameState")

## Loads the Whooping Crane model, scaled to ~0.85x of the player's crane so
## companions read as slightly smaller, re-centred on this node's origin.
func _load_model() -> Node3D:
	var scene := load(MODEL_PATH) as PackedScene
	if scene == null:
		push_warning("CompanionBird: missing model %s" % MODEL_PATH)
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		return null
	var target_span := COMPANION_SCALE * 3.4  # whooping_crane.tres model_world_span
	var species := load(SPECIES_PATH) as BirdSpecies
	if species != null and species.model_world_span > 0.0:
		target_span = COMPANION_SCALE * species.model_world_span
	var bounds := _measure(instance)
	var span := bounds.size.x
	if span > 0.001:
		var factor := target_span / span
		var centre := bounds.get_center()
		instance.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * factor), -centre * factor)
	add_child(instance)
	return instance

## Axis-aligned bounds of an instantiated model, in its own local space.
func _measure(root: Node3D) -> AABB:
	var boxes: Array[AABB] = []
	_merge_bounds(root, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		return AABB()
	var bounds := boxes[0]
	for i in range(1, boxes.size()):
		bounds = bounds.merge(boxes[i])
	return bounds

func _merge_bounds(node: Node3D, xform: Transform3D, boxes: Array[AABB]) -> void:
	var transform := xform * node.transform
	if node is MeshInstance3D and node.mesh != null:
		boxes.append(transform * node.get_aabb())
	for child in node.get_children():
		if child is Node3D:
			_merge_bounds(child, transform, boxes)

## Finds the wing nodes of the current model so they can be flapped.
func _collect_wings(root: Node3D) -> void:
	_wing_nodes.clear()
	_wing_rest.clear()
	_wing_sides.clear()
	if root == null:
		return
	var candidates: Array[Node3D] = []
	for node in root.find_children("*", "Node3D", true, false):
		var wing := node as Node3D
		if wing != null and wing.name.to_lower().contains("wing"):
			candidates.append(wing)
	for wing in candidates:
		if _has_wing_child(wing, candidates):
			continue
		_wing_nodes.append(wing)
		_wing_rest.append(wing.rotation)
		_wing_sides.append(_wing_side_of(wing.name))

func _has_wing_child(node: Node3D, candidates: Array[Node3D]) -> bool:
	for other in candidates:
		if other != node and node.is_ancestor_of(other):
			return true
	return false

## -1 for left wings, +1 for right wings.
func _wing_side_of(node_name: String) -> float:
	var lower := node_name.to_lower().rstrip("0123456789")
	if lower.contains("left"):
		return -1.0
	if lower.contains("right"):
		return 1.0
	if lower.ends_with("_l") or lower.ends_with("-l") or lower.ends_with("wingl"):
		return -1.0
	return 1.0
