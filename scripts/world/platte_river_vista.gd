class_name PlatteRiverVista
extends Node3D

## Cozy low-poly landing vista for the Whooping Crane's Platte River stopover.
##
## Everything is generated in code from the exported tuning values below: a wide,
## gently sloped braided river valley with a dry ochre sand bed, shallow winding
## channels, braided sandbar islands, riparian cottonwood groves along the outer
## banks, harvested cornfield margins on the floodplain and washed-up driftwood
## perches along the waterline. The vista also lays out the stop's forage pickups,
## landmark discoveries and the companion birds carried over from GameState.
##
## The scene owns the warm golden-amber sunset lighting; the vista itself only
## builds the ground, water and props. Scattered props are visual-only except the
## sandbars (landable terrain colliders) and the driftwood (E perches on their own
## collision layer), so flight, camera and the ground probe stay predictable.

## Fired the first time the bird flies close to a Platte River landmark.
signal landmark_discovered(display_name: String, world_position: Vector3)

const MODEL_SANDBAR: String = "res://assets/models/platte_sandbar.glb"
const MODEL_COTTONWOOD: String = "res://assets/models/platte_cottonwood.glb"
const MODEL_CORNFIELD: String = "res://assets/models/platte_cornfield.glb"
const MODEL_DRIFTWOOD: String = "res://assets/models/platte_driftwood.glb"
const MODEL_ROWE_BLIND: String = "res://assets/platte/platte_rowe_blind.glb"
const MODEL_CRANE_TOWER: String = "res://assets/platte/platte_crane_tower.glb"
const MODEL_WOODEN_TRESTLE: String = "res://assets/platte/platte_wooden_trestle.glb"
const MODEL_PARK_SIGN: String = "res://assets/platte/platte_park_sign.glb"
## Companion birds carried over from GameState.flock_count.
const COMPANION_SCENE_PATH: String = "res://scenes/world/companion_bird.tscn"

## Route index of the Platte River Stopover in the Whooping Crane flyway.
const PLATTE_STOP_INDEX: int = 1
## The sandbars are landable terrain; the driftwood perches use their own layer so
## the ground probe never auto-lands on a thin log (E snaps the bird on instead).
const LAYER_TERRAIN: int = 1
const LAYER_DRIFTWOOD: int = 8
## Total forage pickups at this stopover; matches the HUD's Forage: 0 / 12.
const FORAGE_PICKUP_TOTAL: int = 12

const SAND_DRY: Color = Color(0.80, 0.66, 0.45)
const SAND_WET: Color = Color(0.60, 0.49, 0.33)
const RIVERBED: Color = Color(0.42, 0.35, 0.25)
const DRY_BANK: Color = Color(0.58, 0.52, 0.31)
const GRASS_BANK: Color = Color(0.42, 0.45, 0.23)
const STONY_SAND: Color = Color(0.55, 0.48, 0.36)

@export_group("Terrain")
## Width and depth of the generated valley, in metres.
@export var terrain_size: float = 300.0
## Grid resolution; each cell becomes two flat-shaded triangles.
@export var terrain_cells: int = 96
## Water surface height. The dry riverbed sits just above it.
@export var water_level: float = 0.0
## Height of the dry sand bed across the inner valley.
@export var riverbed_floor: float = 0.12
## How far the valley walls rise above the riverbed, and the radii they ease in
## between: flat floodplain inside `valley_inner`, low bluffs by `valley_outer`.
@export var valley_rise: float = 3.4
@export var valley_inner: float = 46.0
@export var valley_outer: float = 150.0
## Gentle rolling relief across the sand bed.
@export var rolling_relief: float = 0.30
## Ceiling for generated terrain, kept low so the bluffs never block the corridor.
@export var max_terrain_height: float = 4.5

