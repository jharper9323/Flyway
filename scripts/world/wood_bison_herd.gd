class_name WoodBisonHerd
extends Node3D

## Lightweight wood bison herd for one of the Wood Buffalo park meadows.
##
## Every animal is a `Node3D` container holding one `wood_bison_v2.glb` (walking)
## or `wood_bison_grazing.glb` (grazing) model. The herd walks slowly on the terrain
## with a diagonal leg gait, follows a gentle closed wander loop, and pauses to graze;
## grazing animals stay anchored with a head scan and a subtle idle sway. The model is
## swapped on each state change, so the walk and grazing meshes both appear without
## doubling the herd's draw cost. Nothing here uses physics or animation players.
##
## The vista owns the terrain, so it hands over a height sampler callable plus the
## circles the herd should keep out of (the salt sheet, the landing shelf, landmarks).

const MODEL_WALK: String = "res://assets/models/wood_bison.glb"
const MODEL_GRAZE: String = "res://assets/models/wood_bison.glb"
## Grazing holds position (with no drift) until the timer runs out, then walks.
const GRAZING: int = 0
const WALKING: int = 1

@export var herd_size: int = 8
## Centre and radius of the meadow the herd is scattered over, in world XZ.
@export var spawn_center: Vector2 = Vector2(-14.0, 44.0)
@export var spawn_radius: float = 16.0
@export var scale_range: Vector2 = Vector2(0.95, 1.15)
## Slow forward speed while wandering, in m/s. Grazing animals do not move.
@export var walk_speed: float = 0.6
## Yaw rate used to swing the herd away from obstacles, in radians per second.
@export var turn_rate: float = 0.8
@export var walk_duration: Vector2 = Vector2(5.0, 13.0)
@export var graze_duration: Vector2 = Vector2(4.0, 11.0)
## Walking gait. The legs swing this far (radians) around their hips at full stride,
## one cycle covers `stride_length` metres of ground, and `gait_response` eases the
## stride in and out as an animal starts and stops.
@export var leg_swing_angle: float = 0.42
@export var stride_length: float = 1.1
@export var gait_response: float = 2.5
## Tiny vertical body bob while walking, in metres at the animal's own scale.
@export var body_bob: float = 0.03
## Gentle head nod while grazing, in radians and cycles per second.
@export var graze_nod_angle: float = 0.06
@export var graze_nod_hz: float = 0.18
## How far an animal may stray from its spawn/home point, in metres.
@export var roam_radius: float = 20.0
## Ground must sit this far above the water line before a bison will walk on it.
@export var min_dryness: float = 0.10
@export var water_level: float = -0.45
## Radius of the playable terrain, so the herd never wanders off the mesh.
@export var bounds_radius: float = 110.0
## Wander AI is stepped at this interval instead of every frame, keeping the herd
## cheap while the slow walk and graze drift still read as continuous.
@export var ai_interval: float = 0.1
@export var seed: int = 4127
## Slow closed wander loop. Walking animals circle their home point on an ellipse;
## the radii/speeds are randomised per animal so the herd does not move as one.
@export var loop_radius_min: float = 5.0
@export var loop_radius_max: float = 14.0
@export var loop_speed_min: float = 0.05
@export var loop_speed_max: float = 0.12
@export var loop_wander: float = 0.45
## Hooves sit this far below the sampled terrain to hide the mesh/terrain seam.
@export var foot_sink: float = 0.015
## Grazing idle sway, in radians, plus its cycle rate.
@export var graze_idle_sway: float = 0.012
@export var graze_idle_hz: float = 0.12
## Terrain height sampler: Callable(x: float, z: float) -> float, set by the vista.
var height_sampler: Callable = Callable()
## (x, z, radius) circles the herd turns away from, e.g. the salt pan or the spawn shelf.
var avoid_circles: PackedVector3Array = PackedVector3Array()

