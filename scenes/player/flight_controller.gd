class_name BirdPlayer
extends CharacterBody3D

## Player bird controller with FLYING and PERCHED states.
##
## Left/right input yaws the bird and it always flies along its facing direction,
## so turns swing the whole bird around instead of strafing it sideways; W/S pitch
## the nose up (climb) or down (dive/descend). Spacebar flaps climb and spend
## stamina, and level flight gently loses altitude unless pitched up or flapped.
## Gliding sinks along the species' sink curve, and the SpringArm camera eases in
## behind the new heading. The wing beat itself lives in bird_model.gd.
##
## PERCHED is entered automatically when the bird touches down gently on the
## terrain or the crane nest, or with E next to an elevated perch point (a
## landmark deck, the delta tower roof or the park sign crossbeam). Touchdown eases
## the feet flush onto the surface instead of snapping the body down, and an edge
## landing (a sandbar rim or the lip of a deck) is caught from a little further
## out. While perched the wings fold, W/S hop and walk slowly, A/D pivot, and Space
## takes off again. Perched resting regenerates stamina faster than flying, and
## perches a little faster still.

const FLAP_COOLDOWN := 0.12
## Seconds a spacebar flap keeps the wings beating hard (see bird_model.gd).
const CLIMB_EFFORT_SEC := 0.9
const STAMINA_PER_FLAP := 6.0
const STAMINA_REGEN_PER_SEC := 18.0
const DEFAULT_SPECIES_PATH := "res://data/birds/arctic_tern.tres"

## Collision layers used by the generated vista. Terrain is layer 1, the crane
## nest is layer 4, the park sign body is layer 8 and the delta tower body is
## layer 16. The ground probe uses terrain + nest only, so the tall landmark
## bodies never trigger an accidental auto-landing; the player snaps to those
## with E instead.
const LAYER_TERRAIN := 1
const LAYER_NEST := 4
const LAYER_PARK_SIGN := 8
const LAYER_DELTA_TOWER := 16
const GROUND_COLLISION_MASK := LAYER_TERRAIN | LAYER_NEST
const FULL_COLLISION_MASK := LAYER_TERRAIN | LAYER_NEST | LAYER_PARK_SIGN | LAYER_DELTA_TOWER

## Player collider radius, matching the SphereShape3D in bird_player.tscn.
const BIRD_RADIUS := 0.5
const GROUND_SNAP_OFFSET := 0.03
## How far below the bird the ground probe reaches, and how close the surface
## must be before a gentle touchdown counts as a landing.
const LANDING_PROBE_LENGTH := 24.0
const LANDING_MAX_HEIGHT := 2.5
const LANDING_MAX_FALL_SPEED := 8.0
const LANDING_MAX_SPEED := 18.0
## Extra landing reach granted where the ground falls away around the bird (a
## sandbar rim or the lip of a ledge), so an edge landing still catches instead of
## hovering a hand's width above the drop.
const LANDING_EDGE_TOLERANCE := 1.4
## Side probes, about a body length out, used to tell whether the surface around a
## landing drops away.
const EDGE_PROBE_OFFSETS := [
	Vector3(1.1, 0.0, 0.0),
	Vector3(-1.1, 0.0, 0.0),
	Vector3(0.0, 0.0, 1.1),
	Vector3(0.0, 0.0, -1.1),
]
## A side probe this much lower than the landing point marks it as an edge. A low
## sandbar's wet rim only falls about a hand's width per metre, so the threshold is
## deliberately shallow.
const EDGE_PROBE_DROP := 0.25
## Metres per second at which the perched body eases onto the surface it stands
## on, and the gap below which the feet count as flush.
const PERCH_SETTLE_SPEED := 6.0
const FOOT_FLUSH_EPSILON := 0.02
## How far above a surface the body still eases flush instead of falling. It
## covers the whole landing reach plus the edge bonus, so a touchdown settles
## smoothly and a hop only arcs on the way up.
const PERCH_SURFACE_TOLERANCE := LANDING_MAX_HEIGHT + LANDING_EDGE_TOLERANCE
## Extra fraction of a perch's prompt radius kept while its prompt is already up,
## so drifting along the boundary cannot flicker the label on and off.
const PERCH_PROMPT_HYSTERESIS := 0.12
## Rate at which a landing-flare nose pitch settles back to level after touchdown.
const PERCH_PITCH_SETTLE_RATE := 3.5
## Slow ground locomotion while perched.
@export_group("Ground")
@export var ground_walk_speed: float = 3.2
@export var ground_back_speed: float = 1.8
@export var ground_turn_speed: float = 1.2
@export var ground_accel: float = 8.0
@export var hop_impulse: float = 2.2
@export var hop_gravity: float = 14.0
@export var hop_interval: float = 0.45
## Distance in metres at which an elevated perch shows the E prompt.
@export var perch_prompt_radius: float = 18.0
## Stamina regeneration multipliers: terrain rest and elevated perch rest.
@export_group("Stamina")
@export var rest_stamina_multiplier: float = 1.6
@export var perch_stamina_multiplier: float = 2.6

enum FlightState { FLYING, APPROACHING_PERCH, PERCHED }

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var flight_audio: FlightAudio = $FlightAudio
@onready var bird_model: BirdModel = $BirdModel

@export_group("Airspeed")
## Hard cap on airspeed, in units/sec. The species' cruise speed sets the cruise value.
@export var max_speed: float = 18.0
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
## How much of the raw turn input feeds the bank, so the torso leans as a turn
## starts instead of waiting for the yaw rate to build.
@export var bank_input_lead: float = 0.35
## How fast the torso bank eases toward its target, per second.
@export var bank_response: float = 6.0

