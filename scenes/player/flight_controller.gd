class_name BirdPlayer
extends CharacterBody3D

## Player bird controller.
## Left/right input yaws the bird and it always flies along its facing direction,
## so turns swing the whole bird around instead of strafing it sideways; W/S work
## the throttle. Spacebar flaps climb and spend stamina, gliding sinks along the
## species' sink curve, and the SpringArm camera eases in behind the new heading.
## The wing beat itself lives in bird_model.gd.

const FLAP_COOLDOWN := 0.12
## Seconds a spacebar flap keeps the wings beating hard (see bird_model.gd).
const CLIMB_EFFORT_SEC := 0.9
const STAMINA_PER_FLAP := 6.0
const STAMINA_REGEN_PER_SEC := 18.0
const DEFAULT_SPECIES_PATH := "res://data/birds/arctic_tern.tres"

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var flight_audio: FlightAudio = $FlightAudio
@onready var bird_model: BirdModel = $BirdModel

@export_group("Airspeed")
## Hard cap on airspeed, in units/sec. The species' cruise speed sets the cruise value.
@export var max_speed: float = 18.0
## Airspeed with W held, as a multiple of the species' cruise speed.
@export var boost_speed_scale: float = 1.25
## Airspeed with S held, as a fraction of the species' cruise speed.
@export var brake_speed_scale: float = 0.55
## How fast airspeed changes, in units/sec^2.
@export var airspeed_accel: float = 9.0
## Glide sink multiplier; higher sinks faster.
@export var glide_sink_multiplier: float = 1.0
## Vertical clamp so the bird cannot fall through the world.
@export var min_altitude: float = 0.0

@export_group("Turning")
## Yaw rate at full left/right input, in radians/sec. The active species'
## turn_rate replaces this at spawn (crane 1.2, tern 1.8, hummingbird 3.5).
@export var turn_speed: float = 1.8
## How fast the yaw rate ramps toward the input, in radians/sec^2.
@export var turn_accel: float = 7.0
## Peak bank/roll into a full-rate turn, in radians (~29 degrees).
@export var max_bank_angle: float = 0.5

@export_group("Stamina")
@export var max_stamina: float = 100.0

@export_group("Camera")
## Higher values = slower, laggier camera follow.
@export var camera_lag: float = 6.0
## While above min_altitude the camera keeps its offset; near the ground it tightens.
@export var camera_ground_lag: float = 14.0
## How quickly the camera swings in behind the bird's new heading (higher = tighter).
@export var camera_turn_lag: float = 8.0
@export var camera_height_offset: Vector3 = Vector3(0.0, 1.6, 3.0)

var stamina: float = 100.0

## Derived from the active species (see GameState.active_species).
var glide_sink_curve: Curve
var flap_impulse: float = 8.0
## Airspeed treated as a full-strength wind (speed ratio 1.0) by the flight audio.
var cruise_speed: float = 12.0

## Forward airspeed along the bird's heading, in units/sec.
var _airspeed: float = 0.0
## Current yaw rate in radians/sec; positive turns left.
var _yaw_rate: float = 0.0
var _camera_yaw: float = 0.0
var _flap_timer: float = 0.0
## 0..1 charge of recent flapping, drives the faster climbing wing beat.
var _climb_effort: float = 0.0
var _camera_target: Vector3 = Vector3.ZERO
var _is_grounding: bool = false

signal stamina_changed(fraction: float)
signal landed

func _ready() -> void:
	var species := _load_active_species()
	_apply_species(species)
	bird_model.show_species(species)
	stamina = max_stamina
	_airspeed = cruise_speed
	_camera_yaw = rotation.y
	_camera_target = global_position + Basis(Vector3.UP, _camera_yaw) * camera_height_offset
	spring_arm.global_position = _camera_target
	spring_arm.global_rotation = Vector3(0.0, _camera_yaw, 0.0)
	var gs := _find_game_state()
	if gs != null and gs.has_signal("active_species_changed"):
		gs.active_species_changed.connect(_on_active_species_changed)

func _load_active_species() -> BirdSpecies:
	var gs := _find_game_state()
	if gs != null and gs.active_species != null:
		return gs.active_species
	return load(DEFAULT_SPECIES_PATH) as BirdSpecies

func _find_game_state() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("/root/GameState")

func _on_active_species_changed(species: BirdSpecies) -> void:
	_apply_species(species)
	bird_model.show_species(species)
	stamina = minf(stamina, max_stamina)

func _apply_species(species_data: BirdSpecies) -> void:
	if species_data == null:
		species_data = load(DEFAULT_SPECIES_PATH) as BirdSpecies
	if species_data == null:
		return
	# A missing sink curve means "still glides": level glide at low speed.
	if species_data.glide_sink_curve != null:
		glide_sink_curve = species_data.glide_sink_curve
	flap_impulse = species_data.flap_impulse if species_data.flap_impulse > 0.0 else flap_impulse
	turn_speed = species_data.turn_rate if species_data.turn_rate > 0.0 else turn_speed
	if species_data.max_flap_stamina > 0.0:
		max_stamina = species_data.max_flap_stamina
	if species_data.cruise_speed > 0.0:
		cruise_speed = species_data.cruise_speed
		max_speed = cruise_speed * boost_speed_scale