## One animal's wander state. The model faces -Z, so `heading` is the yaw that turns
## that forward axis onto the travel direction.
class Bison:
	var node: Node3D
	var model: Node3D
	var legs: Array[Node3D] = []
	var head: Node3D
	var leg_rest: Vector4 = Vector4.ZERO
	var head_rest: float = 0.0
	var position: Vector2
	var home: Vector2
	var heading: float
	var target_heading: float
	var state: int
	var timer: float
	var scale: float
	var speed: float
	## Ground speed reached this AI step; zero while paused or blocked.
	var travel_speed: float = 0.0
	## Gait cycle phase and how far the stride has eased in (0 paused, 1 walking).
	var walk_phase: float = 0.0
	var gait: float = 0.0
	var nod_phase: float = 0.0
	var sway_phase: float = 0.0
	## Closed wander loop around `home`.
	var loop_center: Vector2
	var loop_radius: float = 10.0
	var loop_speed: float = 0.08
	var loop_phase: float = 0.0
	var loop_wobble: float = 0.5

var _animals: Array[Bison] = []
var _rng := RandomNumberGenerator.new()
var _ai_accum: float = 0.0
var _walk_scene: PackedScene
var _graze_scene: PackedScene

func _ready() -> void:
	_rng.seed = seed
	_walk_scene = load(MODEL_WALK) as PackedScene
	_graze_scene = load(MODEL_GRAZE) as PackedScene
	if _walk_scene == null:
		push_error("WoodBisonHerd: missing walk model %s" % MODEL_WALK)
	if _graze_scene == null:
		push_error("WoodBisonHerd: missing grazing model %s" % MODEL_GRAZE)
	if _walk_scene == null or _graze_scene == null:
		return
	_spawn_herd()

func _process(delta: float) -> void:
	# Legs and body bob are posed every frame so the stride stays smooth, while the
	# wander decisions keep their cheaper stepped cadence.
	_animate(delta)
	_ai_accum += delta
	if _ai_accum < ai_interval:
		return
	var step := _ai_accum
	_ai_accum = 0.0
	for bison in _animals:
		bison.timer -= step
		if bison.timer <= 0.0:
			_enter_next_state(bison)
		if bison.state == WALKING:
			_walk(bison, step)
		else:
			_graze(bison, step)

func _spawn_herd() -> void:
	for index in herd_size:
		var container := Node3D.new()
		container.name = "WoodBison_%d" % index
		# Collision body so the player crane cannot walk through the bison.
		var body := StaticBody3D.new()
		body.name = "BisonBody"
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.55
		capsule.height = 1.6
		var col := CollisionShape3D.new()
		col.shape = capsule
		col.position = Vector3(0.0, 0.8, 0.0)
		body.add_child(col)
		container.add_child(body)
		var bison := Bison.new()
		bison.node = container
		bison.home = _pick_spawn_point()
		bison.position = bison.home
		bison.heading = _rng.randf_range(0.0, TAU)
		bison.target_heading = bison.heading
		# A natural mix: most animals are walking when the herd forms, the rest graze.
		bison.state = GRAZING if _rng.randf() < 0.4 else WALKING
		bison.timer = (
			_rng.randf_range(graze_duration.x, graze_duration.y)
			if bison.state == GRAZING
			else _rng.randf_range(walk_duration.x, walk_duration.y)
		)
		bison.scale = _rng.randf_range(scale_range.x, scale_range.y)
		bison.speed = walk_speed * _rng.randf_range(0.85, 1.15)
		bison.loop_center = bison.home
		bison.loop_radius = _rng.randf_range(loop_radius_min, loop_radius_max)
		bison.loop_speed = _rng.randf_range(loop_speed_min, loop_speed_max)
		bison.loop_phase = _rng.randf_range(0.0, TAU)
		bison.loop_wobble = _rng.randf_range(0.2, 1.0)
		if not _bind_model(bison, _walk_scene if bison.state == WALKING else _graze_scene):
			continue
		container.transform = _pose(bison)
		add_child(container)
		_animals.append(bison)

## Replaces the active model with the walk or grazing GLB, rebinds the hip/head
## nodes and resets the gait so the new mesh starts in a clean pose.
func _bind_model(bison: Bison, scene: PackedScene) -> bool:
	if scene == null:
		return false
	var new_model := scene.instantiate() as Node3D
	if new_model == null:
		return false
	new_model.name = "BisonModel"
	if bison.model != null:
		bison.node.remove_child(bison.model)
		bison.model.free()
	bison.model = new_model
	bison.node.add_child(new_model)
	_bind_parts(bison)
	bison.gait = 0.0
	bison.nod_phase = 0.0
	bison.sway_phase = _rng.randf_range(0.0, TAU)
	return true

