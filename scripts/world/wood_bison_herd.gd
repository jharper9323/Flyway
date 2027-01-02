class_name WoodBisonHerd
extends Node3D

## Lightweight wood bison herd for one of the Wood Buffalo park meadows.
##
## Every animal is a plain `Node3D` instance of `wood_bison.glb` moved straight onto
## the vista terrain: it walks slowly forward with a diagonal leg gait, stops now and
## then to graze, and turns smoothly away from water, the map edge and any avoided
## clearing. Nothing here uses physics or animation players: the wander state is
## stepped a few times a second and the four hip-pivoted leg nodes are posed every
## frame, so two dozen animals stay cheap next to the scatter.
##
## The vista owns the terrain, so it hands over a height sampler callable plus the
## circles the herd should keep out of (the salt sheet, the landing shelf, landmarks).

const MODEL_PATH: String = "res://assets/models/wood_bison.glb"
## Grazing holds position (with a slow drift) until the timer runs out, then walks.
const GRAZING: int = 0
const WALKING: int = 1

@export var herd_size: int = 8
## Centre and radius of the meadow the herd is scattered over, in world XZ.
@export var spawn_center: Vector2 = Vector2(-14.0, 44.0)
@export var spawn_radius: float = 16.0
@export var scale_range: Vector2 = Vector2(0.95, 1.15)
## Slow forward speed while wandering, and the drift speed while grazing, in m/s.
@export var walk_speed: float = 0.6
@export var graze_speed: float = 0.05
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
## How far an animal may stray from the point it spawned on, in metres.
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
## Terrain height sampler: Callable(x: float, z: float) -> float, set by the vista.
var height_sampler: Callable = Callable()
## (x, z, radius) circles the herd turns away from, e.g. the salt pan or the spawn shelf.
var avoid_circles: PackedVector3Array = PackedVector3Array()

## One animal's wander state. The model faces -Z, so `heading` is the yaw that turns
## that forward axis onto the walk direction.
class Bison:
	var node: Node3D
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
	## Hip-pivoted leg nodes and the head, with their authored rest pitch.
	var leg_fl: Node3D
	var leg_fr: Node3D
	var leg_bl: Node3D
	var leg_br: Node3D
	var head: Node3D
	var leg_rest: Vector4 = Vector4.ZERO
	var head_rest: float = 0.0

var _animals: Array[Bison] = []
var _rng := RandomNumberGenerator.new()
var _ai_accum: float = 0.0

func _ready() -> void:
	_rng.seed = seed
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
	var scene := load(MODEL_PATH) as PackedScene
	if scene == null:
		push_warning("WoodBisonHerd: missing model %s" % MODEL_PATH)
		return
	for index in herd_size:
		var model := scene.instantiate() as Node3D
		if model == null:
			continue
		var bison := Bison.new()
		bison.node = model
		bison.home = _pick_spawn_point()
		bison.position = bison.home
		bison.heading = _rng.randf_range(0.0, TAU)
		bison.target_heading = bison.heading
		bison.state = GRAZING
		bison.timer = _rng.randf_range(0.0, graze_duration.y)
		bison.scale = _rng.randf_range(scale_range.x, scale_range.y)
		bison.speed = walk_speed * _rng.randf_range(0.85, 1.15)
		bison.leg_fl = _find_part(model, "Leg_FL")
		bison.leg_fr = _find_part(model, "Leg_FR")
		bison.leg_bl = _find_part(model, "Leg_BL")
		bison.leg_br = _find_part(model, "Leg_BR")
		bison.head = _find_part(model, "Head")
		bison.leg_rest = Vector4(
			_rest_pitch(bison.leg_fl),
			_rest_pitch(bison.leg_fr),
			_rest_pitch(bison.leg_bl),
			_rest_pitch(bison.leg_br)
		)
		bison.head_rest = _rest_pitch(bison.head)
		model.name = "WoodBison_%d" % index
		model.transform = _pose(bison)
		add_child(model)
		_animals.append(bison)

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
		# Head back towards the meadow once an animal has strayed from it.
		var to_home := bison.home - bison.position
		bison.target_heading = (
			_heading_towards(to_home) if to_home.length() > roam_radius * 0.75
			else _rng.randf_range(0.0, TAU)
		)
	else:
		bison.state = GRAZING
		bison.timer = _rng.randf_range(graze_duration.x, graze_duration.y)
		bison.target_heading = bison.heading

