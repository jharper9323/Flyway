class_name PlatteDeerHerd
extends Node3D

## Ambient grazing group of mule deer at a Platte River cottonwood grove.
##
## Every animal is a plain `Node3D` instance of `platte_deer.glb` standing in the
## grove's shade: it grazes with its neck down, lifts its head to look around, takes
## a few slow steps and twitches its ears. Nothing here uses physics or animation
## players: the wander state is stepped a few times a second, the four hip-pivoted
## legs are posed every frame and the neck carries a single eased graze angle, all
## only while the camera is close enough to see the group.
##
## The vista owns the terrain, so it hands over a height sampler callable plus the
## circles the deer should keep out of (the harvested cornfields).

const MODEL_PATH: String = "res://assets/models/platte_deer.glb"
## Grazing holds position (with a slow drift) until the timer runs out, then either
## lifts its head to look around or walks on.
const GRAZING: int = 0
const LOOKING: int = 1
const WALKING: int = 2

@export var herd_size: int = 3
## Centre and radius of the grove edge the group is scattered over, in world XZ.
@export var spawn_center: Vector2 = Vector2.ZERO
@export var spawn_radius: float = 4.0
@export var scale_range: Vector2 = Vector2(0.92, 1.06)
## Slow forward speed while wandering, and the drift speed while grazing, in m/s.
@export var walk_speed: float = 0.45
@export var graze_speed: float = 0.04
## Yaw rate used to swing the group away from obstacles, in radians per second.
@export var turn_rate: float = 0.7
@export var walk_duration: Vector2 = Vector2(3.0, 7.0)
@export var graze_duration: Vector2 = Vector2(5.0, 12.0)
@export var look_duration: Vector2 = Vector2(1.5, 3.5)
## Walking gait. The legs swing this far (radians) around their hips at full stride,
## one cycle covers `stride_length` metres of ground, and `gait_response` eases the
## stride in and out as an animal starts and stops.
@export var leg_swing_angle: float = 0.30
@export var stride_length: float = 0.9
@export var gait_response: float = 2.5
## Tiny vertical body bob while walking, in metres at the animal's own scale.
@export var body_bob: float = 0.02
## Neck pitch while grazing and how far the head tips with it, in radians.
@export var graze_angle: float = 1.35
@export var graze_head_angle: float = 0.35
@export var graze_response: float = 2.2
## Ear twitch while grazing, in radians and cycles per second.
@export var ear_twitch_angle: float = 0.14
@export var ear_twitch_hz: float = 0.35
## How far an animal may stray from the point it spawned on, in metres.
@export var roam_radius: float = 12.0
## Ground must sit this far above the water line before a deer will walk on it.
@export var min_dryness: float = 0.12
@export var water_level: float = 0.0
## Radius of the playable terrain, so the group never wanders off the mesh.
@export var bounds_radius: float = 110.0
## Wander AI is stepped at this interval instead of every frame.
@export var ai_interval: float = 0.1
## The group is only posed while the camera is within this distance, in metres.
@export var animation_distance: float = 140.0
@export var seed: int = 5129

## Terrain height sampler: Callable(x: float, z: float) -> float, set by the vista.
var height_sampler: Callable = Callable()
## (x, z, radius) circles the deer turn away from, e.g. the harvested cornfields.
var avoid_circles: PackedVector3Array = PackedVector3Array()

## One animal's wander state. The model faces -Z, so `heading` is the yaw that turns
## that forward axis onto the walk direction.
class Deer:
	var node: Node3D
	var position: Vector2
	var home: Vector2
	## Ground height under the animal, cached so the per-frame pose stays cheap.
	var ground: float = 0.0
	var heading: float = 0.0
	var target_heading: float = 0.0
	var state: int = GRAZING
	var timer: float = 0.0
	var scale: float = 1.0
	var speed: float = 0.0
	## Ground speed reached this AI step; zero while paused or blocked.
	var travel_speed: float = 0.0
	## Gait cycle phase and how far the stride has eased in (0 paused, 1 walking).
	var walk_phase: float = 0.0
	var gait: float = 0.0
	## 0 head up .. 1 muzzle down in the grass, eased so the neck never snaps.
	var graze: float = 0.0
	var twitch_phase: float = 0.0
	## Hip-pivoted leg nodes, the neck and the head with their authored rest poses.
	var leg_fl: Node3D
	var leg_fr: Node3D
	var leg_bl: Node3D
	var leg_br: Node3D
	var neck: Node3D
	var head: Node3D
	var ear_l: Node3D
	var ear_r: Node3D
	var leg_rest: Vector4 = Vector4.ZERO
	var neck_rest: float = 0.0
	var head_rest: Vector3 = Vector3.ZERO
	var ear_rest: Vector2 = Vector2.ZERO

