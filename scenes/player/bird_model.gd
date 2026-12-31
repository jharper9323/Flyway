class_name BirdModel
extends Node3D

## Shows the low-poly GLB that belongs to the active bird species.
## The model is oriented so its beak points along -Z (the player's forward axis),
## uniformly scaled so its wingspan matches BirdSpecies.model_world_span, and
## re-centred on the player's collider. When no model can be loaded the greybox
## placeholder stays visible, so the player is never left without a mesh.

## Model used when a species has no model_path or its model fails to load.
const FALLBACK_MODEL_PATH := "res://assets/models/arctic_tern.glb"
## Span used when a species does not define one.
const DEFAULT_WORLD_SPAN := 2.4

const FLAP_DURATION := 0.4
const FLAP_AMPLITUDE := 0.45
const FLAP_RATE := 34.0

## Greybox mesh shown until a model loads, and again if loading fails.
@export var placeholder_path: NodePath = ^"../PlaceholderModel"

var _model: Node3D = null
var _wing_nodes: Array[Node3D] = []
var _wing_rest: Array[Vector3] = []
var _placeholder_wings: Node3D = null
var _flap_time: float = FLAP_DURATION

var _accumulated_bounds := AABB()
var _accumulated_any: bool = false


func _ready() -> void:
	var placeholder := get_node_or_null(placeholder_path)
	if placeholder != null:
		_placeholder_wings = placeholder.get_node_or_null("Wings")


func _process(delta: float) -> void:
	if _wing_nodes.is_empty() and _placeholder_wings == null:
		return

	var angle := 0.0
	if _flap_time < FLAP_DURATION:
		_flap_time = minf(_flap_time + delta, FLAP_DURATION)
		angle = sin(_flap_time * FLAP_RATE) * FLAP_AMPLITUDE * (1.0 - _flap_time / FLAP_DURATION)

	for i in _wing_nodes.size():
		var wing := _wing_nodes[i]
		var rest := _wing_rest[i]
		# Wings lie along X, so flapping is a roll: mirrored per side.
		var side := -1.0 if wing.name.ends_with("_L") else 1.0
		wing.rotation = Vector3(rest.x, rest.y, rest.z + side * angle)
	if _placeholder_wings != null:
		_placeholder_wings.rotation.x = angle


## Swaps in the model for species, or keeps the placeholder if nothing loads.
func show_species(species: BirdSpecies) -> void:
	_clear_model()

	var model := _load_model(species)
	if model == null or not _fit_model(model, species):
		if model != null:
			model.queue_free()
		_show_placeholder(true)
		return

	add_child(model)
	_collect_wings(model)
	_model = model
	_show_placeholder(false)


## Starts a wing beat; the beat plays out in _process.
func flap() -> void:
	_flap_time = 0.0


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
	_flap_time = FLAP_DURATION


func _show_placeholder(shown: bool) -> void:
	var placeholder := get_node_or_null(placeholder_path)
	if placeholder != null:
		placeholder.visible = shown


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


func _collect_wings(model: Node3D) -> void:
	for node in model.find_children("*", "Node3D", true, false):
		var wing := node as Node3D
		if wing != null and wing.name.begins_with("Wing"):
			_wing_nodes.append(wing)
			_wing_rest.append(wing.rotation)
