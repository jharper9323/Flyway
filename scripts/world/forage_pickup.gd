class_name ForagePickup
extends Area3D

## One shoreline forage pickup for a stopover: freshwater snails, aquatic nymphs,
## bulrush tubers and marsh frogs at Wood Buffalo, plus waste corn kernels,
## prairie snails, aquatic insects and sedge tubers along the Platte River. Every
## mesh is built procedurally (no .glb needed) and sits bird-scale on the muddy or
## marshy margin, bobbing gently with an optional soft shimmer so it reads from
## the air without shouting over the wetlands.
##
## The Area3D trigger fires when the bird skims low over the water, walks up to
## the marsh edge or lands beside it. On collect, GameState permanently adds
## FORAGE_STAMINA_BONUS to max stamina, refills current stamina and increments
## forage_count.

const FORAGE_STAMINA_BONUS: float = 5.0

enum Kind { SNAIL, NYMPH, TUBER, FROG, CORN, PRAIRIE_SNAIL, AQUATIC_INSECT, SEDGE_TUBER }

## Stable key used by GameState so a forage patch counts only once.
@export var pickup_id: String = "forage_pickup"
## Name shown in the collection toast, e.g. "Freshwater Snail".
@export var display_name: String = "Forage"
@export var kind: Kind = Kind.SNAIL
## How close the bird must come (skimming, walking or landing) to collect it.
@export var pickup_radius: float = 2.2
## Resting height above its ground point.
@export var hover_height: float = 0.14
## Gentle bob height and speed: the subtle visual cue.
@export var bob_height: float = 0.06
@export var bob_speed: float = 1.9
## Pulse strength of the nymph's soft shimmer (0 disables the pulse).
@export var shimmer: float = 0.35

var _visual: Node3D = null
var _material: StandardMaterial3D = null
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
	mesh.name = "ForageMesh"
	match kind:
		Kind.SNAIL, Kind.PRAIRIE_SNAIL:
			mesh.mesh = _build_snail_cluster()
		Kind.NYMPH, Kind.AQUATIC_INSECT:
			mesh.mesh = _build_nymph_patch()
		Kind.TUBER, Kind.SEDGE_TUBER:
			mesh.mesh = _build_tuber_cluster()
		Kind.FROG:
			mesh.mesh = _build_frog_silhouette()
		Kind.CORN:
			mesh.mesh = _build_corn_cluster()
	mesh.material_override = _build_material()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(mesh)
	_material = mesh.material_override as StandardMaterial3D

	body_entered.connect(_on_body_entered)
	if GameState.has_forage(pickup_id):
		_hide()

func _process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta
	_visual.position.y = hover_height + sin(_elapsed * bob_speed) * bob_height
	if kind in [Kind.NYMPH, Kind.AQUATIC_INSECT] and _material != null:
		var pulse := 0.65 + 0.35 * sin(_elapsed * bob_speed * 2.0)
		_material.emission_energy_multiplier = clampf(shimmer * pulse, 0.0, 1.0)

func _on_body_entered(body: Node3D) -> void:
	if body is BirdPlayer:
		collect()

## Collects the forage patch. Safe to call twice; the second call does nothing.
func collect() -> void:
	if _collected:
		return
	_collected = true
	set_deferred("monitoring", false)
	if GameState.collect_forage(pickup_id, display_name):
		GameState.increase_max_stamina(FORAGE_STAMINA_BONUS)
		_celebrate()
	else:
		_hide()

## Gentle pop-and-shrink so the pickup reads as a small reward, not a neon orb.
func _celebrate() -> void:
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3.ONE * 1.5, 0.12)
	tween.chain().tween_property(_visual, "scale", Vector3.ZERO, 0.20)
	tween.chain().tween_callback(_hide)

func _hide() -> void:
	visible = false
	set_process(false)