@export_group("Pitch Control")
## How fast the nose pitches toward the W/S input, in radians/sec^2.
## W/Up pitches up (climb), S/Down pitches down (dive/descend).
@export var pitch_accel: float = 7.0
## Maximum nose-up pitch when climbing, in radians.
@export var max_climb_pitch: float = 0.35
## Maximum nose-down pitch when diving or descending, in radians.
@export var max_dive_pitch: float = 0.55
## How strongly pitch converts airspeed into climb or dive, in units/sec.
@export var pitch_climb_scale: float = 1.0
## Downward drift applied to vertical speed each second while not flapping,
## so level flight gently loses altitude unless pitched up or flapped.
@export var gravity_trim: float = 1.5

@export_group("Stamina")
@export var max_stamina: float = 100.0

@export_group("Perch & Takeoff")
## When the active species is the Whooping Crane and a crane nest mound is
## present in the scene, the bird spawns perched on the nest with folded wings
## and only takes off when the player presses Flap (Space).
@export var perch_on_nest: bool = true
## Height above the nest mound where the bird perches.
@export var perch_height_offset: float = 1.1
## Upward impulse for the opening hop when taking off from a perch or the nest.
@export var takeoff_impulse: float = 9.0
## Seconds the takeoff transition eases forward speed from 0 up to cruise speed.
@export var takeoff_ramp_duration: float = 1.0
## Seconds the deeper, slower opening power flaps play for after leaving a perch.
@export var takeoff_wing_beat_time: float = 0.8
## Duration of the smooth swoop-to-perch ease-out transition, in seconds.
@export var perch_approach_time: float = 0.65
## How far above the perch surface the swoop finishes, so the body can ease the
## last centimetres down flush instead of dipping into the perch and bouncing.
@export var perch_settle_bounce: float = 0.10
## How long re-triggering a perch is locked after landing, in seconds.
@export var perch_lockout: float = 0.5
## Upward nose pitch (radians) used by the perch swoop flare.
@export var perch_flare_pitch: float = 0.20
## Fraction of the approach (0..1) where the flare starts easing in.
@export var perch_flare_start: float = 0.45
## Seconds before touchdown that the single braking flap fires.
@export var perch_braking_flap_time: float = 0.12
## How far above the terrain the chase camera must sit, and how far above the
## camera the downward clearance probe starts. The probe catches a camera target
## that a steep rim (e.g. the Karst Sinkhole Rim) has swallowed before the
## SpringArm can shorten around it.
const CAMERA_TERRAIN_MARGIN: float = 0.6
const CAMERA_TERRAIN_PROBE_HEIGHT: float = 128.0

@export_group("Camera")
## Higher values = slower, laggier camera follow.
@export var camera_lag: float = 6.0
## While above min_altitude the camera keeps its offset; near the ground it tightens.
@export var camera_ground_lag: float = 14.0
## How quickly the camera swings in behind the bird's new heading (higher = tighter).
@export var camera_turn_lag: float = 8.0
@export var camera_height_offset: Vector3 = Vector3(0.0, 1.6, 3.0)
## Base SpringArm length with no companions in the flock.
@export var camera_base_spring_length: float = 3.0
## Extra camera distance (m) added per joined companion bird so the V-formation
## stays in frame instead of clipping the bottom edges.
@export var camera_flock_distance_per_bird: float = 2.2
## Extra camera height (m) added per joined companion bird.
@export var camera_flock_height_per_bird: float = 0.7
## Base camera FOV, in degrees.
@export var camera_fov_base: float = 70.0
## Extra FOV degrees added as glide speed builds toward max_speed.
@export var camera_fov_speed_gain: float = 4.0

var stamina: float = 100.0

## Current flight state. FLYING is the old flight behavior; PERCHED folds the
## wings and switches to slow ground locomotion or a stable perch pose.
var state: FlightState = FlightState.FLYING
## Elevated perch the bird is snapped to, or null for terrain/nest auto-land.
var _perch: PerchPoint = null
## Perch the bird just took off from. Its prompt stays suppressed until the
## player leaves the perch's radius so the old "[E] Perch: ..." cannot reappear
## (or linger) immediately after a takeoff.
var _prompt_suppressed_perch: PerchPoint = null
## Perch currently advertised by the prompt, so its radius can stay slightly
## widened while the label is up instead of flickering on the boundary.
var _prompt_perch: PerchPoint = null
## Tween-driven approach state for the smooth swoop-to-perch transition.
var _approach_tween: Tween = null
var _approach_start: Vector3 = Vector3.ZERO
var _approach_target: Vector3 = Vector3.ZERO
var _approach_start_heading: float = 0.0
var _approach_target_heading: float = 0.0
## Elapsed time and total duration of the current perch swoop, driven by the
## position tween so the flare and braking flap stay in sync with touchdown.
var _approach_elapsed: float = 0.0
var _approach_duration: float = 0.0
## True once the single braking flap has fired for the current approach.
var _braking_flap_fired: bool = false
## Nose pitch currently driven by the perch flare.
var _flare_pitch: float = 0.0
## Locks out re-triggering a perch while the approach transition runs and briefly
## after touchdown, so the player cannot double-tap into another perch.
var _perch_approach_locked: bool = false

## Derived from the active species (see GameState.active_species).
var glide_sink_curve: Curve
var flap_impulse: float = 8.0
## Airspeed treated as a full-strength wind (speed ratio 1.0) by the flight audio.
var cruise_speed: float = 12.0