@export_group("Braided Channels")
## Sinuous channel centre lines across the valley, one entry per channel.
@export var channel_offsets: PackedFloat32Array = PackedFloat32Array([-52.0, -20.0, 12.0, 44.0])
@export var channel_amplitudes: PackedFloat32Array = PackedFloat32Array([11.0, 8.0, 9.0, 12.0])
@export var channel_phases: PackedFloat32Array = PackedFloat32Array([0.0, 1.9, 3.8, 5.2])
@export var channel_frequency: float = 0.017
## Half-width of a channel, and how deep it cuts below the water line.
@export var channel_width: float = 13.0
@export var channel_bed: float = -0.55
## Braided sandbar islands between the channels: count, footprint radius range and
## how far they stand above the water line.
@export var sandbar_count: int = 16
@export var sandbar_scale: Vector2 = Vector2(1.2, 2.2)
@export var sandbar_height: Vector2 = Vector2(0.16, 0.38)

@export_group("Water")
## The shallow channel surface is a grid so only flooded cells are drawn.
@export var water_cells: int = 120
@export var water_tint: Color = Color(0.33, 0.43, 0.44, 0.78)
@export var water_metallic: float = 0.38
@export var water_roughness: float = 0.06

@export_group("Cottonwood Groves")
## Riparian groves along the outer riverbanks, each a cluster of cottonwoods.
@export var grove_centers: PackedVector2Array = PackedVector2Array([
	Vector2(-74.0, -102.0),
	Vector2(-88.0, -42.0),
	Vector2(-66.0, 18.0),
	Vector2(-84.0, 74.0),
	Vector2(-62.0, 124.0),
	Vector2(70.0, -92.0),
	Vector2(90.0, -26.0),
	Vector2(68.0, 34.0),
	Vector2(86.0, 96.0),
	Vector2(64.0, 128.0),
])
@export var grove_radius: float = 14.0
@export var grove_trees: int = 7
@export var tree_scale: Vector2 = Vector2(0.85, 1.35)
## Cottonwoods need dry ground this far above the water line.
@export var tree_min_dryness: float = 0.18

@export_group("Cornfields")
## Harvested floodplain fields as (x, z, half width, half depth) blocks.
@export var cornfield_blocks: PackedVector4Array = PackedVector4Array([
	Vector4(-88.0, -72.0, 12.0, 14.0),
	Vector4(-94.0, 2.0, 10.0, 15.0),
	Vector4(-84.0, 84.0, 11.0, 13.0),
	Vector4(86.0, -66.0, 12.0, 14.0),
	Vector4(96.0, 12.0, 10.0, 15.0),
	Vector4(82.0, 92.0, 11.0, 13.0),
])
## Patch spacing inside a block, and the scale range of each cornfield patch.
@export var cornfield_spacing: float = 7.5
@export var cornfield_scale: Vector2 = Vector2(1.0, 1.45)
@export var cornfield_min_dryness: float = 0.10
@export var max_cornfield_patches: int = 48

@export_group("Driftwood Perches")
## Washed-up logs along the sandbar edges; each one is an E perch.
@export var driftwood_count: int = 8
@export var driftwood_scale: Vector2 = Vector2(0.9, 1.4)
@export var driftwood_perch_radius: float = 12.0

@export_group("Landmarks")
## How close the bird must fly to a landmark to discover it, in metres.
@export var landmark_discovery_radius: float = 24.0
@export var landmark_discovery_height: float = 7.0

@export_group("Forage")
## How close the bird must come (skimming, walking or landing) to collect one.
@export var forage_pickup_radius: float = 2.2

var _rolling := FastNoiseLite.new()
## (x, z, radius, height) of every braided sandbar hump, built once in _ready.
var _bars: PackedVector4Array = PackedVector4Array()
var _sandbar_spots: PackedVector2Array = PackedVector2Array()
var _sandbar_edges: PackedVector2Array = PackedVector2Array()
var _driftwood_spots: PackedVector2Array = PackedVector2Array()
var _cornfield_patch_centers: PackedVector2Array = PackedVector2Array()
var _discovered: Dictionary = {}

func _ready() -> void:
	GameState.begin_stop(PLATTE_STOP_INDEX)
	# The HUD connects to GameState in its own _ready, so the arrival banner waits
	# one idle frame until every sibling node is listening.
	call_deferred("_announce_arrival")
	_configure_noise()
	_configure_bars()
	_build_terrain()
	_build_water()
	_place_sandbars()
	_place_cottonwood_groves()
	_place_cornfields()
	_place_driftwood_perches()
	_place_landmark_perches()
	_place_landmarks()
	_place_forage_pickups()
	_spawn_companions()

