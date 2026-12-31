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

## Spacebar flap burst, layered on top of the cruise beat.
const FLAP_DURATION := 0.4
const FLAP_AMPLITUDE := 0.45
const FLAP_RATE := 34.0

## Wing angle (radians, mirrored per side) held while perched/folded. The
## controller passes PERCHED as the grounded flag so the wings fold instead of
## holding a flat glide pose. Kept small so the wings rest flat against the
## flanks with minimal outward roll instead of splaying into an A-frame.
@export_group("Perch")
@export var folded_wing_angle: float = -0.25
## How far the folded wings sweep backward along the torso, in radians, so they
## rest flat against the bird's flanks like a standing crane. Applied as a
## backward pitch (X) on top of the minimal roll.
@export var folded_wing_pitch: float = 1.35
## Subtle breathing bob height (world units) applied to the body while perched.
@export var perch_bob_height: float = 0.03
## Speed of the perched breathing bob, in radians/sec.
@export var perch_bob_speed: float = 2.0
## Slight nose-up body pitch while perched, in radians (body angled upright).
@export var perch_body_pitch: float = 0.08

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
## -1 for left wings, +1 for right wings, so a single angle flaps them mirrored.
var _wing_sides: Array[float] = []

var _flap_time: float = FLAP_DURATION
var _flap_phase: float = 0.0
## 0 = flat glide, 1 = cruise beat, above 1 = climbing beat.
var _flap_energy: float = 1.0
var _vertical_speed: float = 0.0
var _speed_fraction: float = 1.0
## 0..1 charge of recent spacebar flapping.
var _climb_effort: float = 0.0
var _folded: bool = false
var _folded_angle: float = 0.0
## Phase of the perched breathing/idle bob.
var _perch_bob_phase: float = 0.0
var _bank: float = 0.0
var _bank_target: float = 0.0
var _base_position: Vector3 = Vector3.ZERO
var _base_rotation: Vector3 = Vector3.ZERO

var _accumulated_bounds := AABB()
var _accumulated_any: bool = false

func _ready() -> void:
	_placeholder = get_node_or_null(placeholder_path) as Node3D
	_base_position = position
	_base_rotation = rotation
	_collect_wings(_placeholder)

func _process(delta: float) -> void:
	_update_beat(delta)
	_apply_wings(_wing_angle())
	if _folded:
		_perch_bob_phase += delta * perch_bob_speed
	_bank = _ease(_bank, _bank_target, bank_response, delta)
	_apply_body_pose()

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
		return

	add_child(model)
	_model = model
	_collect_wings(model)
	_show_placeholder(false)

func _update_beat(delta: float) -> void:
	if _folded:
		# Folded pose: hold the wings up and ease the cruise beat out.
		_folded_angle = _ease(_folded_angle, folded_wing_angle, flap_response, delta)
		_flap_energy = _ease(_flap_energy, 0.0, flap_response, delta)
		return

	# Unfolding: ease the folded angle back out while the beat resumes.
	_folded_angle = _ease(_folded_angle, 0.0, flap_response, delta)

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
	if _folded:
		return _folded_angle
	var amplitude := cruise_flap_angle * clampf(_flap_energy, 0.0, 1.0)
	amplitude *= 1.0 + climb_angle_boost * maxf(_flap_energy - 1.0, 0.0)
	var angle := sin(_flap_phase) * amplitude
	if _flap_time < FLAP_DURATION:
		# Decaying burst from a spacebar flap, riding on the cruise cycle.
		angle += sin(_flap_time * FLAP_RATE) * FLAP_AMPLITUDE * (1.0 - _flap_time / FLAP_DURATION)
	return angle

func _apply_wings(angle: float) -> void:
	for i in _wing_nodes.size():
		var rest := _wing_rest[i]
		if _folded:
			# Perched: sweep the wings back along the torso with minimal outward
			# roll so they rest flat against the flanks instead of splaying down.
			_wing_nodes[i].rotation = Vector3(rest.x + folded_wing_pitch, rest.y, rest.z + _wing_sides[i] * angle * 0.35)
		else:
			# Wings lie along X, so a beat is a roll about Z, mirrored per side.
			_wing_nodes[i].rotation = Vector3(rest.x, rest.y, rest.z + _wing_sides[i] * angle)

func _apply_body_pose() -> void:
	var bob := Vector3.ZERO
	var pitch := 0.0
	if _wing_nodes.is_empty():
		# Nothing to pivot, so breathe the whole body instead of the wings.
		var energy := clampf(_flap_energy, 0.0, 1.0)
		bob.y = sin(_flap_phase) * bob_offset * energy
		pitch = sin(_flap_phase) * bob_angle * energy
	elif _folded:
		# Perched: subtle breathing bob with the body angled slightly upright.
		bob.y = sin(_perch_bob_phase) * perch_bob_height
		pitch = perch_body_pitch
	position = _base_position + bob
	rotation = Vector3(_base_rotation.x + pitch, _base_rotation.y, _base_rotation.z + _bank)
	if _placeholder != null:
		_placeholder.position = bob
		_placeholder.rotation = Vector3(pitch, 0.0, _bank)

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
	_wing_sides.clear()
	_flap_time = FLAP_DURATION

func _show_placeholder(shown: bool) -> void:
	if _placeholder != null:
		_placeholder.visible = shown

func _fit_model(model: Node3D, species: BirdSpecies) -> bool:
	var euler := species.model_rotation_deg if species != null else Vector3.ZERO
	var basis := Basis.from_euler(euler * (PI / 180.0))
	model.transform = Transform3D(basis, Vector3.ZERO)

	var bounds := _measure(model)
	var span := bounds.size.x
	if span <= 0.001:
		push_warning("Bird model %s has no width to scale against" % model.name)
		return false

	var target := DEFAULT_WORLD_SPAN
	if species != null and species.model_world_span > 0.0:
		target = species.model_world_span
	var factor := target / span
	var centre := basis * bounds.get_center()
	model.transform = Transform3D(basis.scaled(Vector3.ONE * factor), -centre * factor)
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
		_wing_sides.append(_wing_side_of(wing.name))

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