## Forward airspeed along the bird's heading, in units/sec.
var _airspeed: float = 0.0
## Current yaw rate in radians/sec; positive turns left.
var _yaw_rate: float = 0.0
## Authoritative heading in radians; the camera and ground movement use this.
var _heading: float = 0.0
var _camera_yaw: float = 0.0
var _flap_timer: float = 0.0
## 0..1 charge of recent flapping, drives the faster climbing wing beat.
var _climb_effort: float = 0.0
## Nose pitch in radians; positive pitches the bird up (climb).
var _pitch: float = 0.0
var _camera_target: Vector3 = Vector3.ZERO
## Flock auto-zoom state, eased so the camera drifts back/up as companions join.
var _flock_count: int = 0
var _flock_spring_length: float = 3.0
var _flock_height: float = 0.0
var _camera_fov: float = 70.0
## Ground probe results while perched.
var _ground_normal: Vector3 = Vector3.UP
var _ground_point: Vector3 = Vector3.ZERO
## Slow ground speed along the heading while perched on the terrain.
var _ground_speed: float = 0.0
## Vertical hop velocity and timer while perched on the terrain.
var _hop_velocity: Vector3 = Vector3.ZERO
var _hop_timer: float = 0.0
## Prevents an auto-land on the frame(s) right after a takeoff.
var _land_cooldown: float = 0.0
## Seconds left in the takeoff ramp, during which forward speed eases from 0 to cruise.
var _takeoff_time: float = 0.0
## Smoothed torso bank, in radians, fed to BirdModel each frame.
var _bank_angle: float = 0.0

## Last prompt state, so the HUD is only touched when it actually changes.
var perch_prompt_visible: bool = false
var perch_prompt_text: String = ""

signal stamina_changed(fraction: float)
signal landed
signal perched(perch_name: String)
signal took_off
signal flapped
signal perch_prompt_changed(visible: bool, text: String)

func _ready() -> void:
	var species := _load_active_species()
	_apply_species(species)
	bird_model.show_species(species)
	stamina = max_stamina
	_airspeed = cruise_speed
	_heading = rotation.y
	_camera_yaw = _heading
	_camera_target = global_position + Basis(Vector3.UP, _camera_yaw) * camera_height_offset
	spring_arm.global_position = _camera_target
	spring_arm.global_rotation = Vector3(0.0, _camera_yaw, 0.0)
	# The nest and landmark bodies live on their own layers; keep the bird able
	# to collide with them while flying, but use GROUND_COLLISION_MASK for probes.
	collision_mask = FULL_COLLISION_MASK
	# Let the chase arm shorten around terrain and landmark bodies so the camera
	# cannot end up inside a mesh; the ground clamp below covers the target and
	# the arm end when the arm ray starts inside a slope.
	spring_arm.collision_mask = FULL_COLLISION_MASK
	spring_arm.margin = CAMERA_TERRAIN_MARGIN
	var gs := _find_game_state()
	if gs != null and gs.has_signal("active_species_changed"):
		gs.active_species_changed.connect(_on_active_species_changed)
	if gs != null and gs.has_signal("flock_joined"):
		gs.flock_joined.connect(_on_flock_joined)
	_flock_count = GameState.flock_count

	_setup_perched_start(species)

## Perch points are data-only Node3D in this stopover, but a perch may be (or
## hold) an Area3D. Wire each one once so a body leaving a perch volume clears
## the "[E] Perch: ..." label instead of letting it linger. Re-checked on the
## per-frame prompt update so perches added after _ready are covered too.
var _watched_perch_areas: Dictionary = {}

func _ensure_perch_exit_connections() -> void:
	for perch in get_tree().get_nodes_in_group("perch_points"):
		_watch_perch_area(perch)

func _watch_perch_area(perch: Node) -> void:
	if perch == null or not is_instance_valid(perch):
		return
	if perch is Area3D:
		if _watched_perch_areas.has(perch):
			return
		_watched_perch_areas[perch] = true
		(perch as Area3D).body_exited.connect(_on_perch_area_exited.bind(perch))
		return
	for child in perch.get_children():
		_watch_perch_area(child)

## Clears the prompt when the bird leaves a perch volume, so the stale
## "[E] Perch: ..." cannot linger after the body exits the area. When the bird
## was standing on that perch, forget it too so it is not treated as current.
func _on_perch_area_exited(body: Node3D, perch: Node) -> void:
	if body != self:
		return
	if _perch == perch:
		_perch = null
	_prompt_perch = null
	_set_perch_prompt(false, "")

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

func _on_flock_joined(count: int) -> void:
	_flock_count = count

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
		max_stamina = species_data.max_flap_stamina + GameState.max_stamina_bonus
	if species_data.cruise_speed > 0.0:
		cruise_speed = species_data.cruise_speed
		max_speed = cruise_speed * 1.25

func _process(delta: float) -> void:
	_flap_timer = maxf(_flap_timer - delta, 0.0)
	_climb_effort = maxf(_climb_effort - delta / CLIMB_EFFORT_SEC, 0.0)
	_land_cooldown = maxf(_land_cooldown - delta, 0.0)
	_takeoff_time = maxf(_takeoff_time - delta, 0.0)
	_hop_timer = maxf(_hop_timer - delta, 0.0)

	# Space/Flap takes off from a perch, or aborts an in-progress perch approach.
	if Input.is_action_just_pressed("flap") and state == FlightState.PERCHED:
		_try_takeoff()
	elif Input.is_action_just_pressed("flap") and state == FlightState.APPROACHING_PERCH:
		_cancel_approach_and_takeoff()
	elif Input.is_action_just_pressed("flap") and _flap_timer <= 0.0:
		_flap()

	# E swoops onto the nearest elevated perch with a smooth approach transition.
	if Input.is_action_just_pressed("perch"):
		var perch := _find_near_perch()
		if perch != null and perch != _perch and _land_cooldown <= 0.0:
			_approach_perch(perch)

	_handle_stamina(delta)
	if state == FlightState.APPROACHING_PERCH:
		# The tween drives position; _update_approach drives the flare, the
		# braking flap and the heading so the swoop reads like a real landing.
		_update_approach(delta)
	elif state == FlightState.PERCHED:
		_update_perched(delta)
	else:
		_update_flying(delta)
	_update_visuals(delta)
	_update_camera(delta)
	_update_perch_prompt()

func _physics_process(_delta: float) -> void:
	flight_audio.set_speed_ratio(clampf(velocity.length() / maxf(cruise_speed, 0.01), 0.0, 1.0))