func _announce_arrival() -> void:
	GameState.announce_stop_arrival()

func _configure_noise() -> void:
	_rolling.seed = 20241209
	_rolling.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_rolling.frequency = 0.014
	_rolling.fractal_octaves = 2

## Braided sandbar humps between neighbouring channels. They are precomputed so
## the terrain mesh, the water mesh and prop placement all read the same bars.
func _configure_bars() -> void:
	_bars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241210
	var z := -terrain_size * 0.5 + 18.0
	while z <= terrain_size * 0.5 - 18.0:
		for index in channel_offsets.size() - 1:
			var left := _channel_center(index, z) + channel_width * 0.62
			var right := _channel_center(index + 1, z) - channel_width * 0.62
			if right - left < 5.0:
				continue
			var x := rng.randf_range(left, right)
			_bars.append(Vector4(
				x,
				z + rng.randf_range(-4.0, 4.0),
				rng.randf_range(4.5, 8.0),
				rng.randf_range(sandbar_height.x, sandbar_height.y)
			))
		z += rng.randf_range(20.0, 30.0)

## Centre line of one braided channel at a given Z.
func _channel_center(index: int, z: float) -> float:
	var offset := channel_offsets[index]
	var amplitude := channel_amplitudes[index]
	var phase := channel_phases[index]
	return offset + amplitude * sin(z * channel_frequency + phase)

## How strongly a world XZ is carved by the channels (1 = channel centre).
func _channel_mask(x: float, z: float) -> float:
	var mask := 0.0
	for index in channel_offsets.size():
		var centre := _channel_center(index, z)
		var distance := absf(x - centre)
		var carve := 1.0 - smoothstep(channel_width * 0.30, channel_width * 0.52, distance)
		if carve > mask:
			mask = carve
	return mask

## Terrain height at a world XZ, shared by the mesh, the collider and prop placement.
func _height_at(x: float, z: float) -> float:
	var height := riverbed_floor
	height += valley_rise * smoothstep(valley_inner, valley_outer, absf(x))
	height += _rolling.get_noise_2d(x, z) * rolling_relief

	# Braided islands: raised sand humps that sit just above the water line.
	for bar: Vector4 in _bars:
		var distance := Vector2(x - bar.x, (z - bar.y) * 1.9).length()
		var lift := 1.0 - smoothstep(bar.z * 0.45, bar.z, distance)
		if lift > 0.0:
			height = maxf(height, water_level + bar.w * lift)

	# Channels cut last so they stay open water even through a sandbar edge.
	var carve := _channel_mask(x, z)
	height = lerpf(height, channel_bed, carve)
	return clampf(height, channel_bed - 0.25, max_terrain_height)

func _build_terrain() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = LAYER_TERRAIN
	body.collision_mask = 0
	add_child(body)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()

	var cells := maxi(terrain_cells, 8)
	var step := terrain_size / float(cells)
	var half := terrain_size * 0.5
	var row := cells + 1
	var heights := PackedFloat32Array()
	heights.resize(row * row)
	for iz in row:
		for ix in row:
			heights[iz * row + ix] = _height_at(-half + ix * step, -half + iz * step)

	for iz in cells:
		for ix in cells:
			var x0 := -half + ix * step
			var z0 := -half + iz * step
			var p00 := Vector3(x0, heights[iz * row + ix], z0)
			var p10 := Vector3(x0 + step, heights[iz * row + ix + 1], z0)
			var p01 := Vector3(x0, heights[(iz + 1) * row + ix], z0 + step)
			var p11 := Vector3(x0 + step, heights[(iz + 1) * row + ix + 1], z0 + step)
			_add_triangle(surface, faces, p00, p10, p11)
			_add_triangle(surface, faces, p00, p11, p01)

	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.96
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var terrain := MeshInstance3D.new()
	terrain.name = "Terrain"
	terrain.mesh = surface.commit()
	terrain.material_override = material
	body.add_child(terrain)

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.name = "TerrainCollision"
	collision.shape = shape
	body.add_child(collision)