func _bind_parts(bison: Bison) -> void:
	bison.legs.clear()
	for part_name in ["Leg_FL", "Leg_FR", "Leg_BL", "Leg_BR"]:
		var part := bison.model.find_child(part_name, true, false) as Node3D
		bison.legs.append(part)
		if part == null:
			push_warning("WoodBisonHerd: %s has no %s node" % [MODEL_WALK, part_name])
	bison.head = bison.model.find_child("Head", true, false) as Node3D
	if bison.head == null:
		push_warning("WoodBisonHerd: %s has no Head node" % MODEL_WALK)
	bison.leg_rest = Vector4(
		_rest_pitch(bison.legs[0]),
		_rest_pitch(bison.legs[1]),
		_rest_pitch(bison.legs[2]),
		_rest_pitch(bison.legs[3])
	)
	bison.head_rest = _rest_pitch(bison.head)

## A walkable point in the spawn meadow, or the meadow centre when nothing passes.
func _pick_spawn_point() -> Vector2:
	for attempt in 48:
		var angle := _rng.randf_range(0.0, TAU)
		var distance := sqrt(_rng.randf()) * spawn_radius
		var point := spawn_center + Vector2(cos(angle), sin(angle)) * distance
		if _is_walkable(point):
			return point
	return spawn_center

func _enter_next_state(bison: Bison) -> void:
	if bison.state == GRAZING:
		bison.state = WALKING
		bison.timer = _rng.randf_range(walk_duration.x, walk_duration.y)
		# Start the closed loop at the animal's current angle around home.
		bison.loop_center = bison.home
		bison.loop_radius = _rng.randf_range(loop_radius_min, loop_radius_max)
		bison.loop_speed = _rng.randf_range(loop_speed_min, loop_speed_max)
		bison.loop_phase = atan2(
			bison.position.y - bison.home.y, bison.position.x - bison.home.x
		)
		bison.loop_wobble = _rng.randf_range(0.2, 1.0)
		bison.target_heading = bison.heading
		_bind_model(bison, _walk_scene)
	else:
		bison.state = GRAZING
		bison.timer = _rng.randf_range(graze_duration.x, graze_duration.y)
		bison.target_heading = bison.heading
		_bind_model(bison, _graze_scene)

## Walking bison follow a slow, wobbling ellipse around home. The model's -Z axis is
## turned onto the travel direction by `heading`; blocked steps wait and swing home.
func _walk(bison: Bison, delta: float) -> void:
	bison.loop_phase = fmod(bison.loop_phase + bison.loop_speed * delta, TAU)
	var wobble := sin(bison.loop_phase * 1.7 + bison.loop_wobble) * loop_wander
	var radius := bison.loop_radius * (1.0 + wobble * 0.25)
	var target := Vector2(
		bison.loop_center.x + cos(bison.loop_phase) * radius,
		bison.loop_center.y + sin(bison.loop_phase) * radius * 0.72
	)
	var to_target := target - bison.position
	if to_target.length() > 0.75:
		bison.target_heading = _heading_towards(to_target.normalized())
	bison.heading = _turn_towards(bison.heading, bison.target_heading, turn_rate * delta)
	var step := bison.position + _planar(_forward(bison.heading)) * bison.speed * delta
	# Minimum separation: never clump into another bison.
	var separated := true
	for other in _animals:
		if other == bison:
			continue
		if step.distance_to(other.position) < 1.6:
			separated = false
			break
	if not separated:
		bison.travel_speed = 0.0
		bison.target_heading = _heading_towards(bison.loop_center - bison.position)
	elif _is_walkable(step):
		bison.position = step
		bison.travel_speed = bison.speed
	else:
		bison.travel_speed = 0.0
		# Water, the salt sheet or the map edge: swing back towards the loop.
		bison.target_heading = _heading_towards(bison.loop_center - bison.position)