var _animals: Array[Deer] = []
var _rng := RandomNumberGenerator.new()
var _ai_accum: float = 0.0
var _anchor: Vector3 = Vector3.ZERO
var _camera: Camera3D

func _ready() -> void:
	_rng.seed = seed
	_anchor = Vector3(spawn_center.x, water_level, spawn_center.y)
	_spawn_herd()

func _process(delta: float) -> void:
	if not _is_animated():
		return
	# Legs, neck and body bob are posed every frame so the gait stays smooth, while
	# the wander decisions keep their cheaper stepped cadence.
	_animate(delta)
	_ai_accum += delta
	if _ai_accum < ai_interval:
		return
	var step := _ai_accum
	_ai_accum = 0.0
	for deer in _animals:
		deer.timer -= step
		if deer.timer <= 0.0:
			_enter_next_state(deer)
		if deer.state == WALKING:
			_walk(deer, step)
		else:
			_graze(deer, step)

func _spawn_herd() -> void:
	var scene := load(MODEL_PATH) as PackedScene
	if scene == null:
		push_warning("PlatteDeerHerd: missing model %s" % MODEL_PATH)
		return
	for index in herd_size:
		var model := scene.instantiate() as Node3D
		if model == null:
			continue
		var deer := Deer.new()
		deer.node = model
		deer.home = _pick_spawn_point()
		deer.position = deer.home
		deer.ground = _ground(deer.home.x, deer.home.y)
		deer.heading = _rng.randf_range(0.0, TAU)
		deer.target_heading = deer.heading
		deer.state = GRAZING
		deer.timer = _rng.randf_range(0.0, graze_duration.y)
		deer.scale = _rng.randf_range(scale_range.x, scale_range.y)
		deer.speed = walk_speed * _rng.randf_range(0.85, 1.15)
		deer.twitch_phase = _rng.randf_range(0.0, TAU)
		deer.graze = 1.0
		deer.leg_fl = _find_part(model, "Leg_FL")
		deer.leg_fr = _find_part(model, "Leg_FR")
		deer.leg_bl = _find_part(model, "Leg_BL")
		deer.leg_br = _find_part(model, "Leg_BR")
		deer.neck = _find_part(model, "Neck")
		deer.head = _find_part(model, "Head")
		deer.ear_l = _find_part(model, "Ear_L")
		deer.ear_r = _find_part(model, "Ear_R")
		deer.leg_rest = Vector4(
			_rest_pitch(deer.leg_fl),
			_rest_pitch(deer.leg_fr),
			_rest_pitch(deer.leg_bl),
			_rest_pitch(deer.leg_br)
		)
		deer.neck_rest = _rest_pitch(deer.neck)
		deer.head_rest = deer.head.rotation if deer.head != null else Vector3.ZERO
		deer.ear_rest = Vector2(
			deer.ear_l.rotation.z if deer.ear_l != null else 0.0,
			deer.ear_r.rotation.z if deer.ear_r != null else 0.0
		)
		model.name = "PlatteDeer_%d" % index
		model.transform = _pose(deer)
		add_child(model)
		_animals.append(deer)

## A walkable point at the grove edge, or its centre when nothing passes.
func _pick_spawn_point() -> Vector2:
	for attempt in 48:
		var angle := _rng.randf_range(0.0, TAU)
		var distance := sqrt(_rng.randf()) * spawn_radius
		var point := spawn_center + Vector2(cos(angle), sin(angle)) * distance
		if _is_walkable(point):
			return point
	return spawn_center

func _enter_next_state(deer: Deer) -> void:
	if deer.state == GRAZING:
		# Half the time the deer simply lifts its head before grazing again.
		if _rng.randf() < 0.45:
			deer.state = LOOKING
			deer.timer = _rng.randf_range(look_duration.x, look_duration.y)
			deer.target_heading = deer.heading + _rng.randf_range(-0.8, 0.8)
		else:
			deer.state = WALKING
			deer.timer = _rng.randf_range(walk_duration.x, walk_duration.y)
			# Head back towards the grove once an animal has strayed from it.
			var to_home := deer.home - deer.position
			deer.target_heading = (
				_heading_towards(to_home) if to_home.length() > roam_radius * 0.75
				else _rng.randf_range(0.0, TAU)
			)
	else:
		deer.state = GRAZING
		deer.timer = _rng.randf_range(graze_duration.x, graze_duration.y)
		deer.target_heading = deer.heading