func _add_triangle(surface: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	var centroid := (a + b + c) / 3.0
	var colour := _ground_colour(centroid.y, normal.y, centroid.x, centroid.z)
	for vertex in [a, b, c]:
		surface.set_normal(normal)
		surface.set_color(colour)
		surface.add_vertex(vertex)
	faces.append(a)
	faces.append(b)
	faces.append(c)

func _ground_colour(height: float, normal_y: float, x: float, z: float) -> Color:
	var colour := SAND_DRY
	if height < water_level:
		var depth := clampf((water_level - height) / 0.6, 0.0, 1.0)
		colour = SAND_WET.lerp(RIVERBED, depth)
	elif height < water_level + 0.14:
		colour = SAND_WET.lerp(SAND_DRY, (height - water_level) / 0.14)
	elif height > water_level + 0.45:
		var green := clampf((height - water_level - 0.45) / 1.2, 0.0, 1.0)
		colour = DRY_BANK.lerp(GRASS_BANK, green)
	if normal_y < 0.85:
		colour = colour.lerp(STONY_SAND, clampf((0.85 - normal_y) / 0.4, 0.0, 1.0) * 0.5)
	# Deterministic per-facet tint keeps the low-poly sand from looking uniform.
	var facet := fmod(absf(sin(x * 12.9898 + z * 78.233) * 43758.5453), 1.0)
	return colour.lightened((facet - 0.5) * 0.06)

func _build_water() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = water_tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.metallic = water_metallic
	material.roughness = water_roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = _build_water_mesh()
	water.material_override = material
	water.position = Vector3(0.0, water_level, 0.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

## Shallow channel surface: only flooded grid cells are emitted, so the water winds
## through the sand bed and leaves the braided islands dry.
func _build_water_mesh() -> ArrayMesh:
	var cells := maxi(water_cells, 4)
	var step := terrain_size / float(cells)
	var half := terrain_size * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for iz in cells:
		for ix in cells:
			var x0 := -half + ix * step
			var z0 := -half + iz * step
			if not _water_cell_flooded(x0, z0, step):
				continue
			var p00 := Vector3(x0, 0.0, z0)
			var p10 := Vector3(x0 + step, 0.0, z0)
			var p01 := Vector3(x0, 0.0, z0 + step)
			var p11 := Vector3(x0 + step, 0.0, z0 + step)
			for vertex: Vector3 in [p00, p10, p11, p00, p11, p01]:
				surface.add_vertex(vertex)
	return surface.commit()

## True when any corner of a water cell dips below the water line.
func _water_cell_flooded(x0: float, z0: float, step: float) -> bool:
	return (
		_height_at(x0, z0) < water_level + 0.01
		or _height_at(x0 + step, z0) < water_level + 0.01
		or _height_at(x0, z0 + step) < water_level + 0.01
		or _height_at(x0 + step, z0 + step) < water_level + 0.01
	)

## Braided sandbar islands: the .glb dune on each hump plus a low landable collider.
func _place_sandbars() -> void:
	if _bars.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241211
	var candidates: PackedVector4Array = _bars.duplicate()
	for i in candidates.size():
		var j := rng.randi_range(i, candidates.size() - 1)
		var swap: Vector4 = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap

	var placed := 0
	for bar: Vector4 in candidates:
		if placed >= sandbar_count:
			break
		var model := _instantiate_model(MODEL_SANDBAR)
		if model == null:
			return
		var scale := rng.randf_range(sandbar_scale.x, sandbar_scale.y)
		var yaw := rng.randf_range(0.0, TAU)
		var spot := Vector2(bar.x, bar.y)
		var ground := _height_at(spot.x, spot.y)
		model.name = "Sandbar%d" % (placed + 1)
		model.transform = Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale),
			Vector3(spot.x, ground - 0.04, spot.y)
		)
		add_child(model)
		_add_sandbar_collider(Vector3(spot.x, ground - 0.04, spot.y), 0.70 * scale, 1.9 * scale)
		_sandbar_spots.append(spot)
		# The wet edge is across the narrow axis, where the hump falls into the channel.
		var edge := Vector2(cos(yaw + PI * 0.5), sin(yaw + PI * 0.5)) * (2.0 * scale)
		_sandbar_edges.append(spot + edge)
		_sandbar_edges.append(spot - edge)
		placed += 1