func _process(delta: float) -> void:
	_flap_timer = maxf(_flap_timer - delta, 0.0)
	_climb_effort = maxf(_climb_effort - delta / CLIMB_EFFORT_SEC, 0.0)

	if Input.is_action_just_pressed("flap") and _flap_timer <= 0.0:
		_flap()

	_handle_stamina(delta)
	_handle_turning(delta)
	_handle_airspeed(delta)
	_handle_glide(delta)
	move_and_slide()
	_update_visuals()
	_update_camera(delta)
	_check_ground()

func _physics_process(_delta: float) -> void:
	flight_audio.set_speed_ratio(clampf(velocity.length() / maxf(cruise_speed, 0.01), 0.0, 1.0))

func _handle_turning(delta: float) -> void:
	if _is_grounding:
		_yaw_rate = 0.0
		velocity = Vector3.ZERO
		return

	var turn_input := Input.get_axis("move_left", "move_right")
	# Positive yaw swings the -Z forward axis toward -X, so the axis is inverted to
	# keep the right arrow turning the bird to the right on screen.
	_yaw_rate = move_toward(_yaw_rate, -turn_input * turn_speed, turn_accel * delta)
	rotation.y = wrapf(rotation.y + _yaw_rate * delta, -PI, PI)

func _handle_airspeed(delta: float) -> void:
	if _is_grounding:
		_airspeed = 0.0
		return

	var throttle := Input.get_axis("move_back", "move_forward")
	var target_speed := cruise_speed
	if throttle > 0.0:
		target_speed = lerpf(cruise_speed, cruise_speed * boost_speed_scale, throttle)
	elif throttle < 0.0:
		target_speed = lerpf(cruise_speed, cruise_speed * brake_speed_scale, -throttle)
	_airspeed = move_toward(_airspeed, minf(target_speed, max_speed), airspeed_accel * delta)

	# The bird always flies where it points: no sideways (X) strafing.
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() > 0.000001:
		forward = forward.normalized()
	velocity.x = forward.x * _airspeed
	velocity.z = forward.z * _airspeed

func _handle_glide(delta: float) -> void:
	if _is_grounding:
		return

	var sink := 1.2
	if glide_sink_curve != null:
		# Fast glides sink more steeply; the curve maps airspeed fraction -> sink.
		var speed_fraction: float = clampf(_airspeed / maxf(cruise_speed, 0.001), 0.0, 1.0)
		sink = glide_sink_curve.sample(speed_fraction) * glide_sink_multiplier
	velocity.y = move_toward(velocity.y, -sink, delta * 12.0)

func _handle_stamina(delta: float) -> void:
	if _is_grounding:
		stamina = minf(max_stamina, stamina + STAMINA_REGEN_PER_SEC * delta)
		stamina_changed.emit(stamina / max_stamina)
		return
	var spend := 0.0
	if _flap_timer > 0.0:
		spend += STAMINA_PER_FLAP * delta
	if velocity.y < -1.0:
		spend += STAMINA_PER_FLAP * 0.5 * delta
	stamina = clampf(stamina - spend + STAMINA_REGEN_PER_SEC * 0.25 * delta, 0.0, max_stamina)
	stamina_changed.emit(stamina / max_stamina)

func _flap() -> void:
	_flap_timer = FLAP_COOLDOWN
	flight_audio.play_flap()
	if stamina <= 0.0:
		return
	stamina = maxf(0.0, stamina - STAMINA_PER_FLAP)
	velocity.y += flap_impulse
	_climb_effort = 1.0
	_animate_wings()

func _animate_wings() -> void:
	bird_model.flap()

func _update_visuals() -> void:
	var bank := 0.0
	if turn_speed > 0.001:
		bank = max_bank_angle * clampf(_yaw_rate / turn_speed, -1.0, 1.0)
	bird_model.set_bank(bank)
	bird_model.set_flight_state(
		velocity.y, _airspeed / maxf(cruise_speed, 0.001), _climb_effort, _is_grounding
	)

func _update_camera(delta: float) -> void:
	# Exponential smoothing of the camera target gives a gentle lag that feels weighty.
	_camera_yaw = lerp_angle(_camera_yaw, rotation.y, 1.0 - exp(-camera_turn_lag * delta))
	var offset := Basis(Vector3.UP, _camera_yaw) * camera_height_offset
	var blend: float = 1.0 - exp(-(camera_lag if not _is_grounding else camera_ground_lag) * delta)
	_camera_target = _camera_target.lerp(global_position + offset, blend)
	spring_arm.global_position = _camera_target
	spring_arm.global_rotation = Vector3(0.0, _camera_yaw, 0.0)

func _check_ground() -> void:
	if global_position.y <= min_altitude + 0.05:
		if not _is_grounding:
			_is_grounding = true
			velocity = Vector3.ZERO
			landed.emit()
	else:
		_is_grounding = false