func _walk(deer: Deer, delta: float) -> void:
	deer.heading = _turn_towards(deer.heading, deer.target_heading, turn_rate * delta)
	var step := deer.position + _planar(_forward(deer.heading)) * deer.speed * delta
	if _is_walkable(step):
		deer.position = step
		deer.ground = _ground(step.x, step.y)
		deer.travel_speed = deer.speed
	else:
		deer.travel_speed = 0.0
		# Water, a cornfield or the map edge: swing back towards the grove.
		deer.target_heading = _heading_towards(deer.home - deer.position)

func _graze(deer: Deer, delta: float) -> void:
	# The slow graze drift keeps the legs still, so a paused animal only sways its head.
	deer.travel_speed = 0.0
	deer.heading = _turn_towards(deer.heading, deer.target_heading, turn_rate * 0.25 * delta)
	var step := deer.position + _planar(_forward(deer.heading)) * graze_speed * delta
	if _is_walkable(step):
		deer.position = step
		deer.ground = _ground(step.x, step.y)

## Poses the diagonal leg gait, the eased neck dip and the ear twitch every frame.
## Leg_FL/Leg_BR swing together and Leg_FR/Leg_BL in opposition, and the stride rate
## follows the ground speed each animal actually reached, so a blocked or grazing deer
## stands still with its muzzle down in the grass.
func _animate(delta: float) -> void:
	for deer in _animals:
		var stride_speed := clampf(deer.travel_speed, 0.0, walk_speed * 2.0)
		var target_gait := 1.0 if stride_speed > 0.01 else 0.0
		deer.gait = move_toward(deer.gait, target_gait, gait_response * delta)
		deer.walk_phase = fmod(
			deer.walk_phase + TAU * stride_speed / maxf(stride_length, 0.1) * delta, TAU
		)
		deer.twitch_phase = fmod(deer.twitch_phase + TAU * ear_twitch_hz * delta, TAU)
		var target_graze := 1.0 if deer.state == GRAZING else 0.0
		deer.graze = move_toward(deer.graze, target_graze, graze_response * delta)
		var speed_scale := clampf(stride_speed / maxf(walk_speed, 0.001), 0.0, 1.2)
		var swing := sin(deer.walk_phase) * leg_swing_angle * deer.gait * speed_scale
		_set_leg_pitch(deer.leg_fl, deer.leg_rest.x + swing)
		_set_leg_pitch(deer.leg_fr, deer.leg_rest.y - swing)
		_set_leg_pitch(deer.leg_bl, deer.leg_rest.z - swing)
		_set_leg_pitch(deer.leg_br, deer.leg_rest.w + swing)
		if deer.neck != null:
			deer.neck.rotation.x = deer.neck_rest - graze_angle * deer.graze
		if deer.head != null:
			deer.head.rotation.x = deer.head_rest.x - graze_head_angle * deer.graze
		var twitch := sin(deer.twitch_phase) * ear_twitch_angle
		if deer.ear_l != null:
			deer.ear_l.rotation.z = deer.ear_rest.x + twitch
		if deer.ear_r != null:
			deer.ear_r.rotation.z = deer.ear_rest.y - twitch
		deer.node.transform = _pose(deer)

func _set_leg_pitch(leg: Node3D, pitch: float) -> void:
	if leg != null:
		leg.rotation.x = pitch

func _pose(deer: Deer) -> Transform3D:
	var animal_basis := Basis(Vector3.UP, deer.heading).scaled(Vector3.ONE * deer.scale)
	var bob := sin(deer.walk_phase * 2.0) * body_bob * deer.gait * deer.scale
	return Transform3D(animal_basis, Vector3(deer.position.x, deer.ground - 0.02 + bob, deer.position.y))

func _is_walkable(point: Vector2) -> bool:
	if point.length() > bounds_radius:
		return false
	for circle in avoid_circles:
		if (point - Vector2(circle.x, circle.y)).length() < circle.z:
			return false
	return _ground(point.x, point.y) > water_level + min_dryness

func _ground(x: float, z: float) -> float:
	if not height_sampler.is_valid():
		return water_level
	return float(height_sampler.call(x, z))

## True while the camera is close enough for the gait and grazing to be worth posing.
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
		push_warning("PlatteDeerHerd: %s has no %s node" % [MODEL_PATH, part_name])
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