func _update_flying(delta: float) -> void:
	_handle_turning(delta)
	_handle_pitch(delta)
	_handle_airspeed(delta)
	_handle_glide(delta)
	var fall_speed := velocity.y
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	_check_ground(fall_speed, horizontal_speed)

func _handle_turning(delta: float) -> void:
	var turn_input := Input.get_axis("move_left", "move_right")
	# Positive yaw swings the -Z forward axis toward -X, so the axis is inverted to
	# keep the right arrow turning the bird to the right on screen.
	_yaw_rate = move_toward(_yaw_rate, -turn_input * turn_speed, turn_accel * delta)
	_heading = wrapf(_heading + _yaw_rate * delta, -PI, PI)
	rotation.y = _heading

func _handle_airspeed(delta: float) -> void:
	if state == FlightState.PERCHED:
		_airspeed = 0.0
		return

	if _takeoff_time > 0.0:
		# Leaving a perch: ease forward speed up from a standstill instead of
		# snapping straight to cruise, so the takeoff reads as a real launch.
		var progress := 1.0 - _takeoff_time / maxf(takeoff_ramp_duration, 0.001)
		# Ease-out cubic: launch snappy, settle gently into cruise.
		var eased := 1.0 - pow(1.0 - progress, 3.0)
		_airspeed = cruise_speed * eased
	else:
		# Airspeed cruises on its own. A dive trades altitude for speed and a climb
		# bleeds speed back into altitude, so the nose attitude nudges the target.
		var target_speed := cruise_speed + -sin(rotation.x) * _airspeed * 0.5
		var clamped := clampf(target_speed, cruise_speed * 0.5, max_speed)
		_airspeed = move_toward(_airspeed, clamped, airspeed_accel * delta)

	# The bird always flies where it points: no sideways (X) strafing.
	var forward := _forward_from_heading(_heading)
	velocity.x = forward.x * _airspeed
	velocity.z = forward.z * _airspeed

func _handle_glide(delta: float) -> void:
	if state == FlightState.PERCHED:
		return

	# Species glide sink: gentle descent when flying level with no power.
	var sink := 1.2
	if glide_sink_curve != null:
		# Fast glides sink more steeply; the curve maps airspeed fraction -> sink.
		var speed_fraction: float = clampf(_airspeed / maxf(cruise_speed, 0.001), 0.0, 1.0)
		sink = glide_sink_curve.sample(speed_fraction) * glide_sink_multiplier

	# Nose-up converts airspeed into a climb; nose-down into a dive/descent.
	var attitude_vertical := sin(_pitch) * _airspeed * pitch_climb_scale
	# Gentle gravity pull when not flapping: level flight slowly loses altitude.
	# The takeoff hop is exempt so the opening power flaps carry it clear of the perch.
	var gravity_pull := 0.0
	if _flap_timer <= 0.0 and _takeoff_time <= 0.0:
		gravity_pull = -gravity_trim

	var target_vertical := attitude_vertical - sink + gravity_pull
	velocity.y = move_toward(velocity.y, target_vertical, delta * 12.0)

## Pitches the nose up (W/Up) to climb or down (S/Down) to dive/descend.
func _handle_pitch(delta: float) -> void:
	if state == FlightState.PERCHED:
		rotation.x = 0.0
		_pitch = 0.0
		return

	var pitch_input := Input.get_axis("move_back", "move_forward")
	var target_pitch: float
	if pitch_input > 0.0:
		target_pitch = pitch_input * max_climb_pitch
	elif pitch_input < 0.0:
		target_pitch = pitch_input * max_dive_pitch
	else:
		target_pitch = 0.0

	_pitch = move_toward(_pitch, target_pitch, pitch_accel * delta)
	rotation.x = _pitch

## Wood Buffalo starting flow: parks the Whooping Crane on its nest mound with
## folded wings so it only takes off when the player presses Flap (Space).
func _setup_perched_start(species: BirdSpecies) -> void:
	if not perch_on_nest or species == null or species.species_name != "Whooping Crane":
		return
	var nest := _find_nest_mound()
	if nest == null:
		return
	# Drop onto the nest rim so the bird starts at the same height it would
	# reach by auto-landing instead of floating at an arbitrary offset.
	var origin := nest.global_position + Vector3.UP * 4.0
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin - Vector3.UP * 8.0, GROUND_COLLISION_MASK, [self]
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	state = FlightState.PERCHED
	_perch = null
	_ground_normal = hit.normal.normalized()
	_ground_point = hit.position
	_heading = nest.rotation.y
	rotation.y = _heading
	velocity = Vector3.ZERO
	_airspeed = 0.0
	_yaw_rate = 0.0
	_flap_timer = 0.0
	_climb_effort = 0.0
	_hop_velocity = Vector3.ZERO
	_hop_timer = 0.0
	_land_cooldown = 0.0
	_takeoff_time = 0.0
	global_position = hit.position + _ground_normal * (BIRD_RADIUS + GROUND_SNAP_OFFSET)
	_align_to_ground()
	bird_model.set_flight_state(0.0, 0.0, 0.0, true)
	_camera_yaw = _heading
	_camera_target = global_position + Basis(Vector3.UP, _camera_yaw) * camera_height_offset
	spring_arm.global_position = _camera_target
	spring_arm.global_rotation = Vector3(0.0, _camera_yaw, 0.0)

## Finds the crane nest mound placed by WoodBuffaloVista, if it is in the tree.
func _find_nest_mound() -> Node3D:
	var node := get_node_or_null("../CraneNestMound")
	if node != null:
		return node as Node3D
	var tree := get_tree()
	if tree != null:
		return tree.root.find_child("CraneNestMound", true, false) as Node3D
	return null

