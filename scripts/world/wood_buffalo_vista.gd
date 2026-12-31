class_name WoodBuffaloVista
extends Node3D

## Cozy low-poly landing vista for the Whooping Crane's Wood Buffalo stopover.
##
## Everything is generated in code from the exported tuning values below, so the
## whole vista stays one editable node in the flight scene: gently rolling marsh
## shelves and dry spruce/tamarack ridges, a shallow tinted water plane with a
## winding river bend, scattered wetland props and the crane nest landmark.
##
## Gameplay is untouched: props are visual-only, the terrain collider only sits
## below the flight corridor, and nothing here changes the player, camera, wind
## currents, thermals or goal ring.

const MODEL_SPRUCE: String = "res://assets/models/spruce_tree.glb"
const MODEL_TAMARACK: String = "res://assets/models/tamarack_tree.glb"
const MODEL_CATTAILS: String = "res://assets/models/cattails.glb"
const MODEL_ROCK: String = "res://assets/models/marsh_rock.glb"
const MODEL_DRIFTWOOD: String = "res://assets/models/driftwood_log.glb"
const MODEL_NEST: String = "res://assets/models/crane_nest_mound.glb"

## Spawn plus goal-ring stopovers, in world XZ. Tall props keep clear of this line.
const FLIGHT_CORRIDOR := [
	Vector2(0.0, 0.0),
	Vector2(0.0, -40.0),
	Vector2(30.0, -72.0),
	Vector2(-20.0, -96.0),
]

const MUD_DEEP: Color = Color(0.18, 0.19, 0.15)
const MUD_SHALLOW: Color = Color(0.31, 0.31, 0.21)
const WET_GRASS: Color = Color(0.30, 0.38, 0.21)
const DRY_GRASS: Color = Color(0.47, 0.47, 0.28)
const STONY_GRASS: Color = Color(0.36, 0.36, 0.30)

@export_group("Terrain")
## Width and depth of the generated terrain, in metres.
@export var terrain_size: float = 240.0
## Grid resolution; each cell becomes two flat-shaded triangles.
@export var terrain_cells: int = 72
## Water surface height. Terrain below it reads as submerged muskeg.
@export var water_level: float = -0.45
## Lowest marsh basin height.
@export var marsh_floor: float = -0.32
## Height of the flat landing shelf the bird spawns over.
@export var landing_height: float = -0.06
## Radius of the flat landing shelf around the spawn point.
@export var spawn_flat_radius: float = 13.0
## Ceiling for generated terrain, kept low so ridges never block the corridor.
@export var max_terrain_height: float = 1.1
## Rolling marsh relief, and how much hummocky detail dry ridges get.
@export var marsh_relief: float = 0.26
@export var hummock_relief: float = 0.18
## Dry ridges as (x, z, radius, peak height); trees cluster on these.
@export var ridges: PackedVector4Array = PackedVector4Array([
	Vector4(-36.0, -16.0, 20.0, 0.62),
	Vector4(38.0, -30.0, 22.0, 0.58),
	Vector4(-32.0, 30.0, 17.0, 0.50),
	Vector4(32.0, 34.0, 16.0, 0.48),
	Vector4(-58.0, -92.0, 28.0, 0.70),
	Vector4(58.0, -84.0, 26.0, 0.62),
	Vector4(6.0, -132.0, 30.0, 0.55),
	Vector4(16.0, -30.0, 9.0, 0.22),
	Vector4(-16.0, -56.0, 10.0, 0.26),
	Vector4(-10.0, -20.0, 8.0, 0.18),
])

@export_group("River")
## Half-width of the winding channel, and how deep it cuts below the water line.
@export var river_width: float = 10.0
@export var river_depth: float = 0.8
@export var river_amplitude: float = 22.0
@export var river_frequency: float = 0.022
@export var river_phase: float = 60.0
@export var river_offset: float = 10.0

@export_group("Water")
## Extent of the water plane, larger than the terrain so it reaches the fog.
@export var water_size: float = 460.0
@export var water_tint: Color = Color(0.20, 0.37, 0.39, 0.82)
@export var water_metallic: float = 0.45
@export var water_roughness: float = 0.08

