class_name SandhillCraneFlock
extends Node3D

## Ambient roosting flock of sandhill cranes on a shallow Platte River sandbar.
##
## Every bird is a plain `Node3D` instance of `platte_sandhill_crane.glb` standing in
## the shallows where a braided island falls into a channel: it bobs gently, dips its
## neck to probe the water now and then and turns its head to scan the river. Nothing
## here uses physics, animation players or navigation: the roost state is stepped a
## few times a second, and the neck, head and body are only posed while the camera is
## close enough to see them.
##
## The vista owns the terrain, so it hands over a height sampler callable plus the
## water line, and the flock settles on sand that sits just under it.

const MODEL_PATH: String = "res://assets/models/platte_sandhill_crane.glb"
## Standing upright and bobbing, or dipped down probing the shallows.
const RESTING: int = 0
const PECKING: int = 1

@export var flock_size: int = 7
## Centre and radius of the roost the flock is scattered over, in world XZ.
@export var spawn_center: Vector2 = Vector2.ZERO
@export var spawn_radius: float = 2.2
@export var scale_range: Vector2 = Vector2(0.92, 1.08)
## How far a bird may shuffle from where it landed, in metres.
@export var roam_radius: float = 1.4
@export var shuffle_speed: float = 0.06
## Feet sit this far into the wet sand, in metres.
@export var wade_sink: float = 0.02
## A bird only settles where the sand sits between these heights relative to the
## water line, so the flock wades in the shallows instead of standing on dry sand.
@export var min_wade_depth: float = -0.20
@export var max_wade_depth: float = 0.05
@export var water_level: float = 0.0
## Radius of the playable terrain, so the flock never settles off the mesh.
@export var bounds_radius: float = 110.0
## Roost AI is stepped at this interval instead of every frame.
@export var ai_interval: float = 0.12
## The flock is only posed while the camera is within this distance, in metres.
@export var animation_distance: float = 140.0
@export var seed: int = 7331

@export_group("Idle Animation")
## Slow breathing bob, in metres and cycles per second.
@export var bob_height: float = 0.012
@export var bob_hz: float = 0.42
## How far the neck dips when a bird probes the water, in radians.
@export var peck_angle: float = 1.5
@export var peck_head_angle: float = 0.4
@export var peck_duration: Vector2 = Vector2(0.5, 0.9)
@export var rest_duration: Vector2 = Vector2(2.5, 7.0)
## Small probing wobble at the bottom of a dip, in radians and cycles per second.
@export var probe_angle: float = 0.08
@export var probe_hz: float = 1.6
## Head scan while resting: yaw amplitude and cycles per second.
@export var head_sway_angle: float = 0.12
@export var head_sway_hz: float = 0.22
## How quickly the neck eases into and out of a dip, per second.
@export var peck_speed: float = 5.0
@export var turn_rate: float = 0.5

## Terrain height sampler: Callable(x: float, z: float) -> float, set by the vista.
var height_sampler: Callable = Callable()

## One roosting bird's idle state. The model faces -Z, so `heading` is the yaw that
## turns that forward axis onto the direction the bird is facing.
class Crane:
	var node: Node3D
	var position: Vector2
	var home: Vector2
	## Ground height under the bird, cached so the per-frame pose stays cheap.
	var ground: float = 0.0
	var heading: float = 0.0
	var target_heading: float = 0.0
	var state: int = RESTING
	var timer: float = 0.0
	var scale: float = 1.0
	## 0 upright .. 1 fully dipped, eased so the neck never snaps.
	var peck: float = 0.0
	var bob_phase: float = 0.0
	var sway_phase: float = 0.0
	var probe_phase: float = 0.0
	## Neck and head pivots with their authored rest rotations.
	var neck: Node3D
	var head: Node3D
	var neck_rest: float = 0.0
	var head_rest: Vector3 = Vector3.ZERO

var _birds: Array[Crane] = []
var _rng := RandomNumberGenerator.new()
var _ai_accum: float = 0.0
var _anchor: Vector3 = Vector3.ZERO
var _camera: Camera3D

func _ready() -> void:
	_rng.seed = seed
	_anchor = Vector3(spawn_center.x, water_level, spawn_center.y)
	_spawn_flock()

func _process(delta: float) -> void:
	if not _is_animated():
		return
	# Necks and bodies are posed every frame so the bob stays smooth, while the
	# roost decisions keep their cheaper stepped cadence.
	_animate(delta)
	_ai_accum += delta
	if _ai_accum < ai_interval:
		return
	var step := _ai_accum
	_ai_accum = 0.0
	for crane in _birds:
		crane.timer -= step
		if crane.timer <= 0.0:
			_enter_next_state(crane)
		crane.heading = _turn_towards(crane.heading, crane.target_heading, turn_rate * step)
		_shuffle(crane, step)