func _handle_stamina(delta: float) -> void:
	if state == FlightState.PERCHED:
		# Resting regenerates noticeably faster; elevated perches a bit faster.
		var multiplier := rest_stamina_multiplier
		if _perch != null:
			multiplier = maxf(perch_stamina_multiplier, _perch.stamina_regen_multiplier)
		stamina = minf(max_stamina, stamina + STAMINA_REGEN_PER_SEC * multiplier * delta)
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
	flapped.emit()
	_flap_timer = FLAP_COOLDOWN
	flight_audio.play_flap()
	if stamina <= 0.0:
		return
	stamina = maxf(0.0, stamina - STAMINA_PER_FLAP)
	velocity.y += flap_impulse
	_climb_effort = 1.0
	_animate_wings()

func _try_takeoff() -> void:
	if stamina <= 0.0:
		flight_audio.play_flap()
		return
	stamina = maxf(0.0, stamina - STAMINA_PER_FLAP * 1.5)
	_yaw_rate = 0.0
	# Leaving a perch must clear its prompt at once and suppress it until the
	# player is out of range, otherwise the label snaps back on the first frame
	# after takeoff and lingers mid-flight.
	_prompt_suppressed_perch = _perch
	_perch = null
	_hide_perch_prompt()
	state = FlightState.FLYING
	_begin_takeoff()

## Starts the grounded takeoff transition: a quick upward hop, the deeper and
## slower opening power flaps on BirdModel, and a forward speed ramp that eases
## from 0 up to cruise before normal flight takes over.
func _begin_takeoff() -> void:
	_takeoff_time = maxf(takeoff_ramp_duration, 0.01)
	_airspeed = 0.0
	_flap_timer = 0.0
	_climb_effort = 0.0
	_ground_speed = 0.0
	velocity = Vector3.ZERO
	velocity.y = takeoff_impulse
	# Hold off auto-landing until the ramp has carried the bird clear of the perch.
	_land_cooldown = maxf(takeoff_ramp_duration, takeoff_wing_beat_time) + 0.1
	bird_model.play_takeoff(takeoff_wing_beat_time)
	flight_audio.play_flap()
	took_off.emit()

func _animate_wings() -> void:
	bird_model.flap()

func _update_visuals(delta: float) -> void:
	# Torso bank: mostly proportional to the yaw rate, with a little raw turn
	# input up front so the bird leans as the turn starts. Eased back to level.
	var target_bank := 0.0
	if state != FlightState.PERCHED and turn_speed > 0.001:
		var rate_ratio := clampf(_yaw_rate / turn_speed, -1.0, 1.0)
		var input_ratio := -clampf(Input.get_axis("move_left", "move_right"), -1.0, 1.0)
		var lead := clampf(bank_input_lead, 0.0, 1.0)
		target_bank = max_bank_angle * clampf(rate_ratio * (1.0 - lead) + input_ratio * lead, -1.0, 1.0)
	_bank_angle = lerpf(_bank_angle, target_bank, 1.0 - exp(-maxf(bank_response, 0.0) * delta))
	bird_model.set_bank(_bank_angle)
	# Folded wings only once perched: during the swoop the bird stays extended
	# and glides in, then folds on touchdown. The grounded flag drives the folded
	# wing target (sweep back + drop down the flanks) on BirdModel.
	var perched := state == FlightState.PERCHED
	bird_model.set_flight_state(
		velocity.y, _airspeed / maxf(cruise_speed, 0.001), _climb_effort, perched
	)

func _update_camera(delta: float) -> void:
	# Exponential smoothing of the camera target gives a gentle lag that feels weighty.
	_camera_yaw = lerp_angle(_camera_yaw, _heading, 1.0 - exp(-camera_turn_lag * delta))

	# Flock auto-zoom: smoothly ease the camera back and slightly higher as
	# companions join, so the whole V-formation stays in frame.
	var flock_count := GameState.flock_count
	var target_spring_length := camera_base_spring_length + flock_count * camera_flock_distance_per_bird
	var target_flock_height := flock_count * camera_flock_height_per_bird
	var flock_blend := 1.0 - exp(-camera_lag * delta)
	_flock_spring_length = lerp(_flock_spring_length, target_spring_length, flock_blend)
	_flock_height = lerp(_flock_height, target_flock_height, flock_blend)

	var offset := Basis(Vector3.UP, _camera_yaw) * Vector3(0.0, camera_height_offset.y + _flock_height, camera_height_offset.z)
	var blend: float = 1.0 - exp(-(camera_lag if state == FlightState.FLYING else camera_ground_lag) * delta)
	_camera_target = _camera_target.lerp(global_position + offset, blend)
	spring_arm.spring_length = _flock_spring_length
	spring_arm.global_position = _camera_target
	spring_arm.global_rotation = Vector3(0.0, _camera_yaw, 0.0)
	# Smoothly widen FOV as glide speed builds.
	var speed_ratio := clampf(_airspeed / maxf(max_speed, 0.01), 0.0, 1.0)
	var target_fov := camera_fov_base + camera_fov_speed_gain * speed_ratio
	_camera_fov = lerpf(_camera_fov, target_fov, 1.0 - exp(-camera_lag * delta))
	var camera := spring_arm.get_node_or_null("Camera3D") as Camera3D
	if camera != null:
		camera.fov = _camera_fov
	_apply_camera_ground_clearance()

## Raises the camera rig until its origin and the camera itself clear the
## terrain/nest surface. A steep rim can put the follow target (or the arm end)
## inside the mesh; lifting the rig keeps the lens above the terrain instead of
## showing the underside of the map. The target keeps the raise so the rig
## does not sit in the slope while the smoothing catches up.
func _apply_camera_ground_clearance() -> void:
	var raise := _terrain_clearance_offset(spring_arm.global_position)
	var camera := spring_arm.get_node_or_null("Camera3D") as Camera3D
	if camera != null:
		raise = maxf(raise, _terrain_clearance_offset(camera.global_position))
	if raise <= 0.0:
		return
	spring_arm.global_position.y += raise
	_camera_target.y = maxf(_camera_target.y, spring_arm.global_position.y)