@export_group("Scatter")
@export var scatter_seed: int = 20241207
## Jittered grid spacing for each prop type, in metres.
@export var tree_spacing: float = 4.5
@export var cattail_spacing: float = 2.4
@export var rock_spacing: float = 9.0
@export var driftwood_spacing: float = 9.0
## Chance a candidate grid cell spawns a prop.
@export var tree_chance: float = 0.65
@export var cattail_chance: float = 0.35
@export var rock_chance: float = 0.5
@export var driftwood_chance: float = 0.6
## Hard caps so the vista stays light.
@export var max_trees: int = 120
@export var max_cattails: int = 420
@export var max_rocks: int = 22
@export var max_driftwood: int = 12
## Random scale range applied per instance.
@export var tree_scale: Vector2 = Vector2(0.75, 1.35)
@export var cattail_scale: Vector2 = Vector2(0.8, 1.7)
@export var rock_scale: Vector2 = Vector2(0.6, 1.3)
@export var driftwood_scale: Vector2 = Vector2(0.8, 1.3)
## Trees need dry ground this far above the water line.
@export var tree_min_dryness: float = 0.35
## Tall props stay at least this far from the flight corridor.
@export var tree_corridor_clearance: float = 20.0

@export_group("Landmark")
## XZ of the crane nest mound, on the marsh flat just ahead of the spawn.
@export var nest_position: Vector2 = Vector2(6.5, -11.0)
@export var nest_scale: float = 1.2
@export var nest_yaw_deg: float = -28.0
## Radius of the shallow flat the nest sits on.
@export var nest_flat_radius: float = 7.0
## Nest flat height, relative to the water line.
@export var nest_flat_above_water: float = 0.32

var _rolling := FastNoiseLite.new()
var _hummocks := FastNoiseLite.new()
var _species := FastNoiseLite.new()

func _ready() -> void:
	_configure_noise()
	_build_terrain()
	_build_water()
	_populate()

func _configure_noise() -> void:
	_rolling.seed = scatter_seed
	_rolling.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_rolling.frequency = 0.012
	_rolling.fractal_octaves = 2

	_hummocks.seed = scatter_seed + 1
	_hummocks.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hummocks.frequency = 0.09
	_hummocks.fractal_octaves = 2

	_species.seed = scatter_seed + 2
	_species.frequency = 0.035

## Terrain height at a world XZ, shared by the mesh, the collider and prop placement.
func _height_at(x: float, z: float) -> float:
	var ridge_weight := 0.0
	var ridge_peak := marsh_floor
	var wobble := 1.0 + _hummocks.get_noise_2d(x, z) * 0.35
	for blob in ridges:
		var distance := Vector2(x - blob.x, z - blob.y).length()
		if distance < blob.z * wobble:
			var weight := smoothstep(0.0, 1.0, 1.0 - distance / (blob.z * wobble))
			if weight > ridge_weight:
				ridge_weight = weight
				ridge_peak = blob.w

	var height := lerpf(marsh_floor, ridge_peak, ridge_weight)
	height += _rolling.get_noise_2d(x, z) * marsh_relief
	height += _hummocks.get_noise_2d(x, z) * hummock_relief * ridge_weight

	var river_x := river_offset + river_amplitude * sin((z + river_phase) * river_frequency)
	var river_cut := 1.0 - smoothstep(river_width * 0.5, river_width, absf(x - river_x))
	height = lerpf(height, water_level - river_depth, river_cut)

	var spawn_blend := 1.0 - smoothstep(spawn_flat_radius * 0.55, spawn_flat_radius, Vector2(x, z).length())
	height = lerpf(height, landing_height, spawn_blend)
	var nest_flat := water_level + nest_flat_above_water
	var nest_blend := 1.0 - smoothstep(nest_flat_radius * 0.5, nest_flat_radius, (Vector2(x, z) - nest_position).length())
	height = lerpf(height, nest_flat, nest_blend)

	return clampf(height, water_level - 1.6, max_terrain_height)