## A short cylinder matching the dune's landable top. It sits on the terrain layer,
## so the ground probe can land the bird on the island.
func _add_sandbar_collider(base: Vector3, top_offset: float, radius: float) -> void:
	var body := StaticBody3D.new()
	body.name = "SandbarBody"
	body.position = base
	body.collision_layer = LAYER_TERRAIN
	body.collision_mask = 0
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = top_offset + 0.1
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = (top_offset + 0.1) * 0.5
	body.add_child(collision)

## Riparian cottonwood groves along the outer riverbanks.
func _place_cottonwood_groves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241212
	var transforms: Array[Transform3D] = []
	for grove: Vector2 in grove_centers:
		var planted := 0
		var attempts := 0
		while planted < grove_trees and attempts < grove_trees * 14:
			attempts += 1
			var angle := rng.randf_range(0.0, TAU)
			var radius := sqrt(rng.randf()) * grove_radius
			var x := grove.x + cos(angle) * radius
			var z := grove.y + sin(angle) * radius
			var ground := _height_at(x, z)
			if ground < water_level + tree_min_dryness:
				continue
			if _channel_mask(x, z) > 0.04:
				continue
			if _inside_any_cornfield(x, z, 3.0):
				continue
			var scale := rng.randf_range(tree_scale.x, tree_scale.y)
			var basis := Basis.from_euler(Vector3(
				rng.randf_range(-0.03, 0.03),
				rng.randf_range(0.0, TAU),
				rng.randf_range(-0.03, 0.03)
			)).scaled(Vector3.ONE * scale)
			transforms.append(Transform3D(basis, Vector3(x, ground - 0.1, z)))
			planted += 1
	_add_multimesh("CottonwoodGroves", MODEL_COTTONWOOD, transforms, true)

## Harvested cornfield patches in a loose grid across the floodplain margins.
func _place_cornfields() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241213
	var transforms: Array[Transform3D] = []
	var full := false
	for block: Vector4 in cornfield_blocks:
		var columns := maxi(int(floor(block.z * 2.0 / cornfield_spacing)), 1)
		var rows := maxi(int(floor(block.w * 2.0 / cornfield_spacing)), 1)
		var step_x := block.z * 2.0 / float(columns)
		var step_z := block.w * 2.0 / float(rows)
		for ix in columns:
			for iz in rows:
				if transforms.size() >= max_cornfield_patches:
					full = true
					break
				var x := block.x - block.z + (float(ix) + 0.5) * step_x + rng.randf_range(-0.6, 0.6)
				var z := block.y - block.w + (float(iz) + 0.5) * step_z + rng.randf_range(-0.6, 0.6)
				var ground := _height_at(x, z)
				if ground < water_level + cornfield_min_dryness:
					continue
				if _channel_mask(x, z) > 0.02:
					continue
				if _near_grove(x, z, 3.0):
					continue
				var scale := rng.randf_range(cornfield_scale.x, cornfield_scale.y)
				var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale)
				transforms.append(Transform3D(basis, Vector3(x, ground - 0.02, z)))
				_cornfield_patch_centers.append(Vector2(x, z))
			if full:
				break
		if full:
			break
	_add_multimesh("HarvestedCornfields", MODEL_CORNFIELD, transforms, false)

func _inside_any_cornfield(x: float, z: float, margin: float) -> bool:
	for block: Vector4 in cornfield_blocks:
		if absf(x - block.x) <= block.z + margin and absf(z - block.y) <= block.w + margin:
			return true
	return false

func _near_grove(x: float, z: float, margin: float) -> bool:
	for grove: Vector2 in grove_centers:
		if Vector2(x, z).distance_to(grove) <= grove_radius + margin:
			return true
	return false