func _spawn_flock() -> void:
	var scene := load(MODEL_PATH) as PackedScene
	if scene == null:
		push_warning("SandhillCraneFlock: missing model %s" % MODEL_PATH)
		return
	for index in flock_size:
		var model := scene.instantiate() as Node3D
		if model == null:
			continue
		var crane := Crane.new()
		crane.node = model
		crane.home = _pick_spawn_point()
		crane.position = crane.home
		crane.ground = _ground(crane.home.x, crane.home.y)
		crane.heading = _rng.randf_range(0.0, TAU)
		crane.target_heading = crane.heading
		crane.state = RESTING
		crane.timer = _rng.randf_range(0.0, rest_duration.y)
		crane.scale = _rng.randf_range(scale_range.x, scale_range.y)
		crane.bob_phase = _rng.randf_range(0.0, TAU)
		crane.sway_phase = _rng.randf_range(0.0, TAU)
		crane.probe_phase = _rng.randf_range(0.0, TAU)
		crane.neck = _find_part(model, "Neck")
		crane.head = _find_part(model, "Head")
		crane.neck_rest = _rest_pitch(crane.neck)
		crane.head_rest = crane.head.rotation if crane.head != null else Vector3.ZERO
		model.name = "SandhillCrane_%d" % index
		model.transform = _pose(crane)
		add_child(model)
		_birds.append(crane)

## A wading point in the roost, or the roost centre when nothing passes.
func _pick_spawn_point() -> Vector2:
	for attempt in 48:
		var angle := _rng.randf_range(0.0, TAU)
		var distance := sqrt(_rng.randf()) * spawn_radius
		var point := spawn_center + Vector2(cos(angle), sin(angle)) * distance
		if _is_roostable(point):
			return point
	return spawn_center

func _enter_next_state(crane: Crane) -> void:
	if crane.state == PECKING:
		crane.state = RESTING
		crane.timer = _rng.randf_range(rest_duration.x, rest_duration.y)
		# Cranes scan the river between dips instead of standing frozen.
		crane.target_heading = crane.heading + _rng.randf_range(-0.7, 0.7)
	else:
		crane.state = PECKING
		crane.timer = _rng.randf_range(peck_duration.x, peck_duration.y)
		crane.target_heading = crane.heading

## A resting crane drifts a few centimetres at a time; a probing one stays planted.
func _shuffle(crane: Crane, delta: float) -> void:
	if crane.state == PECKING:
		return
	var step := crane.position + _planar(_forward(crane.heading)) * shuffle_speed * delta
	if (step - crane.home).length() > roam_radius or not _is_roostable(step):
		crane.target_heading = _heading_towards(crane.home - crane.position)
		return
	crane.position = step
	crane.ground = _ground(step.x, step.y)

## Poses the breathing bob, the neck dip and the head scan. A dipping bird folds its
## neck down towards the water and probes there, a resting one sways its head slowly.
func _animate(delta: float) -> void:
	for crane in _birds:
		crane.bob_phase = fmod(crane.bob_phase + TAU * bob_hz * delta, TAU)
		crane.sway_phase = fmod(crane.sway_phase + TAU * head_sway_hz * delta, TAU)
		crane.probe_phase = fmod(crane.probe_phase + TAU * probe_hz * delta, TAU)
		var target := 1.0 if crane.state == PECKING else 0.0
		crane.peck = move_toward(crane.peck, target, peck_speed * delta)
		var probe := sin(crane.probe_phase) * probe_angle * crane.peck
		if crane.neck != null:
			crane.neck.rotation.x = crane.neck_rest - peck_angle * crane.peck + probe
		if crane.head != null:
			crane.head.rotation.x = crane.head_rest.x - peck_head_angle * crane.peck - probe * 0.5
			crane.head.rotation.y = (
				crane.head_rest.y
				+ sin(crane.sway_phase) * head_sway_angle * (1.0 - crane.peck)
			)
		crane.node.transform = _pose(crane)

func _pose(crane: Crane) -> Transform3D:
	var crane_basis := Basis(Vector3.UP, crane.heading).scaled(Vector3.ONE * crane.scale)
	# A dipping bird settles a touch as it folds its neck down.
	var settle := crane.peck * 0.01 * crane.scale
	var bob := sin(crane.bob_phase) * bob_height * crane.scale * (1.0 - crane.peck * 0.5)
	var origin := Vector3(crane.position.x, crane.ground - wade_sink + bob - settle, crane.position.y)
	return Transform3D(crane_basis, origin)

func _is_roostable(point: Vector2) -> bool:
	if point.length() > bounds_radius:
		return false
	var depth := _ground(point.x, point.y) - water_level
	return depth >= min_wade_depth and depth <= max_wade_depth

func _ground(x: float, z: float) -> float:
	if not height_sampler.is_valid():
		return water_level
	return float(height_sampler.call(x, z))

## True while the camera is close enough for the idle animation to be worth posing.
func _is_animated() -> bool:
	if animation_distance <= 0.0:
		return true
	if _camera == null or not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_3d()
	if _camera == null:
		return true
	return _camera.global_position.distance_squared_to(_anchor) < animation_distance * animation_distance

## Finds a named part of the imported model, warning when the model changes shape.
func _find_part(model: Node3D, part_name: String) -> Node3D:
	var part := model.find_child(part_name, true, false) as Node3D
	if part == null:
		push_warning("SandhillCraneFlock: %s has no %s node" % [MODEL_PATH, part_name])
	return part

func _rest_pitch(node: Node3D) -> float:
	return node.rotation.x if node != null else 0.0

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
