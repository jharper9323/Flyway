class_name BirdModel
extends Node3D

## Shows the low-poly GLB that belongs to the active bird species and animates it.
## The model is oriented so its beak points along -Z (the player's forward axis),
## uniformly scaled so its wingspan matches BirdSpecies.model_world_span, and
## re-centred on the player's collider. When no model can be loaded the greybox
## placeholder stays visible, so the player is never left without a mesh.
##
## The GLBs have no armature: every wing is a separate Wing* mesh node, so the
## wings are found by name inside the instantiated model and pivoted around their
## own origin (the shoulder). They beat on a continuous sine cycle that speeds up
## while climbing and flattens into a glide while sinking, and the whole body
## banks into turns. A model without wing nodes falls back to a gentle body bob.

## Model used when a species has no model_path or its model fails to load.
const FALLBACK_MODEL_PATH := "res://assets/models/arctic_tern.glb"
## Span used when a species does not define one.
const DEFAULT_WORLD_SPAN := 2.4
## Cruise beat used when a species does not define one, in beats/sec.
const DEFAULT_FLAP_HZ := 2.2
## Node-name hints for the head parts that the perched head-bob pivots.
const HEAD_PART_HINTS: Array[String] = ["head", "beak", "crown", "cap", "throat", "neck"]

## Spacebar flap burst, layered on top of the cruise beat.
const FLAP_DURATION := 0.4
const FLAP_AMPLITUDE := 0.45
const FLAP_RATE := 34.0

## Folded perch pose, in radians. The wings sweep back along the body and drop
## down the flanks, mirrored per side, so they rest against the torso instead
## of splaying out horizontally like planks. The yaw is negated per side so
## both wings sweep toward the tail, and the roll is negated per side so both
## tips drop. The wing pivots sit at the body centre, so the fold needs the
## combined yaw+roll rather than a single pitch.
@export_group("Perch")
@export var folded_wing_sweep: float = 0.55
@export var folded_wing_drop: float = 0.25
## Subtle breathing bob height (world units) applied to the body while perched.
@export var perch_bob_height: float = 0.03
## Speed of the perched breathing bob, in radians/sec.
@export var perch_bob_speed: float = 2.0
## Slight nose-up body pitch while perched, in radians (body angled upright).
@export var perch_body_pitch: float = 0.08
## Slow side-to-side torso sway layered on the breathing bob while perched, in radians.
@export var perch_body_sway: float = 0.02

@export_group("Perched Idle")
## Seconds between gentle head-bobs while resting; randomised in this range.
@export var idle_bob_interval_min: float = 3.5
@export var idle_bob_interval_max: float = 7.0
## Length of one head-bob pulse, in seconds.
@export var idle_bob_duration: float = 0.8
## Peak head nod, in radians, at the middle of a head-bob pulse.
@export var idle_head_nod: float = 0.2
## Peak head tilt, in radians, at the middle of a head-bob pulse.
@export var idle_head_tilt: float = 0.12

@export_group("Takeoff")
## Beat rate of the deeper, slower opening power flaps after leaving a perch.
@export var takeoff_flap_hz: float = 1.5
## Wing-arc width multiplier for those opening flaps, relative to cruise.
@export var takeoff_arc_scale: float = 1.7

@export_group("Glide Sway")
## Peak wingtip sway while gliding with no flap effort, in radians.
@export var glide_sway_angle: float = 0.05
## Sway rate, in radians/sec; kept slow so the wings breathe rather than flap.
@export var glide_sway_speed: float = 1.6
## Phase offset between the two wings so the tips sway out of step.
@export var glide_sway_side_phase: float = 0.9