## Washed-up driftwood along the sandbar edges. Each log gets an E perch on its top
## and its own collider layer so the bird lands on it cleanly instead of auto-landing.
func _place_driftwood_perches() -> void:
	if _sandbar_spots.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241214
	for index in driftwood_count:
		var model := _instantiate_model(MODEL_DRIFTWOOD)
		if model == null:
			return
		var spot := _sandbar_spots[index % _sandbar_spots.size()]
		var scale := rng.randf_range(driftwood_scale.x, driftwood_scale.y)
		var side := 1.0 if index % 2 == 0 else -1.0
		var x := spot.x + rng.randf_range(-2.4, 2.4)
		var z := spot.y + side * rng.randf_range(1.4, 2.4)
		var ground := _height_at(x, z)
		if ground < water_level - 0.15:
			x = spot.x
			z = spot.y + side * 1.2
			ground = _height_at(x, z)
		var yaw := rng.randf_range(0.0, TAU)
		model.name = "Driftwood%d" % (index + 1)
		model.transform = Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale),
			Vector3(x, ground, z)
		)
		add_child(model)
		_add_driftwood_collider(Vector3(x, ground, z), yaw, scale)
		_driftwood_spots.append(Vector2(x, z))

## A thin box around the log on the driftwood layer. The ground probe ignores it, so
## a fly-past never auto-lands on the log; E snaps the bird onto the perch instead.
func _add_driftwood_collider(base: Vector3, yaw: float, scale: float) -> void:
	var body := StaticBody3D.new()
	body.name = "DriftwoodBody"
	body.collision_layer = LAYER_DRIFTWOOD
	body.collision_mask = 0
	body.position = base + Vector3(0.0, 0.32 * scale, 0.0)
	body.rotation.y = yaw
	add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(4.4 * scale, 0.55 * scale, 0.75 * scale)
	var collision := CollisionShape3D.new()
	collision.shape = box
	body.add_child(collision)

## Replaces the placeholder driftwood perches with the new Blender landmark assets.
func _place_landmark_perches() -> void:
	var entries: Array[Dictionary] = [
		{"model": MODEL_ROWE_BLIND, "name": "Rowe Sanctuary Blind", "pos": Vector3(-30.0, 0.0, -40.0)},
		{"model": MODEL_CRANE_TOWER, "name": "Crane Trust Viewing Tower", "pos": Vector3(40.0, 0.0, -20.0)},
		{"model": MODEL_WOODEN_TRESTLE, "name": "Historic Wooden Trestle", "pos": Vector3(0.0, 0.0, 30.0)},
		{"model": MODEL_PARK_SIGN, "name": "Platte River Stopover Entrance", "pos": Vector3(-60.0, 0.0, 90.0)},
		{"model": MODEL_DRIFTWOOD, "name": "Sandbar Night Roost", "pos": Vector3(50.0, 0.0, 60.0)},
	]
	for entry in entries:
		var model_path: String = entry["model"] as String
		var model := _instantiate_model(model_path)
		if model == null:
			continue
		var pos: Vector3 = entry["pos"] as Vector3
		var ground := _height_at(pos.x, pos.z)
		model.name = (entry["name"] as String).replace(" ", "")
		model.position = Vector3(pos.x, ground, pos.z)
		add_child(model)
		_add_perch(
			entry["name"] as String,
			Vector3(pos.x, ground + 1.0, pos.z),
			0.0,
			driftwood_perch_radius,
			2.6
		)

func _add_perch(
	display_name: String,
	position: Vector3,
	yaw_rad: float,
	prompt_radius: float,
	stamina_multiplier: float
) -> void:
	var perch := PerchPoint.new()
	perch.name = "Perch_%s" % display_name.replace(" ", "_")
	perch.display_name = display_name
	perch.position = position
	perch.rotation.y = yaw_rad
	perch.prompt_radius = prompt_radius
	perch.stamina_regen_multiplier = stamina_multiplier
	perch.add_to_group("perch_points")
	add_child(perch)