## Distance from a world XZ to the flight corridor polyline.
func _corridor_distance(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var closest := INF
	for i in FLIGHT_CORRIDOR.size() - 1:
		var start: Vector2 = FLIGHT_CORRIDOR[i]
		var end: Vector2 = FLIGHT_CORRIDOR[i + 1]
		var candidate := Geometry2D.get_closest_point_to_segment(point, start, end)
		closest = minf(closest, point.distance_to(candidate))
	return closest

func _build_terrain() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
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
	material.roughness = 0.95
	material.metallic = 0.0
	# Normals are authored per triangle, so winding never hides a slope.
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
	var colour := MUD_DEEP
	var submerged := water_level - height
	if submerged > 0.0:
		colour = MUD_DEEP.lerp(MUD_SHALLOW, clampf(1.0 - submerged / 0.9, 0.0, 1.0))
	else:
		var dryness := clampf((height - water_level) / 0.9, 0.0, 1.0)
		colour = WET_GRASS.lerp(DRY_GRASS, dryness)
		if normal_y < 0.86:
			colour = colour.lerp(STONY_GRASS, clampf((0.86 - normal_y) / 0.35, 0.0, 1.0) * 0.7)
	# Deterministic per-facet tint keeps the low-poly patchwork from looking uniform.
	var facet := fmod(absf(sin(x * 12.9898 + z * 78.233) * 43758.5453), 1.0)
	return colour.lightened((facet - 0.5) * 0.07)

func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(water_size, water_size)

	var material := StandardMaterial3D.new()
	material.albedo_color = water_tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.metallic = water_metallic
	material.roughness = water_roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = plane
	water.material_override = material
	water.position = Vector3(0.0, water_level, 0.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

func _populate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed
	_place_trees()
	_place_cattails(rng)
	_place_rocks(rng)
	_place_driftwood(rng)
	_place_nest()

func _place_trees() -> void:
	var spruce: Array[Transform3D] = []
	var tamarack: Array[Transform3D] = []
	for transform in tree_slots():
		var origin := transform.origin
		if _species.get_noise_2d(origin.x, origin.z) > 0.0:
			tamarack.append(transform)
		else:
			spruce.append(transform)

	_add_multimesh("SpruceTrees", MODEL_SPRUCE, spruce, true)
	_add_multimesh("TamarackTrees", MODEL_TAMARACK, tamarack, true)

## Every accepted tree slot: dry ridge ground, clear of the spawn and flight corridor,
## with per-instance scale, yaw and a slight lean. Deterministic for a given seed.
func tree_slots() -> Array[Transform3D]:
	var slots: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed
	var half := terrain_size * 0.5 - tree_spacing
	var x := -half
	while x <= half and slots.size() < max_trees:
		var z := -half
		while z <= half and slots.size() < max_trees:
			var px := x + rng.randf_range(-tree_spacing * 0.45, tree_spacing * 0.45)
			var pz := z + rng.randf_range(-tree_spacing * 0.45, tree_spacing * 0.45)
			z += tree_spacing
			if rng.randf() > tree_chance:
				continue
			var height := _height_at(px, pz)
			if height < water_level + tree_min_dryness:
				continue
			if Vector2(px, pz).length() < spawn_flat_radius + 6.0:
				continue
			if _corridor_distance(px, pz) < tree_corridor_clearance:
				continue
			var scale := rng.randf_range(tree_scale.x, tree_scale.y)
			var basis := Basis.from_euler(Vector3(
				rng.randf_range(-0.05, 0.05),
				rng.randf_range(0.0, TAU),
				rng.randf_range(-0.05, 0.05)
			)).scaled(Vector3.ONE * scale)
			slots.append(Transform3D(basis, Vector3(px, height - 0.12, pz)))
		x += tree_spacing
	return _thin(slots, max_trees, rng)

func _place_cattails(rng: RandomNumberGenerator) -> void:
	var candidates: Array[Transform3D] = []
	var half := terrain_size * 0.5 - cattail_spacing
	var x := -half
	while x <= half:
		var z := -half
		while z <= half:
			var px := x + rng.randf_range(-cattail_spacing * 0.5, cattail_spacing * 0.5)
			var pz := z + rng.randf_range(-cattail_spacing * 0.5, cattail_spacing * 0.5)
			z += cattail_spacing
			if rng.randf() > cattail_chance:
				continue
			var height := _height_at(px, pz)
			# Reeds grow in the shallows either side of the water line.
			if height < water_level - 0.5 or height > water_level + 0.25:
				continue
			var scale := rng.randf_range(cattail_scale.x, cattail_scale.y)
			var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * scale)
			candidates.append(Transform3D(basis, Vector3(px, height - 0.05, pz)))
		x += cattail_spacing

	_add_multimesh("Cattails", MODEL_CATTAILS, _thin(candidates, max_cattails, rng), false)

func _place_rocks(rng: RandomNumberGenerator) -> void:
	var candidates: Array[Transform3D] = []
	var half := terrain_size * 0.5 - rock_spacing
	var x := -half
	while x <= half:
		var z := -half
		while z <= half:
			var px := x + rng.randf_range(-rock_spacing * 0.5, rock_spacing * 0.5)
			var pz := z + rng.randf_range(-rock_spacing * 0.5, rock_spacing * 0.5)
			z += rock_spacing
			if rng.randf() > rock_chance:
				continue
			var height := _height_at(px, pz)
			if height < water_level - 0.25 or height > water_level + 0.55:
				continue
			if Vector2(px, pz).length() < spawn_flat_radius * 0.7:
				continue
			var scale := rng.randf_range(rock_scale.x, rock_scale.y)
			var basis := Basis.from_euler(Vector3(
				rng.randf_range(-0.08, 0.08),
				rng.randf_range(0.0, TAU),
				rng.randf_range(-0.08, 0.08)
			)).scaled(Vector3.ONE * scale)
			candidates.append(Transform3D(basis, Vector3(px, height - 0.18, pz)))
		x += rock_spacing

	_add_multimesh("MarshRocks", MODEL_ROCK, _thin(candidates, max_rocks, rng), true)

func _place_driftwood(rng: RandomNumberGenerator) -> void:
	var candidates: Array[Transform3D] = []
	var half := terrain_size * 0.5 - driftwood_spacing
	var x := -half
	while x <= half:
		var z := -half
		while z <= half:
			var px := x + rng.randf_range(-driftwood_spacing * 0.5, driftwood_spacing * 0.5)
			var pz := z + rng.randf_range(-driftwood_spacing * 0.5, driftwood_spacing * 0.5)
			z += driftwood_spacing
			if rng.randf() > driftwood_chance:
				continue
			var height := _height_at(px, pz)
			# Logs wash up on the shoreline banks, not in open water.
			if height < water_level + 0.02 or height > water_level + 0.8:
				continue
			if Vector2(px, pz).length() < spawn_flat_radius * 0.6:
				continue
			var scale := rng.randf_range(driftwood_scale.x, driftwood_scale.y)
			# The log is authored lying along X; yaw it and roll it slightly so
			# washed-up logs do not all sit the same way.
			var yaw := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			var roll := Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
			var basis := (yaw * roll).scaled(Vector3.ONE * scale)
			candidates.append(Transform3D(basis, Vector3(px, height + 0.26 * scale, pz)))
		x += driftwood_spacing

	_add_multimesh("Driftwood", MODEL_DRIFTWOOD, _thin(candidates, max_driftwood, rng), true)

## Keeps a uniformly random subset when more candidates pass than the cap allows,
## so a dense scatter thins out evenly instead of filling the first grid rows.
func _thin(candidates: Array[Transform3D], limit: int, rng: RandomNumberGenerator) -> Array[Transform3D]:
	if candidates.size() <= limit:
		return candidates
	for i in limit:
		var j := rng.randi_range(i, candidates.size() - 1)
		var swap := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap
	return candidates.slice(0, limit)

func _place_nest() -> void:
	var model := _instantiate_model(MODEL_NEST)
	if model == null:
		return
	model.name = "CraneNestMound"
	var height := _height_at(nest_position.x, nest_position.y)
	model.transform = Transform3D(
		Basis(Vector3.UP, deg_to_rad(nest_yaw_deg)).scaled(Vector3.ONE * nest_scale),
		Vector3(nest_position.x, height - 0.08, nest_position.y)
	)
	add_child(model)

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
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func _instantiate_model(model_path: String) -> Node3D:
	if not ResourceLoader.exists(model_path, "PackedScene"):
		push_warning("WoodBuffaloVista: missing model %s" % model_path)
		return null
	var scene := load(model_path) as PackedScene
	if scene == null:
		push_warning("WoodBuffaloVista: model is not a PackedScene: %s" % model_path)
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		push_warning("WoodBuffaloVista: model root is not a Node3D: %s" % model_path)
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
		push_warning("WoodBuffaloVista: model has no meshes: %s" % model_path)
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