@export_group("Wing Beat")
## Wing beats per second during level cruise. A species flap_hz overrides this.
@export var cruise_flap_hz: float = DEFAULT_FLAP_HZ
## Peak wing angle during level cruise, in radians.
@export var cruise_flap_angle: float = 0.32
## Extra beat rate while climbing, as a fraction of cruise_flap_hz.
@export var climb_rate_boost: float = 0.45
## Extra wing angle while climbing, as a fraction of cruise_flap_angle.
@export var climb_angle_boost: float = 0.5
## Extra beat while flying faster than cruise, per unit of airspeed fraction.
@export var speed_flap_boost: float = 0.35
## How quickly the beat eases between cruise, climb and glide.
@export var flap_response: float = 4.0
## Vertical speed (units/sec) above which the bird is riding lift rather than
## flying level; with no flap effort its wings then hold a flat glide.
@export var climb_threshold: float = 0.5
## Sink rate (units/sec) that counts as a dive and holds the wings flat.
@export var glide_threshold: float = -1.0

@export_group("Bank")
## How quickly the bank tilt eases toward its target (higher = snappier).
@export var bank_response: float = 5.0

@export_group("Fallback")
## Whole-body bob angle, in radians, used when no wing nodes are found.
@export var bob_angle: float = 0.06
## Whole-body rise and fall, in units, used when no wing nodes are found.
@export var bob_offset: float = 0.05

## Greybox mesh shown until a model loads, and again if loading fails.
@export var placeholder_path: NodePath = ^"../PlaceholderModel"

var _model: Node3D = null
var _placeholder: Node3D = null
var _wing_nodes: Array[Node3D] = []
var _wing_rest: Array[Vector3] = []
var _wing_rest_basis: Array[Basis] = []
## -1 for left wings, +1 for right wings, so a single angle flaps them mirrored.
var _wing_sides: Array[float] = []

var _flap_time: float = FLAP_DURATION
var _flap_phase: float = 0.0
## 0..1 blend between the flying wing pose and the perched fold. Eased so the
## wings sweep back and drop without snapping on landing or takeoff.
var _fold_blend: float = 0.0
## 0 = flat glide, 1 = cruise beat, above 1 = climbing beat.
var _flap_energy: float = 1.0
var _vertical_speed: float = 0.0
var _speed_fraction: float = 1.0
## 0..1 charge of recent spacebar flapping.
var _climb_effort: float = 0.0
var _folded: bool = false
## Phase of the perched breathing/idle bob.
var _perch_bob_phase: float = 0.0
var _bank: float = 0.0
var _bank_target: float = 0.0
var _base_position: Vector3 = Vector3.ZERO
var _base_rotation: Vector3 = Vector3.ZERO

var _accumulated_bounds := AABB()
var _accumulated_any: bool = false
## Seconds left in the deeper, slower opening power flaps after a takeoff.
var _takeoff_time: float = 0.0
var _takeoff_duration: float = 0.0
## Phase of the gentle wingtip sway that keeps gliding wings alive.
var _glide_sway_phase: float = 0.0
## Head parts (beak, crown, throat) pivoted about the neck for the perched head-bob.
var _head_nodes: Array[Node3D] = []
var _head_rest: Array[Transform3D] = []
var _head_pivot: Vector3 = Vector3.ZERO
var _head_posed: bool = false
## Perched idle: countdown to the next bob, plus the current bob pulse.
var _idle_wait: float = 0.0
var _idle_time: float = 0.0
var _idle_seed: float = 0.0
var _idle_nod: float = 0.0
var _idle_tilt: float = 0.0
var _idle_body_pitch: float = 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_placeholder = get_node_or_null(placeholder_path) as Node3D
	_base_position = position
	_base_rotation = rotation
	_collect_wings(_placeholder)
	_rng.randomize()
	_idle_wait = _rng.randf_range(idle_bob_interval_min, idle_bob_interval_max)

func _process(delta: float) -> void:
	_update_beat(delta)
	_glide_sway_phase = fposmod(_glide_sway_phase + glide_sway_speed * delta, TAU)
	_apply_wings(_wing_angle())
	if _folded:
		_perch_bob_phase += delta * perch_bob_speed
	_update_idle(delta)
	_bank = _ease(_bank, _bank_target, bank_response, delta)
	_apply_body_pose()
	_apply_head_pose()