func _build_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	match kind:
		Kind.SNAIL:
			# Tan/olive coiled shell, slightly waxy.
			material.albedo_color = Color(0.81, 0.74, 0.54)
			material.roughness = 0.60
			material.metallic = 0.10
		Kind.NYMPH:
			# Dusky water insect with a soft, pulse-lit shimmer.
			material.albedo_color = Color(0.48, 0.56, 0.50)
			material.emission_enabled = true
			material.emission = Color(0.28, 0.42, 0.38)
			material.emission_energy_multiplier = 0.4
			material.roughness = 0.55
		Kind.TUBER:
			# Earthy root shoot fresh out of the mud.
			material.albedo_color = Color(0.50, 0.42, 0.32)
			material.roughness = 0.90
			material.metallic = 0.0
		Kind.FROG:
			# Muted green frog silhouette among the wetland pools.
			material.albedo_color = Color(0.52, 0.60, 0.46)
			material.roughness = 0.75
		Kind.CORN:
			# Golden waste kernels left behind after the harvest.
			material.albedo_color = Color(0.90, 0.70, 0.24)
			material.roughness = 0.55
			material.metallic = 0.0
		Kind.PRAIRIE_SNAIL:
			# Pale, chalky shell of the prairie river snails.
			material.albedo_color = Color(0.86, 0.82, 0.68)
			material.roughness = 0.65
			material.metallic = 0.05
		Kind.AQUATIC_INSECT:
			# Slimy olive water insect with the same soft shimmer.
			material.albedo_color = Color(0.42, 0.50, 0.36)
			material.emission_enabled = true
			material.emission = Color(0.30, 0.38, 0.26)
			material.emission_energy_multiplier = 0.35
			material.roughness = 0.5
		Kind.SEDGE_TUBER:
			# Fresh sedge shoots pushing out of the backwater mud.
			material.albedo_color = Color(0.44, 0.48, 0.28)
			material.roughness = 0.9
			material.metallic = 0.0
	return material