## Returns how far the probe position must rise to sit above the terrain/nest surface,
## or 0.0 when it is already clear. The probe runs from well above to well below
## the position and uses the first surface hit: if that surface is above the
## position, the position is inside (or under) the mesh and needs lifting.
func _terrain_clearance_offset(probe_pos: Vector3) -> float:
	var origin := probe_pos + Vector3.UP * CAMERA_TERRAIN_PROBE_HEIGHT
	var end := probe_pos - Vector3.UP * CAMERA_TERRAIN_PROBE_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(origin, end, GROUND_COLLISION_MASK, [self])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 0.0
	var surface_y: float = hit.position.y
	if surface_y <= probe_pos.y:
		return 0.0
	return surface_y + CAMERA_TERRAIN_MARGIN - probe_pos.y

## Probes the terrain/nest layers below the bird. Tall landmark bodies are
## excluded so flying next to a tower/sign never counts as landing on them.
func _probe_ground() -> Dictionary:
	var origin := global_position + Vector3.UP * 0.05
	var end := global_position - Vector3.UP * LANDING_PROBE_LENGTH
	var query := PhysicsRayQueryParameters3D.create(origin, end, GROUND_COLLISION_MASK, [self])
	return get_world_3d().direct_space_state.intersect_ray(query)

func _check_ground(pre_fall_speed: float, pre_horizontal_speed: float) -> void:
	if state != FlightState.FLYING or _land_cooldown > 0.0:
		return
	var ground := _probe_ground()
	if ground.is_empty():
		return
	var normal: Vector3 = ground.normal
	# Only land on surfaces the bird can stand on flat-ish; slopes keep it flying.
	if normal.y < 0.7:
		return
	if not _within_landing_reach(ground.position):
		return
	if pre_fall_speed < -LANDING_MAX_FALL_SPEED:
		return
	if pre_horizontal_speed > LANDING_MAX_SPEED:
		return
	_land_on_surface(ground.position, normal, null)

## True when the surface below is close enough to snap onto. The reach grows by
## LANDING_EDGE_TOLERANCE where the ground drops away around the bird, so a landing
## on a sandbar rim or a ledge catches instead of hovering over the edge.
func _within_landing_reach(surface_point: Vector3) -> bool:
	var gap := global_position.distance_to(surface_point)
	if gap <= LANDING_MAX_HEIGHT:
		return true
	if gap > LANDING_MAX_HEIGHT + LANDING_EDGE_TOLERANCE:
		return false
	return _surface_drops_away(surface_point)

## True when the ground around `surface_point` falls away, which marks the point as
## an edge rather than open ground.
func _surface_drops_away(surface_point: Vector3) -> bool:
	for offset: Vector3 in EDGE_PROBE_OFFSETS:
		var origin := surface_point + offset + Vector3.UP * 2.0
		var end := surface_point + offset - Vector3.UP * LANDING_PROBE_LENGTH
		var query := PhysicsRayQueryParameters3D.create(origin, end, GROUND_COLLISION_MASK, [self])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return true
		if hit.position.y < surface_point.y - EDGE_PROBE_DROP:
			return true
	return false

func _land_on_surface(surface_point: Vector3, normal: Vector3, perch: PerchPoint) -> void:
	state = FlightState.PERCHED
	_perch = perch
	# A landing resolves any suppressed takeoff perch; the prompt rules below
	# decide whether a different perch should be advertised.
	_prompt_suppressed_perch = null
	_ground_normal = normal.normalized()
	_ground_point = surface_point
	_heading = rotation.y
	velocity = Vector3.ZERO
	_airspeed = 0.0
	_yaw_rate = 0.0
	_flap_timer = 0.0
	_climb_effort = 0.0
	_hop_velocity = Vector3.ZERO
	_hop_timer = 0.0
	# Drop any leftover walk speed so the bird settles where it touched down
	# instead of sliding on for a few frames.
	_ground_speed = 0.0
	_land_cooldown = 0.0
	_takeoff_time = 0.0
	# The feet ease onto the surface in _update_perched; teleporting the body here
	# would pop it down the last stretch of the descent.
	_align_to_ground()
	bird_model.set_flight_state(0.0, 0.0, 0.0, true)
	if perch == null:
		landed.emit()
	else:
		perched.emit(perch.display_name)

func _approach_perch(perch: PerchPoint) -> void:
	if _perch_approach_locked or state != FlightState.FLYING:
		return
	if _approach_tween != null:
		_approach_tween.kill()
		_approach_tween = null
	state = FlightState.APPROACHING_PERCH
	_perch = perch
	_ground_normal = Vector3.UP
	_ground_point = perch.global_position
	_approach_start = global_position
	_approach_target = perch.global_position + Vector3.UP * (BIRD_RADIUS + GROUND_SNAP_OFFSET)
	_approach_start_heading = rotation.y
	_approach_target_heading = perch.global_rotation.y
	_flap_timer = 0.0
	_climb_effort = 0.0
	_airspeed = cruise_speed
	velocity = Vector3.ZERO
	_yaw_rate = 0.0
	_takeoff_time = 0.0
	# Keep the wings extended through the swoop and glide in; they fold flat on
	# touchdown. The flare and braking flap are driven by _update_approach.
	_approach_elapsed = 0.0
	_approach_duration = maxf(perch_approach_time, 0.01)
	_braking_flap_fired = false
	_flare_pitch = 0.0
	_pitch = 0.0
	rotation.x = 0.0
	bird_model.set_flight_state(velocity.y, _airspeed / maxf(cruise_speed, 0.001), _climb_effort, false)
	var tween := get_tree().create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	# The swoop finishes a hand's width above the deck so the body can ease the last
	# centimetres down flush instead of arriving on an asymptotic tail.
	tween.tween_property(
		self, "global_position", _approach_target + Vector3.UP * perch_settle_bounce, perch_approach_time
	)
	tween.tween_callback(_on_approach_finished)
	_approach_tween = tween