## Four proximity landmarks for the HUD's discovery counter: the braided channel,
## a cottonwood grove, a harvested cornfield and a driftwood bend.
func _place_landmarks() -> void:
	_add_discovery_area(
		"BraidedChannelDiscovery",
		"Braided River Channel",
		Vector3(0.0, landmark_discovery_height, -30.0),
		landmark_discovery_radius
	)
	var grove: Vector2 = grove_centers[1] if grove_centers.size() > 1 else Vector2(70.0, -92.0)
	_add_discovery_area(
		"CottonwoodGroveDiscovery",
		"Cottonwood Grove",
		Vector3(grove.x, _height_at(grove.x, grove.y) + landmark_discovery_height, grove.y),
		landmark_discovery_radius
	)
	var block: Vector4 = cornfield_blocks[0] if not cornfield_blocks.is_empty() else Vector4(86.0, -66.0, 12.0, 14.0)
	_add_discovery_area(
		"CornfieldDiscovery",
		"Harvested Cornfield",
		Vector3(block.x, _height_at(block.x, block.y) + landmark_discovery_height * 0.8, block.y),
		landmark_discovery_radius
	)
	var log_spot: Vector2 = _driftwood_spots[0] if not _driftwood_spots.is_empty() else Vector2(0.0, -20.0)
	_add_discovery_area(
		"DriftwoodBendDiscovery",
		"Driftwood Bend",
		Vector3(log_spot.x, _height_at(log_spot.x, log_spot.y) + 5.0, log_spot.y),
		18.0
	)

func _add_discovery_area(node_name: String, display_name: String, centre: Vector3, radius: float) -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = sphere

	var area := Area3D.new()
	area.name = node_name
	area.collision_layer = 0
	area.collision_mask = 1
	area.position = centre
	area.add_child(collision)
	area.body_entered.connect(_on_discovery_body_entered.bind(display_name, centre))
	add_child(area)

func _on_discovery_body_entered(body: Node3D, display_name: String, centre: Vector3) -> void:
	if not body is CharacterBody3D or _discovered.has(display_name):
		return
	_discovered[display_name] = true
	landmark_discovered.emit(display_name, centre)

## Twelve Platte River forage pickups: waste corn kernels in the harvested fields,
## prairie snails and aquatic insects along the sandbar wet edges, and sedge tubers
## in the shallow backwater channels.
func _place_forage_pickups() -> void:
	var placements: Array[Dictionary] = []

	# Waste corn kernels: inside harvested cornfield patches.
	var corn_ratios := [0.08, 0.28, 0.48, 0.68, 0.88]
	for index in corn_ratios.size():
		var ratio: float = corn_ratios[index]
		var spot := _cornfield_patch_at(ratio)
		placements.append({
			"id": "platte_forage_corn_%d" % (index + 1),
			"name": "Waste Corn Kernels",
			"kind": ForagePickup.Kind.CORN,
			"pos": spot + Vector2(0.7, -0.5),
		})

	# Prairie snails and aquatic insects: wet edges of the sandbar islands.
	var edge_total := _sandbar_edges.size()
	var edge_count := mini(edge_total, 4)
	for index in edge_count:
		var edge: Vector2 = _sandbar_edges[(index * edge_total) / edge_count]
		var is_snail := index % 2 == 0
		placements.append({
			"id": "platte_forage_%s_%d" % ["snail" if is_snail else "insect", index + 1],
			"name": "Prairie Snail" if is_snail else "Aquatic Insect",
			"kind": ForagePickup.Kind.PRAIRIE_SNAIL if is_snail else ForagePickup.Kind.AQUATIC_INSECT,
			"pos": edge + Vector2(0.0, 0.6),
		})

	# Sedge tubers: shallow backwater edges of the side channels.
	if channel_offsets.size() > 1:
		for index in 3:
			var channel_index := mini(1 + index, channel_offsets.size() - 1)
			var z := -55.0 + float(index) * 60.0
			var centre := _channel_center(channel_index, z)
			placements.append({
				"id": "platte_forage_sedge_%d" % (index + 1),
				"name": "Sedge Tuber",
				"kind": ForagePickup.Kind.SEDGE_TUBER,
				"pos": Vector2(centre + channel_width * 0.42, z),
			})

	if placements.size() != FORAGE_PICKUP_TOTAL:
		push_warning("PlatteRiverVista: expected %d forage pickups, placed %d" % [
			FORAGE_PICKUP_TOTAL, placements.size(),
		])
	for placement in placements:
		_add_forage_pickup(
			placement["id"] as String,
			placement["name"] as String,
			placement["kind"] as int,
			placement["pos"] as Vector2
		)

