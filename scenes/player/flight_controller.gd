class_name BirdPlayer
extends CharacterBody3D

## Player bird controller.
## WASD/arrows steer, spacebar flaps, gliding sinks according to the active species'
## glide sink curve, and the SpringArm camera eases with a configurable lag.

const FLAP_COOLDOWN := 0.12
const STAMINA_PER_FLAP := 6.0
const STAMINA_REGEN_PER_SEC := 18.0
const DEFAULT_SPECIES_PATH := "res://data/birds/arctic_tern.tres"

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var flight_audio: FlightAudio = $FlightAudio
@onready var bird_model: BirdModel = $BirdModel

## Hard cap on how fast the bird can travel.
@export var max_speed: float = 18.0
## Horizontal steering speed in units/sec.
@export var steering_speed: float = 12.0
## Glide sink multiplier; higher sinks faster.
@export var glide_sink_multiplier: float = 1.0
## Vertical clamp so the bird cannot fall through the world.
@export var min_altitude: float = 0.0

@export_group("Stamina")
@export var max_stamina: float = 100.0

@export_group("Camera")
## Higher values = slower, laggier camera follow.
@export var camera_lag: float = 6.0
## While above min_altitude the camera keeps its offset; near the ground it tightens.
@export var camera_ground_lag: float = 14.0
@export var camera_height_offset: Vector3 = Vector3(0.0, 1.6, 3.0)

var stamina: float = 100.0

## Derived from the active species (see GameState.active_species).
var glide_sink_curve: Curve
var flap_impulse: float = 8.0
var turn_rate: float = 1.8
## Airspeed treated as a full-strength wind (speed ratio 1.0) by the flight audio.
var cruise_speed: float = 12.0

var _flap_timer: float = 0.0
var _camera_target: Vector3 = Vector3.ZERO
var _is_grounding: bool = false

signal stamina_changed(fraction: float)
signal landed

func _ready() -> void:
	var species := _load_active_species()
	_apply_species(species)
	bird_model.show_species(species)
	stamina = max_stamina
	_camera_target = global_position + camera_height_offset
	spring_arm.global_position = _camera_target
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
	turn_rate = species_data.turn_rate if species_data.turn_rate > 0.0 else turn_rate
	if species_data.max_flap_stamina > 0.0:
		max_stamina = species_data.max_flap_stamina
	if species_data.cruise_speed > 0.0:
		cruise_speed = species_data.cruise_speed
		max_speed = species_data.cruise_speed

func _process(delta: float) -> void:
	_flap_timer = maxf(_flap_timer - delta, 0.0)

	if Input.is_action_just_pressed("flap") and _flap_timer <= 0.0:
		_flap()

	_handle_stamina(delta)
	_handle_input(delta)
	_handle_glide(delta)
	move_and_slide()
	_update_camera(delta)
	_check_ground()

func _physics_process(_delta: float) -> void:
	flight_audio.set_speed_ratio(clampf(velocity.length() / maxf(cruise_speed, 0.01), 0.0, 1.0))

func _handle_input(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis := global_transform.basis
	var forward := basis.z * -1.0
	var right := basis.x

	if _is_grounding:
		velocity = Vector3.ZERO
		return

	var desired := (forward * -input.y + right * input.x) * steering_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(
		Vector3(desired.x, 0.0, desired.z), steering_speed * 2.0 * delta
	)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if velocity.length() > max_speed:
		velocity = velocity.normalized() * max_speed

func _handle_glide(delta: float) -> void:
	if _is_grounding:
		return

	var sink := 1.2
	if glide_sink_curve != null:
		# Fast glides sink more steeply; the curve maps airspeed fraction -> sink.
		var speed_fraction: float = clampf(velocity.length() / maxf(max_speed, 0.001), 0.0, 1.0)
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
	_animate_wings()

func _animate_wings() -> void:
	bird_model.flap()

func _update_camera(delta: float) -> void:
	# Exponential smoothing of the camera target gives a gentle lag that feels weighty.
	var desired := global_position + camera_height_offset
	var blend: float = 1.0 - exp(-(camera_lag if not _is_grounding else camera_ground_lag) * delta)
	_camera_target = _camera_target.lerp(desired, blend)
	spring_arm.global_position = _camera_target

func _check_ground() -> void:
	if global_position.y <= min_altitude + 0.05:
		if not _is_grounding:
			_is_grounding = true
			velocity = Vector3.ZERO
			landed.emit()
	else:
		_is_grounding = false