## Feeds the controller's flight state into the beat. `climb_effort` is the 0..1
## charge of recent spacebar flapping: while it lasts the beat runs fast and wide.
## With no effort the bird glides flat, whether it is diving or riding lift.
func set_flight_state(
	vertical_speed: float, speed_fraction: float, climb_effort: float, grounded: bool = false
) -> void:
	_vertical_speed = vertical_speed
	_speed_fraction = speed_fraction
	_climb_effort = climb_effort
	_folded = grounded

## Requests a bank/roll tilt in radians; positive raises the right wing.
func set_bank(radians: float) -> void:
	_bank_target = radians

## Starts a spacebar flap burst; the burst plays out in _process.
func flap() -> void:
	_flap_time = 0.0

## Starts the takeoff transition: deeper, slower opening power flaps that ease
## back into the cruise beat, so leaving a perch never snaps straight to cruise.
func play_takeoff(duration: float) -> void:
	_takeoff_duration = maxf(duration, 0.01)
	_takeoff_time = _takeoff_duration
	# Start at the top of the arc so the first beat is a full power downstroke.
	_flap_phase = PI * 0.5
	_flap_time = FLAP_DURATION

## Swaps in the model for species, or keeps the placeholder if nothing loads.
func show_species(species: BirdSpecies) -> void:
	cruise_flap_hz = species.flap_hz if species != null and species.flap_hz > 0.0 else DEFAULT_FLAP_HZ
	_clear_model()

	var model := _load_model(species)
	if model == null or not _fit_model(model, species):
		if model != null:
			model.queue_free()
		_show_placeholder(true)
		_collect_wings(_placeholder)
		_collect_head_parts(_placeholder)
		return

	add_child(model)
	_model = model
	_collect_wings(model)
	_collect_head_parts(model)
	_show_placeholder(false)

func _update_beat(delta: float) -> void:
	if _takeoff_time > 0.0:
		# Opening power flaps: one or two deep, slow beats that widen the arc and
		# then hand the wings back to the normal cruise beat.
		_takeoff_time = maxf(_takeoff_time - delta, 0.0)
		_fold_blend = _ease(_fold_blend, 0.0, flap_response, delta)
		_flap_energy = 1.0
		_flap_phase = fposmod(_flap_phase + TAU * takeoff_flap_hz * delta, TAU)
		_flap_time = FLAP_DURATION
		return

	if _folded:
		# Folded pose: ease the fold closed and the cruise beat out together.
		_fold_blend = _ease(_fold_blend, 1.0, flap_response, delta)
		_flap_energy = _ease(_flap_energy, 0.0, flap_response, delta)
		return

	# Unfolding: ease the fold open while the beat resumes.
	_fold_blend = _ease(_fold_blend, 0.0, flap_response, delta)

	var target := 1.0
	if _climb_effort > 0.0:
		target = 1.0 + _climb_effort
	elif _vertical_speed < glide_threshold or _vertical_speed > climb_threshold:
		# Diving, or lifted by a thermal or wind current: wings held flat.
		target = 0.0
	target += maxf(_speed_fraction - 1.0, 0.0) * speed_flap_boost
	_flap_energy = _ease(_flap_energy, target, flap_response, delta)

	var rate := TAU * cruise_flap_hz * (1.0 + climb_rate_boost * maxf(_flap_energy - 1.0, 0.0))
	_flap_phase = fposmod(_flap_phase + rate * delta, TAU)
	_flap_time = minf(_flap_time + delta, FLAP_DURATION)