## A cornfield patch centre at a fraction through the placed patches, so the five
## corn pickups spread across the whole floodplain instead of one field.
func _cornfield_patch_at(ratio: float) -> Vector2:
	if _cornfield_patch_centers.is_empty():
		if cornfield_blocks.is_empty():
			return Vector2(86.0, -66.0)
		var fallback: Vector4 = cornfield_blocks[0]
		return Vector2(fallback.x, fallback.y)
	var index := clampi(int(round(ratio * float(_cornfield_patch_centers.size() - 1))), 0,
		_cornfield_patch_centers.size() - 1)
	return _cornfield_patch_centers[index]

func _add_forage_pickup(pickup_id: String, display_name: String, kind: int, spot: Vector2) -> void:
	var height := maxf(_height_at(spot.x, spot.y), water_level + 0.06)
	var pickup := ForagePickup.new()
	pickup.name = "Forage_%s" % pickup_id
	pickup.pickup_id = pickup_id
	pickup.display_name = display_name
	pickup.kind = kind
	pickup.pickup_radius = forage_pickup_radius
	pickup.position = Vector3(spot.x, height, spot.y)
	add_child(pickup)

## Brings the companions already in GameState.flock_count along for the arrival,
## gliding in beside the player instead of being re-recruited at this stop.
func _spawn_companions() -> void:
	var count := mini(GameState.flock_count, 3)
	if count <= 0:
		return
	var scene := load(COMPANION_SCENE_PATH) as PackedScene
	if scene == null:
		push_warning("PlatteRiverVista: missing companion scene %s" % COMPANION_SCENE_PATH)
		return
	var origin := Vector3(0.0, 16.0, -104.0)
	var heading := PI
	var player := get_node_or_null("../Player") as Node3D
	if player != null:
		origin = player.global_position
		heading = player.global_rotation.y
	var slots := [
		CompanionBird.LEFT_BACK_SLOT,
		CompanionBird.RIGHT_BACK_SLOT,
		CompanionBird.REAR_WING_SLOT,
	]
	var basis := Basis(Vector3.UP, heading)
	for index in count:
		var companion := scene.instantiate() as CompanionBird
		if companion == null:
			continue
		var slot: Vector3 = slots[index % slots.size()]
		companion.companion_id = "PlatteFlock%d" % (index + 1)
		companion.slot = slot
		companion.starts_in_flock = true
		companion.position = origin + basis * slot
		companion.rotation.y = heading
		add_child(companion)

func _add_multimesh(node_name: String, model_path: String, transforms: Array[Transform3D], cast_shadow: bool) -> void:
	if transforms.is_empty():
		return
	var mesh := _merge_scene_meshes(model_path)
	if mesh == null:
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])

	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	add_child(instance)

func _instantiate_model(model_path: String) -> Node3D:
	if not ResourceLoader.exists(model_path, "PackedScene"):
		push_warning("PlatteRiverVista: missing model %s" % model_path)
		return null
	var scene := load(model_path) as PackedScene
	if scene == null:
		push_warning("PlatteRiverVista: model is not a PackedScene: %s" % model_path)
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		push_warning("PlatteRiverVista: model root is not a Node3D: %s" % model_path)
	return instance

## Flattens a multi-mesh GLB into one mesh so a single MultiMesh can draw it.
func _merge_scene_meshes(model_path: String) -> ArrayMesh:
	var root := _instantiate_model(model_path)
	if root == null:
		return null
	var merged := ArrayMesh.new()
	_append_meshes(root, Transform3D.IDENTITY, merged)
	root.free()
	if merged.get_surface_count() == 0:
		push_warning("PlatteRiverVista: model has no meshes: %s" % model_path)
		return null
	return merged

func _append_meshes(node: Node3D, parent_transform: Transform3D, merged: ArrayMesh) -> void:
	var transform := parent_transform * node.transform
	if node is MeshInstance3D:
		var source := node as MeshInstance3D
		var mesh := source.mesh
		if mesh != null:
			for surface_index in mesh.get_surface_count():
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				surface.append_from(mesh, surface_index, transform)
				var material := source.material_override
				if material == null:
					material = mesh.surface_get_material(surface_index)
				if material != null:
					surface.set_material(material)
				surface.commit(merged)
	for child in node.get_children():
		if child is Node3D:
			_append_meshes(child, transform, merged)