## Drives the final perch swoop: eases the heading, applies the upward nose
## flare, keeps the bird gliding visually, and fires one braking flap right
## before touchdown. The position tween still owns the movement.
func _update_approach(delta: float) -> void:
	_approach_elapsed = minf(_approach_elapsed + delta, _approach_duration)
	var progress := _approach_elapsed / maxf(_approach_duration, 0.001)

	_heading = lerp_angle(_heading, _approach_target_heading, 1.0 - exp(-8.0 * delta))
	rotation.y = _heading

	# Gentle upward flare: ease in partway through the swoop and hold the nose
	# up through the last stretch so the bird arrives slow and controlled.
	var flare_start := clampf(perch_flare_start, 0.0, 0.9)
	var flare := 0.0
	if progress >= flare_start:
		var local := clampf(
			(progress - flare_start) / maxf(0.001, 1.0 - flare_start), 0.0, 1.0
		)
		flare = local * local * (3.0 - 2.0 * local)
	_flare_pitch = perch_flare_pitch * flare
	_pitch = _flare_pitch
	rotation.x = _pitch

	# Keep airspeed/glide running so the swoop looks and sounds like flight;
	# the position tween still drives the descent.
	_handle_airspeed(delta)
	_handle_glide(delta)

	# One soft braking flap in the final moments before touchdown.
	var flap_delay := clampf(
		minf(perch_braking_flap_time, _approach_duration * 0.5), 0.0, _approach_duration
	)
	if not _braking_flap_fired and _approach_duration - _approach_elapsed <= flap_delay:
		_fire_braking_flap()

## Fires the single soft braking flap allowed per perch approach. The visual
## burst comes from BirdModel; no full spacebar impulse is added because the
## swoop tween already controls the descent.
func _fire_braking_flap() -> void:
	_braking_flap_fired = true
	_flap_timer = FLAP_COOLDOWN
	bird_model.flap()
	flight_audio.play_flap()

func _on_approach_finished() -> void:
	_approach_tween = null
	_approach_elapsed = _approach_duration
	if not _braking_flap_fired:
		_fire_braking_flap()
	state = FlightState.PERCHED
	_heading = _approach_target_heading
	rotation.y = _heading
	# Hold the flare for a frame, then let _update_perched ease it back to
	# level while the wings fold and the body settles.
	_pitch = _flare_pitch
	rotation.x = _pitch
	global_transform.basis = Basis(Vector3.UP, _heading) * Basis(Vector3.RIGHT, _pitch)
	velocity = Vector3.ZERO
	_airspeed = 0.0
	_yaw_rate = 0.0
	_flap_timer = 0.0
	_climb_effort = 0.0
	_hop_velocity = Vector3.ZERO
	_hop_timer = 0.0
	_ground_speed = 0.0
	_land_cooldown = perch_lockout
	_takeoff_time = 0.0
	# Arrive a hand's width high and let _update_perch_perch ease the feet down
	# flush, so the crane settles onto the deck instead of dipping into it and
	# bouncing back out.
	global_position = _approach_target + Vector3.UP * perch_settle_bounce
	_ground_point = _approach_target
	_approach_duration = 0.0
	_approach_elapsed = 0.0
	bird_model.set_flight_state(0.0, 0.0, 0.0, true)
	perched.emit(_perch.display_name)

## Aborts an in-progress perch approach and takes off cleanly so Space/Flap
## stays responsive while the bird is swooping toward a perch.
func _cancel_approach_and_takeoff() -> void:
	if _approach_tween != null:
		_approach_tween.kill()
		_approach_tween = null
	_approach_elapsed = 0.0
	_approach_duration = 0.0
	_braking_flap_fired = false
	_flare_pitch = 0.0
	_pitch = 0.0
	rotation.x = 0.0
	state = FlightState.FLYING
	# The aborted approach target is not a perch the bird is standing on, but
	# its prompt should not reappear while the bird launches away from it.
	_prompt_suppressed_perch = _perch
	_perch = null
	_hide_perch_prompt()
	_begin_takeoff()

## True while the bird is settled on a perch or the terrain; companions use
## this (or the raw state) to switch from trailing to perched behavior.
func is_perched() -> bool:
	return state == FlightState.PERCHED

func _update_perched(delta: float) -> void:
	# Settle any landing-flare nose pitch back to level while folded.
	_pitch = move_toward(_pitch, 0.0, PERCH_PITCH_SETTLE_RATE * delta)
	if _perch != null and is_instance_valid(_perch):
		_update_perch_perch(delta)
	else:
		_perch = null
		_update_ground_perched(delta)

## Perch pose: hold the bird flush on the perch surface and let the player pivot.
func _update_perch_perch(delta: float) -> void:
	var turn_input := Input.get_axis("move_left", "move_right")
	if absf(turn_input) > 0.001:
		_heading = wrapf(_heading - turn_input * ground_turn_speed * delta, -PI, PI)
		rotation.y = _heading
	_yaw_rate = 0.0
	velocity = Vector3.ZERO
	_hop_velocity = Vector3.ZERO
	_ground_normal = Vector3.UP
	_ground_point = _perch.global_position
	_settle_feet(_ground_point, _ground_normal, delta)
	global_transform.basis = Basis(Vector3.UP, _heading) * Basis(Vector3.RIGHT, _pitch)