## Adds one textured triangle with a flat normal.
func _add_tri(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal == Vector3.ZERO:
		normal = Vector3.UP
	for vertex in [a, b, c]:
		surface.set_normal(normal)
		surface.add_vertex(vertex)

## Appends a cylinder standing on y = 0 with its top at y = height, shifted by offset.
func _add_cylinder(surface: SurfaceTool, radius: float, height: float, segments: int,
		offset: Vector3) -> void:
	for i in segments:
		var a0 := float(i) / float(segments) * TAU
		var a1 := float((i + 1) % segments) / float(segments) * TAU
		var p0b := offset + Vector3(sin(a0) * radius, 0.0, cos(a0) * radius)
		var p1b := offset + Vector3(sin(a1) * radius, 0.0, cos(a1) * radius)
		var p0t := offset + Vector3(sin(a0) * radius, height, cos(a0) * radius)
		var p1t := offset + Vector3(sin(a1) * radius, height, cos(a1) * radius)
		_add_tri(surface, p0b, p1b, p1t)
		_add_tri(surface, p0b, p1t, p0t)
	var bottom := offset + Vector3(0.0, 0.0, 0.0)
	var top := offset + Vector3(0.0, height, 0.0)
	for i in segments:
		var a0 := float(i) / float(segments) * TAU
		var a1 := float((i + 1) % segments) / float(segments) * TAU
		var p0 := offset + Vector3(sin(a0) * radius, 0.0, cos(a0) * radius)
		var p1 := offset + Vector3(sin(a1) * radius, 0.0, cos(a1) * radius)
		_add_tri(surface, bottom, p1, p0)
		_add_tri(surface, top, p0, p1)

## Short leaning root shoot: cylinder at `offset`, top shifted toward `tilt_dir`.
func _add_shoot(surface: SurfaceTool, radius: float, height: float, segments: int,
		offset: Vector3, tilt_dir: Vector3, tilt: float) -> void:
	var top_shift := tilt_dir.normalized() * tilt
	for i in segments:
		var a0 := float(i) / float(segments) * TAU
		var a1 := float((i + 1) % segments) / float(segments) * TAU
		var p0b := offset + Vector3(sin(a0) * radius, 0.0, cos(a0) * radius)
		var p1b := offset + Vector3(sin(a1) * radius, 0.0, cos(a1) * radius)
		var p0t := offset + top_shift + Vector3(sin(a0) * radius, height, cos(a0) * radius)
		var p1t := offset + top_shift + Vector3(sin(a1) * radius, height, cos(a1) * radius)
		_add_tri(surface, p0b, p1b, p1t)
		_add_tri(surface, p0b, p1t, p0t)

## Freshwater snail / clam cluster: coiled tan shells on a shallow mud disc.
func _build_snail_cluster() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shells := [
		{ "radius": 0.22, "height": 0.28, "offset": Vector3.ZERO, "coil": 72.0 },
		{ "radius": 0.14, "height": 0.16, "offset": Vector3(0.17, 0.0, 0.09), "coil": -54.0 },
	]
	for shell in shells:
		var radius := float(shell["radius"])
		var height := float(shell["height"])
		var offset := shell["offset"] as Vector3
		var coil := deg_to_rad(float(shell["coil"]))
		var rings := 5
		var segments := 6
		var rows := []
		for i in rings:
			var t := float(i) / float(rings - 1)
			var r := radius * (1.0 - t * 0.5)
			var y := height * t
			var rot := float(i) * coil
			var row := []
			for s in segments + 1:
				var a := float(s % segments) / float(segments) * TAU + rot
				row.append(offset + Vector3(sin(a) * r, y, cos(a) * r))
			rows.append(row)
		for i in rings - 1:
			for s in segments:
				_add_tri(surface, rows[i][s], rows[i][s + 1], rows[i + 1][s + 1])
				_add_tri(surface, rows[i][s], rows[i + 1][s + 1], rows[i + 1][s])
		var last: Array = rows[rings - 1]
		var center := Vector3.ZERO
		for point in last:
			center += point
		center = center / float(last.size()) + Vector3(0.0, 0.03, 0.0)
		for s in segments:
			_add_tri(surface, center, last[s], last[s + 1])
		var first: Array = rows[0]
		var base := Vector3.ZERO
		for point in first:
			base += point
		base = base / float(first.size()) + Vector3(0.0, -0.02, 0.0)
		for s in segments:
			_add_tri(surface, base, first[s + 1], first[s])
	# Shallow mud disc under the cluster.
	_add_cylinder(surface, 0.30, 0.022, 8, Vector3(0.0, -0.022, 0.0))
	return surface.commit()

## Aquatic beetle / dragonfly nymph patch: flat ripple rings just under the surface.
func _build_nymph_patch() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 5
	var segments := 8
	for i in rings:
		var t := float(i) / float(rings - 1)
		var y := t * 0.09
		var outer := 0.24 * (1.0 - t * 0.7)
		var inner := outer * 0.5
		for s in segments:
			var a0 := float(s) / float(segments) * TAU
			var a1 := float((s + 1) % segments) / float(segments) * TAU
			var p0i := Vector3(sin(a0) * inner, y, cos(a0) * inner)
			var p1i := Vector3(sin(a1) * inner, y, cos(a1) * inner)
			var p0o := Vector3(sin(a0) * outer, y, cos(a0) * outer)
			var p1o := Vector3(sin(a1) * outer, y, cos(a1) * outer)
			_add_tri(surface, p0i, p0o, p1o)
			_add_tri(surface, p0i, p1o, p1i)
	# Small central cluster where the nymphs hold.
	_add_cylinder(surface, 0.05, 0.03, 6, Vector3(0.0, 0.09, 0.0))
	return surface.commit()

## Bulrush tubers: earthy root shoots pushing up from a muddy crown.
func _build_tuber_cluster() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Muddy crown at ground level.
	_add_cylinder(surface, 0.13, 0.035, 8, Vector3.ZERO)
	var shoots := [
		Vector3(0.07, 0.0, 0.04),
		Vector3(-0.06, 0.0, -0.08),
		Vector3(0.02, 0.0, -0.11),
		Vector3(-0.09, 0.0, 0.03),
	]
	var tilts := [Vector3(1.0, 0.0, 0.3), Vector3(-0.7, 0.0, -0.2),
	              Vector3(0.2, 0.0, 1.0), Vector3(-0.4, 0.0, 0.6)]
	for i in shoots.size():
		var offset: Vector3 = shoots[i]
		var height := 0.12 + (i % 3) * 0.04
		_add_shoot(surface, 0.03, height, 6, offset, tilts[i], 0.05)
	return surface.commit()

## Waste corn: a broken cob with a few loose golden kernels around it.
func _build_corn_cluster() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(surface, 0.05, 0.20, 6, Vector3(0.0, 0.03, 0.0))
	var kernels := [
		Vector3(0.0, 0.20, 0.0),
		Vector3(0.10, 0.16, 0.05),
		Vector3(-0.08, 0.14, 0.07),
		Vector3(0.04, 0.12, -0.10),
		Vector3(-0.05, 0.11, -0.05),
		Vector3(0.12, 0.10, -0.02),
	]
	for offset in kernels:
		_add_cylinder(surface, 0.035, 0.05, 5, offset)
	return surface.commit()

## Tiny muted green frog silhouette: lump body, small head, two hind-leg nubs.
func _build_frog_silhouette() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(surface, 0.10, 0.05, 8, Vector3(0.0, 0.0, 0.0))
	_add_cylinder(surface, 0.06, 0.04, 6, Vector3(0.0, 0.0, 0.10))
	_add_cylinder(surface, 0.03, 0.03, 5, Vector3(-0.075, 0.0, -0.05))
	_add_cylinder(surface, 0.03, 0.03, 5, Vector3(0.075, 0.0, -0.05))
	return surface.commit()
