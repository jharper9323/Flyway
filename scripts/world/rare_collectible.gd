class_name RareCollectible
extends Area3D

## One hidden dawn-to-dusk rare find: a glowing low-poly feather or pebble.
##
## The mesh is built from scratch (an octahedral pebble or a folded feather blade),
## so no extra model file is needed. It hovers and slowly spins above its ground
## point, lights its little patch of marsh, and picks itself up when the bird flies
## or lands within `pickup_radius`. Pickups are recorded in GameState, which the
## HUD and the migration journal both read.

enum MeshKind { PEBBLE, FEATHER }

## Stable key used by GameState so a find can only ever count once.
@export var collectible_id: String = "rare_find"
## Name shown in the pickup toast and the journal, e.g. "Emerald Pebble".
@export var display_name: String = "Rare Find"
@export var mesh_kind: MeshKind = MeshKind.PEBBLE
## How close the bird must come for the find to be picked up, in metres.
@export var pickup_radius: float = 2.6
## Resting height of the find above its ground point, plus the bob around it.
@export var hover_height: float = 0.55
@export var bob_height: float = 0.12
@export var bob_speed: float = 1.7
@export var spin_speed: float = 1.1
@export var glow_color: Color = Color(1.0, 0.86, 0.45)
@export var glow_energy: float = 1.9
@export var light_range: float = 3.5

var _visual: Node3D = null
var _light: OmniLight3D = null
var _elapsed: float = 0.0
var _collected: bool = false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var sphere := SphereShape3D.new()
	sphere.radius = pickup_radius
	var shape := CollisionShape3D.new()
	shape.name = "PickupShape"
	shape.shape = sphere
	add_child(shape)

	_visual = Node3D.new()
	_visual.name = "Visual"
	_visual.position.y = hover_height
	add_child(_visual)

	var mesh := MeshInstance3D.new()
	mesh.name = "Glow"
	mesh.mesh = _build_feather_mesh() if mesh_kind == MeshKind.FEATHER else _build_pebble_mesh()
	mesh.material_override = _build_material()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(mesh)

	_light = OmniLight3D.new()
	_light.name = "GlowLight"
	_light.light_color = glow_color
	_light.light_energy = glow_energy
	_light.omni_range = light_range
	_light.shadow_enabled = false
	_visual.add_child(_light)

	body_entered.connect(_on_body_entered)
	if GameState.has_rare_collectible(collectible_id):
		_hide()

func _process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta
	_visual.rotation.y += spin_speed * delta
	_visual.position.y = hover_height + sin(_elapsed * bob_speed) * bob_height
	if _light != null:
		_light.light_energy = glow_energy * (0.85 + 0.15 * sin(_elapsed * bob_speed * 1.3))

func _on_body_entered(body: Node3D) -> void:
	if body is BirdPlayer:
		collect()

## Picks the find up. Safe to call twice; the second call does nothing.
func collect() -> void:
	if _collected:
		return
	_collected = true
	set_deferred("monitoring", false)
	if not GameState.collect_rare_collectible(collectible_id, display_name):
		_hide()
		return
	_celebrate()

## A short pop-and-fade so the pickup reads as a reward without a sound effect.
func _celebrate() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_visual, "scale", Vector3.ONE * 1.9, 0.35)
	tween.tween_property(_visual, "position:y", _visual.position.y + 0.9, 0.35)
	if _light != null:
		tween.tween_property(_light, "light_energy", 0.0, 0.35)
	tween.chain().tween_callback(_hide)

func _hide() -> void:
	visible = false
	set_process(false)

func _build_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = glow_color
	material.emission_enabled = true
	material.emission = glow_color
	material.emission_energy_multiplier = 2.4
	material.metallic = 0.35
	material.roughness = 0.25
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

## Squat eight-sided pebble: cheap, faceted and unmistakably low-poly.
func _build_pebble_mesh() -> ArrayMesh:
	var top := Vector3(0.0, 0.17, 0.0)
	var bottom := Vector3(0.0, -0.10, 0.0)
	var ring: Array[Vector3] = [
		Vector3(0.26, 0.0, 0.0),
		Vector3(0.0, 0.02, 0.20),
		Vector3(-0.26, 0.0, 0.0),
		Vector3(0.0, 0.02, -0.20),
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		_add_face(surface, top, a, b)
		_add_face(surface, bottom, b, a)
	return surface.commit()

## A folded feather blade: the outline sits flat, the spine lifts in the middle.
func _build_feather_mesh() -> ArrayMesh:
	var base := Vector3(0.0, 0.0, 0.0)
	var tip := Vector3(0.0, 0.40, 0.0)
	var left := Vector3(-0.11, 0.22, 0.0)
	var right := Vector3(0.11, 0.22, 0.0)
	var spine_front := Vector3(0.0, 0.21, 0.035)
	var spine_back := Vector3(0.0, 0.21, -0.035)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_face(surface, base, left, spine_front)
	_add_face(surface, left, tip, spine_front)
	_add_face(surface, spine_front, tip, right)
	_add_face(surface, base, spine_front, right)
	_add_face(surface, base, spine_back, left)
	_add_face(surface, left, spine_back, tip)
	_add_face(surface, spine_back, right, tip)
	_add_face(surface, base, right, spine_back)
	return surface.commit()

func _add_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	for vertex in [a, b, c]:
		surface.set_normal(normal)
		surface.add_vertex(vertex)