func _wing_angle() -> float:
	if _takeoff_time > 0.0:
		# Wider opening arc that eases back to the cruise width as the takeoff ends.
		var remaining := clampf(_takeoff_time / maxf(_takeoff_duration, 0.001), 0.0, 1.0)
		return sin(_flap_phase) * cruise_flap_angle * lerpf(1.0, takeoff_arc_scale, remaining)
	# While folded, keep evaluating the beat so the wing roll eases out with the
	# fold blend. _update_beat freezes the phase and eases _flap_energy to zero.
	var amplitude := cruise_flap_angle * clampf(_flap_energy, 0.0, 1.0)
	amplitude *= 1.0 + climb_angle_boost * maxf(_flap_energy - 1.0, 0.0)
	var angle := sin(_flap_phase) * amplitude
	if _flap_time < FLAP_DURATION and not _folded:
		# Decaying burst from a spacebar flap, riding on the cruise cycle.
		angle += sin(_flap_time * FLAP_RATE) * FLAP_AMPLITUDE * (1.0 - _flap_time / FLAP_DURATION)
	return angle

func _apply_wings(angle: float) -> void:
	# Wingtip micro-flex: while gliding with no flap effort the wings keep a slow,
	# low-amplitude sway so they never lock rigid like a glider's.
	var glide := 1.0 - clampf(_flap_energy, 0.0, 1.0)
	if _takeoff_time > 0.0:
		glide = 0.0
	for i in _wing_nodes.size():
		var rest := _wing_rest[i]
		var side := _wing_sides[i]
		var blend := _fold_blend
		if blend <= 0.0:
			var sway := 0.0
			var flex := 0.0
			if glide > 0.0:
				var phase := _glide_sway_phase + (glide_sway_side_phase if side > 0.0 else 0.0)
				sway = sin(phase) * glide_sway_angle * glide
				flex = sin(phase * 0.63 + side * 0.8) * glide_sway_angle * 0.7 * glide
				# Subtle wingtip flex driven by vertical airspeed (thermal lift vs dive).
				flex += clampf(_vertical_speed * 0.015, -0.12, 0.12) * glide * side
			# Wings lie along X, so a beat is a roll about Z, mirrored per side.
			_wing_nodes[i].rotation = Vector3(rest.x + flex, rest.y, rest.z + side * (angle + sway))
			continue

		# Perched blend: the flight pose is the slerp start and the fully folded
		# pose is the target. The slerp alone interpolates the sweep/drop, so the
		# fold scales smoothly from 0 to 1 instead of being scaled twice. Both
		# angles are negated per side so the pair stays symmetric; the wing pivots
		# are at the body centre, so this combined yaw+roll tucks the plate.
		var sway := 0.0
		var flex := 0.0
		if glide > 0.0 and blend < 1.0:
			var phase := _glide_sway_phase + (glide_sway_side_phase if side > 0.0 else 0.0)
			sway = sin(phase) * glide_sway_angle * glide * (1.0 - blend)
			flex = sin(phase * 0.63 + side * 0.8) * glide_sway_angle * 0.7 * glide * (1.0 - blend)
		var flight_basis := Basis.from_euler(Vector3(rest.x + flex, rest.y, rest.z + side * (angle + sway)))
		var folded_basis := _wing_rest_basis[i] * Basis(
			Vector3.UP, -side * folded_wing_sweep
		) * Basis(Vector3.BACK, -side * folded_wing_drop)
		_wing_nodes[i].basis = flight_basis.slerp(folded_basis, blend)

func _apply_body_pose() -> void:
	var bob := Vector3.ZERO
	var pitch := 0.0
	var roll := 0.0
	if _wing_nodes.is_empty():
		# Nothing to pivot, so breathe the whole body instead of the wings.
		var energy := clampf(_flap_energy, 0.0, 1.0)
		bob.y = sin(_flap_phase) * bob_offset * energy
		pitch = sin(_flap_phase) * bob_angle * energy
	elif _folded:
		# Perched: breathing rise and fall with a slow side sway, plus a gentle nod
		# when the model has no separate head parts to pivot.
		bob.y = sin(_perch_bob_phase) * perch_bob_height
		pitch = perch_body_pitch + _idle_body_pitch
		roll = sin(_perch_bob_phase * 0.5) * perch_body_sway
	position = _base_position + bob
	rotation = Vector3(_base_rotation.x + pitch, _base_rotation.y, _base_rotation.z + _bank + roll)
	if _placeholder != null:
		_placeholder.position = bob
		_placeholder.rotation = Vector3(pitch, 0.0, _bank + roll)