func _walk(bison: Bison, delta: float) -> void:
	bison.heading = _turn_towards(bison.heading, bison.target_heading, turn_rate * delta)
	var step := bison.position + _planar(_forward(bison.heading)) * bison.speed * delta
	if _is_walkable(step):
		bison.position = step
		bison.travel_speed = bison.speed
	else:
		bison.travel_speed = 0.0
		# Water, the salt sheet or the map edge: swing back towards the meadow.
		bison.target_heading = _heading_towards(bison.home - bison.position)

func _graze(bison: Bison, delta: float) -> void:
	# The slow graze drift keeps the legs still, so a paused animal only sways its head.
	bison.travel_speed = 0.0
	bison.heading = _turn_towards(bison.heading, bison.target_heading, turn_rate * 0.25 * delta)
	var step := bison.position + _planar(_forward(bison.heading)) * graze_speed * delta
	if _is_walkable(step):
		bison.position = step

## Poses the diagonal leg gait and the subtle body bob every frame. Leg_FL/Leg_BR
## swing together and Leg_FR/Leg_BL in opposition, and the stride rate follows the
## ground speed each animal actually reached, so a blocked or grazing bison stands still.
func _animate(delta: float) -> void:
	for bison in _animals:
		var stride_speed := clampf(bison.travel_speed, 0.0, walk_speed * 2.0)
		var target_gait := 1.0 if stride_speed > 0.01 else 0.0
		bison.gait = move_toward(bison.gait, target_gait, gait_response * delta)
		bison.walk_phase = fmod(
			bison.walk_phase + TAU * stride_speed / maxf(stride_length, 0.1) * delta, TAU
		)
		bison.nod_phase = fmod(bison.nod_phase + TAU * graze_nod_hz * delta, TAU)
		var speed_scale := clampf(stride_speed / maxf(walk_speed, 0.001), 0.0, 1.2)
		var swing := sin(bison.walk_phase) * leg_swing_angle * bison.gait * speed_scale
		_set_leg_pitch(bison.leg_fl, bison.leg_rest.x + swing)
		_set_leg_pitch(bison.leg_fr, bison.leg_rest.y - swing)
		_set_leg_pitch(bison.leg_bl, bison.leg_rest.z - swing)
		_set_leg_pitch(bison.leg_br, bison.leg_rest.w + swing)
		if bison.head != null:
			var nod := sin(bison.nod_phase) * graze_nod_angle * (1.0 - bison.gait)
			bison.head.rotation.x = bison.head_rest + nod
		bison.node.transform = _pose(bison)

func _set_leg_pitch(leg: Node3D, pitch: float) -> void:
	if leg != null:
		leg.rotation.x = pitch

## Finds a named part of the imported model, warning when the model changes shape.
func _find_part(model: Node3D, part_name: String) -> Node3D:
	var part := model.find_child(part_name, true, false) as Node3D
	if part == null:
		push_warning("WoodBisonHerd: %s has no %s node" % [MODEL_PATH, part_name])
	return part

func _rest_pitch(node: Node3D) -> float:
	return node.rotation.x if node != null else 0.0

func _pose(bison: Bison) -> Transform3D:
	var bison_basis := Basis(Vector3.UP, bison.heading).scaled(Vector3.ONE * bison.scale)
	var ground := _ground(bison.position.x, bison.position.y)
	var bob := sin(bison.walk_phase * 2.0) * body_bob * bison.gait * bison.scale
	return Transform3D(bison_basis, Vector3(bison.position.x, ground - 0.03 + bob, bison.position.y))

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