## Terrain/nest perch: slow hops and walking with the directional keys.
func _update_ground_perched(delta: float) -> void:
	var turn_input := Input.get_axis("move_left", "move_right")
	if absf(turn_input) > 0.001:
		_heading = wrapf(_heading - turn_input * ground_turn_speed * delta, -PI, PI)

	var forward_input := Input.get_axis("move_back", "move_forward")
	var target_speed := ground_walk_speed * forward_input
	if forward_input < 0.0:
		target_speed = -ground_back_speed * (-forward_input)
	_ground_speed = move_toward(_ground_speed, target_speed, ground_accel * delta)

	# A short hop every hop_interval while moving makes the ground feel alive
	# without turning the perch into a sprint.
	if absf(_ground_speed) > 0.1 and _hop_timer <= 0.0:
		_hop_velocity.y = hop_impulse
		_hop_timer = hop_interval

	var forward := _forward_from_heading(_heading)
	global_position.x += forward.x * _ground_speed * delta
	global_position.z += forward.z * _ground_speed * delta

	var ground := _probe_ground()
	if not ground.is_empty():
		var normal: Vector3 = ground.normal
		if normal.y > 0.7:
			_ground_normal = normal.normalized()
			_ground_point = ground.position
			_track_surface(ground.position, delta)

	velocity = Vector3(forward.x * _ground_speed, _hop_velocity.y, forward.z * _ground_speed)
	_align_to_ground()

## Keeps the feet on the terrain while walking: hops arc and fall normally, and
## everything else eases flush so a slope or a landing frame never pops the body.
func _track_surface(surface_point: Vector3, delta: float) -> void:
	var target_y := surface_point.y + _ground_normal.y * (BIRD_RADIUS + GROUND_SNAP_OFFSET)
	if _hop_velocity.y <= 0.0 and global_position.y - target_y <= PERCH_SURFACE_TOLERANCE:
		_settle_feet(surface_point, _ground_normal, delta)
		_hop_velocity.y = 0.0
		return
	_hop_velocity.y -= hop_gravity * delta
	global_position.y += _hop_velocity.y * delta
	if global_position.y <= target_y:
		global_position.y = target_y
		_hop_velocity.y = 0.0

## Eases the body onto a surface so the feet end flush: the gap closes at
## PERCH_SETTLE_SPEED, so a landing never pops and the last centimetres of a perch
## swoop never hang above the deck.
func _settle_feet(surface_point: Vector3, normal: Vector3, delta: float) -> void:
	var target_y := surface_point.y + normal.y * (BIRD_RADIUS + GROUND_SNAP_OFFSET)
	if absf(global_position.y - target_y) <= FOOT_FLUSH_EPSILON:
		global_position.y = target_y
		return
	global_position.y = move_toward(global_position.y, target_y, PERCH_SETTLE_SPEED * delta)

## Rebuild the bird basis from the heading and the current ground normal so it
## sits flat on the surface while keeping its facing direction.
func _align_to_ground() -> void:
	var forward := _forward_from_heading(_heading)
	var up := _ground_normal.normalized()
	if up.y < 0.1:
		up = Vector3.UP
	global_transform.basis = Basis.looking_at(forward, up) * Basis(Vector3.RIGHT, _pitch)

func _forward_from_heading(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

## Nearest perch inside its prompt radius, ignoring `excluded`. The perch whose
## prompt is already showing keeps a slightly wider radius, so the label does not
## flicker while the bird hovers on the boundary.
func _find_near_perch(excluded: PerchPoint = null, current: PerchPoint = null) -> PerchPoint:
	var best: PerchPoint = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group("perch_points"):
		var perch := node as PerchPoint
		if perch == null or not is_instance_valid(perch) or perch == excluded:
			continue
		var distance := global_position.distance_to(perch.global_position)
		var radius := _perch_radius(perch)
		if perch == current:
			radius *= 1.0 + PERCH_PROMPT_HYSTERESIS
		if distance <= radius and distance < best_distance:
			best = perch
			best_distance = distance
	return best

func _perch_radius(perch: PerchPoint) -> float:
	return perch.prompt_radius if perch.prompt_radius > 0.0 else perch_prompt_radius

func _set_perch_prompt(show_prompt: bool, text: String) -> void:
	if show_prompt != perch_prompt_visible or text != perch_prompt_text:
		perch_prompt_visible = show_prompt
		perch_prompt_text = text
		perch_prompt_changed.emit(show_prompt, text)

## Hides the "[E] Perch" label and forgets which perch it advertised, without
## touching the takeoff suppression anchor (the caller sets that so the label
## cannot snap back on the first frame after launch).
func _hide_perch_prompt() -> void:
	_prompt_perch = null
	_set_perch_prompt(false, "")

func _update_perch_prompt() -> void:
	# Wire any Area3D perch volumes that appeared after _ready, then clear the
	# takeoff suppression once the player is outside the perch they
	# left, so a later return can advertise it again. The radius matches the
	# prompt's own hysteresis, so the label cannot come back on the frame the
	# suppression lifts.
	_ensure_perch_exit_connections()
	if _prompt_suppressed_perch != null:
		if not is_instance_valid(_prompt_suppressed_perch):
			_prompt_suppressed_perch = null
		else:
			var suppressed_radius := (
				_perch_radius(_prompt_suppressed_perch) * (1.0 + PERCH_PROMPT_HYSTERESIS)
			)
			if global_position.distance_to(_prompt_suppressed_perch.global_position) > suppressed_radius:
				_prompt_suppressed_perch = null

	# While taking off, the perch just left is excluded so its prompt cannot
	# snap back on the first frame after E/Space; a different nearby perch is
	# still advertised. Distance is re-checked every frame, so leaving a perch's
	# radius clears the label immediately.
	var perch := _find_near_perch(_prompt_suppressed_perch, _prompt_perch)
	# The swoop is a committed move and the perch under the bird is already its own:
	# neither advertises a prompt, so the label cannot hang over the landing.
	var show_prompt := (
		perch != null
		and state != FlightState.APPROACHING_PERCH
		and perch != _perch
	)
	_prompt_perch = perch if show_prompt else null
	var text := ""
	if show_prompt:
		text = "[E] Perch: %s" % perch.display_name
	_set_perch_prompt(show_prompt, text)