## Runs the perched idle: a countdown that fires an occasional gentle head-bob so
## the bird keeps moving while it rests on a perch, the nest or the terrain.
func _update_idle(delta: float) -> void:
	if not _folded:
		_idle_time = 0.0
		_idle_nod = 0.0
		_idle_tilt = 0.0
		_idle_body_pitch = 0.0
		return

	if _idle_time > 0.0:
		_idle_time = maxf(_idle_time - delta, 0.0)
	else:
		_idle_wait -= delta
		if _idle_wait <= 0.0:
			_idle_time = maxf(idle_bob_duration, 0.01)
			_idle_seed = _rng.randf_range(0.0, TAU)
			var max_wait := maxf(idle_bob_interval_max, idle_bob_interval_min)
			_idle_wait = _rng.randf_range(idle_bob_interval_min, max_wait)

	if _idle_time <= 0.0:
		_idle_nod = 0.0
		_idle_tilt = 0.0
		_idle_body_pitch = 0.0
		return

	var progress := clampf(1.0 - _idle_time / maxf(idle_bob_duration, 0.001), 0.0, 1.0)
	var pulse := sin(progress * PI)
	var wave := sin(_idle_seed + progress * TAU)
	_idle_nod = idle_head_nod * pulse * (0.65 + 0.35 * wave)
	_idle_tilt = idle_head_tilt * pulse * cos(_idle_seed)
	_idle_body_pitch = idle_head_nod * 0.5 * pulse if _head_nodes.is_empty() else 0.0

## Nods and tilts the head parts around a neck pivot for the perched idle. Their
## origins sit at the model root, so the pivot is applied in the root's space
## instead of spinning the beak around the middle of the bird.
func _apply_head_pose() -> void:
	if _head_nodes.is_empty():
		return
	if is_zero_approx(_idle_nod) and is_zero_approx(_idle_tilt):
		if _head_posed:
			for i in _head_nodes.size():
				_head_nodes[i].transform = _head_rest[i]
			_head_posed = false
		return
	var head_basis := Basis(Vector3.RIGHT, _idle_nod) * Basis(Vector3.FORWARD, _idle_tilt)
	var pivot := Transform3D(head_basis, _head_pivot - head_basis * _head_pivot)
	for i in _head_nodes.size():
		_head_nodes[i].transform = pivot * _head_rest[i]
	_head_posed = true

func _ease(current: float, target: float, rate: float, delta: float) -> float:
	return lerpf(current, target, 1.0 - exp(-maxf(rate, 0.0) * delta))

func _load_model(species: BirdSpecies) -> Node3D:
	var paths := PackedStringArray()
	if species != null and not species.model_path.is_empty():
		paths.append(species.model_path)
	if not paths.has(FALLBACK_MODEL_PATH):
		paths.append(FALLBACK_MODEL_PATH)

	for path in paths:
		if not ResourceLoader.exists(path, "PackedScene"):
			push_warning("Bird model not found: %s" % path)
			continue
		var scene := load(path) as PackedScene
		if scene == null:
			push_warning("Bird model is not a PackedScene: %s" % path)
			continue
		var instance := scene.instantiate() as Node3D
		if instance == null:
			push_warning("Bird model root is not a Node3D: %s" % path)
			continue
		return instance
	return null

func _clear_model() -> void:
	if _model != null:
		remove_child(_model)
		_model.queue_free()
	_model = null
	_wing_nodes.clear()
	_wing_rest.clear()
	_wing_rest_basis.clear()
	_wing_sides.clear()
	_head_nodes.clear()
	_head_rest.clear()
	_head_pivot = Vector3.ZERO
	_head_posed = false
	_flap_time = FLAP_DURATION

func _show_placeholder(shown: bool) -> void:
	if _placeholder != null:
		_placeholder.visible = shown