## Grazing bison stay anchored: no positional drift, only the head scan and the
## subtle body sway posed in `_animate`.
func _graze(bison: Bison, delta: float) -> void:
	bison.travel_speed = 0.0
	bison.heading = _turn_towards(bison.heading, bison.target_heading, turn_rate * 0.1 * delta)

## Poses the diagonal leg gait, the grazing head nod/scan and the idle sway every
## frame. Leg_FL/Leg_BR swing together and Leg_FR/Leg_BL in opposition.
func _animate(delta: float) -> void:
	for bison in _animals:
		var stride_speed := clampf(bison.travel_speed, 0.0, walk_speed * 2.0)
		var target_gait := 1.0 if stride_speed > 0.01 else 0.0
		bison.gait = move_toward(bison.gait, target_gait, gait_response * delta)
		bison.walk_phase = fmod(
			bison.walk_phase + TAU * stride_speed / maxf(stride_length, 0.1) * delta, TAU
		)
		bison.nod_phase = fmod(bison.nod_phase + TAU * graze_nod_hz * delta, TAU)
		bison.sway_phase += delta
		var speed_scale := clampf(stride_speed / maxf(walk_speed, 0.001), 0.0, 1.2)
		var swing := sin(bison.walk_phase) * leg_swing_angle * bison.gait * speed_scale
		for i in bison.legs.size():
			var sign := 1.0 if i % 2 == 0 else -1.0
			_set_leg_pitch(bison.legs[i], bison.leg_rest[i] + swing * sign)
		if bison.head != null:
			var is_grazing := 1.0 if bison.state == GRAZING else 0.0
			var nod := sin(bison.nod_phase) * graze_nod_angle * is_grazing
			var idle := sin(bison.sway_phase * TAU * graze_idle_hz) * graze_idle_sway * is_grazing
			bison.head.rotation.x = bison.head_rest + nod + idle
			bison.head.rotation.y = sin(bison.nod_phase * 0.5) * 0.06 * is_grazing
		bison.node.transform = _pose(bison)

func _set_leg_pitch(leg: Node3D, pitch: float) -> void:
	if leg != null:
		leg.rotation.x = pitch

## Finds a named part of the imported model, warning when the model changes shape.
func _rest_pitch(node: Node3D) -> float:
	return node.rotation.x if node != null else 0.0

func _pose(bison: Bison) -> Transform3D:
	var basis := Basis(Vector3.UP, bison.heading)
	if bison.state == GRAZING:
		# A few degrees of lazy roll/yaw keeps a grazing animal from looking frozen.
		var sway := sin(bison.sway_phase * TAU * graze_idle_hz) * graze_idle_sway
		basis = basis * Basis(Vector3.RIGHT, sway) * Basis(Vector3.UP, sway * 0.4)
	var ground := _ground(bison.position.x, bison.position.y)
	var bob := 0.0
	if bison.state == WALKING:
		bob = sin(bison.walk_phase * 2.0) * body_bob * bison.gait * bison.scale
	else:
		bob = sin(bison.sway_phase * TAU * graze_idle_hz) * 0.004 * bison.scale
	return Transform3D(basis, Vector3(bison.position.x, ground - foot_sink + bob, bison.position.y))

func _is_walkable(point: Vector2) -> bool:
	if point.length() > bounds_radius:
		return false
	for circle in avoid_circles:
		if (point - Vector2(circle.x, circle.y)).length() < circle.z:
			return false
	return _ground(point.x, point.y) > water_level + min_dryness

func _ground(x: float, z: float) -> float:
	if not height_sampler.is_valid():
		return 0.0
	return float(height_sampler.call(x, z))

## Yaw that points the model's -Z forward axis along `direction`.
func _heading_towards(direction: Vector2) -> float:
	if direction.length_squared() < 0.0001:
		return 0.0
	return atan2(-direction.x, -direction.y)

func _forward(heading: float) -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))

func _planar(direction: Vector3) -> Vector2:
	return Vector2(direction.x, direction.z)

## Steps `heading` towards `target` at a fixed rate, so turns stay smooth.
func _turn_towards(heading: float, target: float, max_step: float) -> float:
	return heading + clampf(wrapf(target - heading, -PI, PI), -max_step, max_step)