func _fit_model(model: Node3D, species: BirdSpecies) -> bool:
	var euler := species.model_rotation_deg if species != null else Vector3.ZERO
	var model_basis := Basis.from_euler(euler * (PI / 180.0))
	model.transform = Transform3D(model_basis, Vector3.ZERO)

	var bounds := _measure(model)
	var span := bounds.size.x
	if span <= 0.001:
		push_warning("Bird model %s has no width to scale against" % model.name)
		return false

	var target := DEFAULT_WORLD_SPAN
	if species != null and species.model_world_span > 0.0:
		target = species.model_world_span
	var factor := target / span
	var centre := model_basis * bounds.get_center()
	model.transform = Transform3D(model_basis.scaled(Vector3.ONE * factor), -centre * factor)
	return true

func _measure(model: Node3D) -> AABB:
	_accumulated_bounds = AABB()
	_accumulated_any = false
	_merge_bounds(model, model.transform)
	return _accumulated_bounds

func _merge_bounds(node: Node3D, xform: Transform3D) -> void:
	if node is MeshInstance3D:
		var mesh_bounds: AABB = xform * node.get_aabb()
		_accumulated_bounds = mesh_bounds if not _accumulated_any else _accumulated_bounds.merge(mesh_bounds)
		_accumulated_any = true
	for child in node.get_children():
		if child is Node3D:
			_merge_bounds(child, xform * child.transform)

## Finds the wing nodes of the current visual (GLB model or greybox placeholder).
func _collect_wings(root: Node3D) -> void:
	_wing_nodes.clear()
	_wing_rest.clear()
	_wing_rest_basis.clear()
	_wing_sides.clear()
	if root == null:
		return

	var candidates: Array[Node3D] = []
	for node in root.find_children("*", "Node3D", true, false):
		var wing := node as Node3D
		if wing != null and wing.name.to_lower().contains("wing"):
			candidates.append(wing)

	for wing in candidates:
		# A wing group holding wing nodes is driven through those children.
		if _has_wing_child(wing, candidates):
			continue
		_wing_nodes.append(wing)
		_wing_rest.append(wing.rotation)
		_wing_rest_basis.append(wing.basis)
		_wing_sides.append(_wing_side_of(wing.name))

## Collects the head parts (beak, crown, throat, ...) that the perched head-bob
## pivots. Only direct children of the visual root are used, so one neck pivot in
## the root's space stays valid for all of them.
func _collect_head_parts(root: Node3D) -> void:
	_head_nodes.clear()
	_head_rest.clear()
	_head_pivot = Vector3.ZERO
	_head_posed = false
	if root == null:
		return

	var boxes := AABB()
	var any := false
	for node in root.get_children():
		var part := node as Node3D
		if part == null or not _is_head_part(str(part.name)):
			continue
		_head_nodes.append(part)
		_head_rest.append(part.transform)
		if part is MeshInstance3D:
			var box: AABB = part.transform * part.get_aabb()
			boxes = box if not any else boxes.merge(box)
			any = true

	if not any:
		_head_nodes.clear()
		_head_rest.clear()
		return
	# Neck pivot: the back edge of the head parts at their mid height.
	_head_pivot = Vector3(boxes.get_center().x, boxes.get_center().y, boxes.end.z)

func _is_head_part(node_name: String) -> bool:
	var lower := node_name.to_lower()
	for hint in HEAD_PART_HINTS:
		if lower.contains(hint):
			return true
	return false

func _has_wing_child(node: Node3D, candidates: Array[Node3D]) -> bool:
	for other in candidates:
		if other != node and node.is_ancestor_of(other):
			return true
	return false

## -1 for left wings, +1 for right wings; handles Wing_L, WingInner_R, WingL, ...
func _wing_side_of(node_name: String) -> float:
	var lower := node_name.to_lower().rstrip("0123456789")
	if lower.contains("left"):
		return -1.0
	if lower.contains("right"):
		return 1.0
	if lower.ends_with("_l") or lower.ends_with("-l") or lower.ends_with("wingl"):
		return -1.0
	return 1.0
