class_name PlatteRiverVista
extends Node3D

## Cozy low-poly landing vista for the Whooping Crane's Platte River stopover.
##
## Everything is generated in code from the exported tuning values below: a wide,
## gently sloped braided river valley with a dry ochre sand bed, shallow winding
## channels, braided sandbar islands, riparian cottonwood groves along the outer
## banks, harvested cornfield margins on the floodplain and washed-up driftwood
## perches along the waterline. The vista also lays out the stop's forage pickups,
## landmark discoveries and the companion birds carried over from GameState, plus
## the ambient wildlife: roosting sandhill crane flocks in the shallows and small
## deer groups grazing at the cottonwood groves.
##
## The scene owns the warm golden-amber sunset lighting; the vista itself only
## builds the ground, water and props. Scattered props are visual-only except the
## sandbars (landable terrain colliders), the driftwood logs (their own collision
## layer) and the landmark structures (E perches on their decks), so flight, camera
## and the ground probe stay predictable.

## Fired the first time the bird flies close to a Platte River landmark.
signal landmark_discovered(display_name: String, world_position: Vector3)

const MODEL_SANDBAR: String = "res://assets/models/platte_sandbar.glb"
const MODEL_COTTONWOOD: String = "res://assets/models/platte_cottonwood.glb"
const MODEL_CORNFIELD: String = "res://assets/models/platte_cornfield.glb"
const MODEL_DRIFTWOOD: String = "res://assets/models/platte_driftwood.glb"
const MODEL_PARK_SIGN: String = "res://assets/models/park_sign.glb"
## Companion birds carried over from GameState.flock_count.
const COMPANION_SCENE_PATH: String = "res://scenes/world/companion_bird.tscn"

## Route index of the Platte River Stopover in the Whooping Crane flyway.
const PLATTE_STOP_INDEX: int = 1
## The sandbars are landable terrain; the driftwood logs use their own layer so
## the ground probe never auto-lands on a thin log.
const LAYER_TERRAIN: int = 1
const LAYER_DRIFTWOOD: int = 8
## Local height of the dry sand crown in platte_sandbar.glb (the SandbarSand mesh,
## above the flat SandbarWetEdge apron), used to seat the night roost on a bar.
const SANDBAR_CROWN_TOP: float = 0.42
## Local height of the log's moss crown in platte_driftwood.glb, used to seat the
## night roost perch on the wood instead of a metre above it.
const DRIFTWOOD_LOG_TOP: float = 0.67
## Weathered-wood palette for the landmark structures, in the stop's dry gold and
## shadowed timber tones.
const WOOD_WALL: Color = Color(0.40, 0.31, 0.22)
const WOOD_DECK: Color = Color(0.47, 0.35, 0.24)
const WOOD_FRAME: Color = Color(0.34, 0.26, 0.18)
const WOOD_SHADOW: Color = Color(0.15, 0.12, 0.09)
## Deck heights of the landmark structures, measured to the top of each walking
## surface so a perch origin lands exactly on it. The entrance sign's crossbeam is
## flat at local y 2.02 in park_sign.glb.
const BLIND_DECK_HEIGHT: float = 2.78
const TOWER_DECK_HEIGHT: float = 4.80
const TRESTLE_DECK_HEIGHT: float = 3.56
const PARK_SIGN_CROSSBEAM_TOP: float = 2.02
## Where the night roost log is bedded (XZ, snapped to the nearest braided bar) and
## how far it is scaled up from the washed-up driftwood prop.
const NIGHT_ROOST_SPOT: Vector2 = Vector2(50.0, 60.0)
const NIGHT_ROOST_SCALE: float = 1.25
## The four corners of a square footprint, used to lay out posts and railings.
const PROP_CORNERS: Array[Vector2] = [
	Vector2(-1.0, -1.0),
	Vector2(1.0, -1.0),
	Vector2(-1.0, 1.0),
	Vector2(1.0, 1.0),
]
## Total forage pickups at this stopover; matches the HUD's Forage: 0 / 12.
const FORAGE_PICKUP_TOTAL: int = 12

const SAND_DRY: Color = Color(0.80, 0.66, 0.45)
const SAND_WET: Color = Color(0.60, 0.49, 0.33)
const SAND_DAMP: Color = Color(0.50, 0.41, 0.28)
const RIVERBED: Color = Color(0.42, 0.35, 0.25)
const DRY_BANK: Color = Color(0.58, 0.52, 0.31)
const GRASS_BANK: Color = Color(0.42, 0.45, 0.23)
const STONY_SAND: Color = Color(0.55, 0.48, 0.36)
## Prairie skirt palette: sun-bleached gold and dry sage on the horizon hills, and
## the scene's golden sunset fog colour they fade into.
const PRAIRIE_GOLD: Color = Color(0.71, 0.59, 0.30)
const PRAIRIE_SAGE: Color = Color(0.45, 0.45, 0.26)
const HORIZON_FOG: Color = Color(0.96, 0.68, 0.40)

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
## The braided channels close into dry prairie over the last stretch before the
## north and south map edges, and the ground lifts there, so the valley ends on a
## solid dry rim for the horizon hills to grow out of instead of on open water.
@export var edge_close_begin: float = 104.0
@export var edge_close_rise: float = 1.2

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
## Per-bar stretch along the bar's own long axis (X), across it (Z) and vertically,
## so no two islands are the same loaf of sand.
@export var sandbar_long_jitter: Vector2 = Vector2(0.82, 1.30)
@export var sandbar_wide_jitter: Vector2 = Vector2(0.78, 1.14)
@export var sandbar_vertical_jitter: Vector2 = Vector2(0.80, 1.25)
## How far each bar turns its long axis to follow the channel flow (0 = random,
## 1 = fully along the water) and the random yaw wobble added on top, in radians.
@export_range(0.0, 1.0) var sandbar_flow_follow: float = 0.72
@export var sandbar_yaw_jitter: float = 0.5
## Vertical offset from the sampled ground, in metres: negative beds the wet rim
## into the sand, positive perches the bar a little higher above the water.
@export var sandbar_elevation: Vector2 = Vector2(-0.10, 0.07)

@export_group("Horizon Hills")
## How far the prairie skirt reaches past the map edge, in metres. It has to run
## further than the scene fog so its rim is always swallowed by the sunset haze.
@export var horizon_extent: float = 900.0
## Rings of quads between the map edge and the skirt rim; facets grow with distance.
@export var horizon_rings: int = 22
## Distance over which the rolling hills ease up out of the valley rim.
@export var horizon_ramp: float = 190.0
## Average rise of the horizon hills above the valley rim, and the amplitude of the
## noise that rolls them up and down.
@export var horizon_rise: float = 9.0
@export var horizon_relief: float = 15.0
## How strongly the far hills are tinted toward the golden sunset fog, 0..1.
@export_range(0.0, 1.0) var horizon_fog_blend: float = 0.85

@export_group("Water")
## The shallow channel surface is a grid so only flooded cells are drawn.
@export var water_cells: int = 120
@export var water_tint: Color = Color(0.33, 0.43, 0.44, 0.78)
@export var water_metallic: float = 0.38
@export var water_roughness: float = 0.06
## Depth over which the water surface fades out at the shoreline, in metres, so the
## channels meet the wet sand on a soft edge instead of a stair-stepped grid rim.
@export var water_edge_fade: float = 0.30
## Height above the water line over which the sand dries out, in metres: a damp rim
## darkens the sand at the shoreline and eases it into the dry bed.
@export var wet_edge_band: float = 0.32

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

@export_group("Driftwood Logs")
## Washed-up logs along the sandbar edges. They are scenery on their own collision
## layer, so the ground probe never auto-lands on a thin log.
@export var driftwood_count: int = 8
@export var driftwood_scale: Vector2 = Vector2(0.9, 1.4)

@export_group("Landmark Perches")
## Distance at which a landmark deck advertises its "[E] Perch: ..." prompt.
@export var landmark_perch_radius: float = 16.0
## Extra stamina regeneration multiplier while resting on a landmark deck.
@export var landmark_perch_stamina: float = 2.6

@export_group("Wildlife")
## Roosting sandhill crane flocks at the shallow sandbar edges: one flock per
## entry, clamped to 4-12 birds, standing in water just over their feet.
@export var crane_flock_sizes: PackedInt32Array = PackedInt32Array([9, 6, 11, 5])
@export var crane_scale: Vector2 = Vector2(0.92, 1.08)
@export var crane_roost_spread: float = 2.2
## How far under the water line the cranes' feet stand, in metres.
@export var crane_wade_depth: float = 0.07
## Grazing deer groups at the cottonwood groves: one group per entry, clamped
## to 2-4 animals.
@export var deer_herd_counts: PackedInt32Array = PackedInt32Array([3, 2, 4])
@export var deer_scale: Vector2 = Vector2(0.92, 1.06)
@export var deer_spread: float = 4.5
@export var wildlife_seed: int = 9317

@export_group("Landmarks")
## How close the bird must fly to a landmark to discover it, in metres.
@export var landmark_discovery_radius: float = 24.0
@export var landmark_discovery_height: float = 7.0

@export_group("Forage")
## How close the bird must come (skimming, walking or landing) to collect one.
@export var forage_pickup_radius: float = 2.2

var _rolling := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
## (x, z, radius, height) of every braided sandbar hump, built once in _ready.
var _bars: PackedVector4Array = PackedVector4Array()
var _sandbar_spots: PackedVector2Array = PackedVector2Array()
## Dry-sand crown height of each placed bar, parallel to _sandbar_spots.
var _sandbar_tops: PackedFloat32Array = PackedFloat32Array()
var _sandbar_edges: PackedVector2Array = PackedVector2Array()
var _driftwood_spots: PackedVector2Array = PackedVector2Array()
var _cornfield_patch_centers: PackedVector2Array = PackedVector2Array()
var _discovered: Dictionary = {}
## One shared material per weathered-wood tone, keyed by colour.
var _prop_materials: Dictionary = {}

func _ready() -> void:
	GameState.begin_stop(PLATTE_STOP_INDEX)
	# The HUD connects to GameState in its own _ready, so the arrival banner waits
	# one idle frame until every sibling node is listening.
	call_deferred("_announce_arrival")
	_configure_noise()
	_configure_bars()
	_build_terrain()
	_build_horizon_hills()
	_build_water()
	_place_sandbars()
	_place_cottonwood_groves()
	_place_cornfields()
	_place_driftwood_perches()
	_place_wildlife()
	_place_landmark_perches()
	_place_landmarks()
	_place_forage_pickups()
	_place_companion_birds()
	_spawn_companions()

func _announce_arrival() -> void:
	GameState.announce_stop_arrival()

func _configure_noise() -> void:
	_rolling.seed = 20241209
	_rolling.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_rolling.frequency = 0.014
	_rolling.fractal_octaves = 2
	# Wide, slow swells for the rolling horizon hills past the map edge.
	_hills.seed = 20241215
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = 0.0045
	_hills.fractal_type = FastNoiseLite.FRACTAL_FBM
	_hills.fractal_octaves = 2

## Braided sandbar humps between neighbouring channels. They are precomputed so
## the terrain mesh, the water mesh and prop placement all read the same bars.
func _configure_bars() -> void:
	_bars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241210
	# Bars stay inside the open channel stretch, clear of the closing shoulders.
	var limit := maxf(edge_close_begin - 6.0, 20.0)
	var z := -limit
	while z <= limit:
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
	# The valley closes into dry prairie before its north and south ends, so the
	# channels never run off the edge of the map as open water.
	var closing := smoothstep(edge_close_begin, terrain_size * 0.5, absf(z))

	# Braided islands: raised sand humps that sit just above the water line.
	for bar: Vector4 in _bars:
		var distance := Vector2(x - bar.x, (z - bar.y) * 1.9).length()
		var lift := 1.0 - smoothstep(bar.z * 0.45, bar.z, distance)
		if lift > 0.0:
			height = maxf(height, water_level + bar.w * lift)

	# Raised after the humps so a bar near the closing shoulder rides up with it.
	height += edge_close_rise * closing

	# Channels cut last so they stay open water even through a sandbar edge.
	var carve := _channel_mask(x, z) * (1.0 - closing)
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
	_add_shaded_triangle(surface, faces, a, b, c, normal, colour)

## Flat-shaded facet with an explicit normal and colour, shared by the valley grid
## and the horizon hills so both meshes shade and collide the same way.
func _add_shaded_triangle(
	surface: SurfaceTool,
	faces: PackedVector3Array,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	normal: Vector3,
	colour: Color
) -> void:
	for vertex: Vector3 in [a, b, c]:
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
	elif height < water_level + wet_edge_band:
		# The damp rim dries out over `wet_edge_band`, so the shoreline reads as a
		# soft wet-to-dry gradient instead of a hard colour step.
		var wet := smoothstep(0.0, maxf(wet_edge_band, 0.01), height - water_level)
		colour = SAND_DAMP.lerp(SAND_WET, minf(wet * 2.0, 1.0))
		colour = colour.lerp(SAND_DRY, maxf(wet * 2.0 - 1.0, 0.0))
	elif height > water_level + 0.45:
		var green := clampf((height - water_level - 0.45) / 1.2, 0.0, 1.0)
		colour = DRY_BANK.lerp(GRASS_BANK, green)
	if normal_y < 0.85:
		colour = colour.lerp(STONY_SAND, clampf((0.85 - normal_y) / 0.4, 0.0, 1.0) * 0.5)
	# Deterministic per-facet tint keeps the low-poly sand from looking uniform.
	var facet := fmod(absf(sin(x * 12.9898 + z * 78.233) * 43758.5453), 1.0)
	return colour.lightened((facet - 0.5) * 0.06)

## Distance from a world XZ out to the nearest edge of the playable map square.
## Negative inside the map, positive on the horizon skirt.
func _edge_distance(x: float, z: float) -> float:
	return maxf(absf(x), absf(z)) - terrain_size * 0.5

## Height of the prairie skirt: it leaves the valley rim at exactly the terrain's
## own edge height, then rolls up into low hills as it runs out into the fog.
func _horizon_height(x: float, z: float) -> float:
	var edge := maxf(_edge_distance(x, z), 0.0)
	var rise := smoothstep(0.0, horizon_ramp, edge)
	var swell := (_hills.get_noise_2d(x, z) * 0.5 + 0.5) * horizon_relief
	return _height_at(x, z) + rise * (horizon_rise + swell)

## Dry prairie gold and sage, warmed by the sunset and blended into the golden fog
## as the hills run further from the valley.
func _horizon_colour(point: Vector3) -> Color:
	var edge := maxf(_edge_distance(point.x, point.z), 0.0)
	var dry := clampf(_hills.get_noise_2d(point.x + 320.0, point.z - 210.0) * 0.5 + 0.5, 0.0, 1.0)
	var colour := PRAIRIE_SAGE.lerp(PRAIRIE_GOLD, dry)
	colour = colour.lightened(clampf(point.y / 90.0, 0.0, 0.16))
	var facet := fmod(absf(sin(point.x * 12.9898 + point.z * 78.233) * 43758.5453), 1.0)
	colour = colour.lightened((facet - 0.5) * 0.05)
	var blend := smoothstep(0.0, horizon_extent * 0.55, edge) * horizon_fog_blend
	return colour.lerp(HORIZON_FOG, blend)

## The map edge sampled at the terrain grid's own spacing, walked once around the
## square, so the skirt's inner ring lands exactly on the valley's boundary vertices.
func _map_edge_points(cells: int, step: float, half: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in cells:
		points.append(Vector2(-half + float(index) * step, -half))
	for index in cells:
		points.append(Vector2(half, -half + float(index) * step))
	for index in cells:
		points.append(Vector2(half - float(index) * step, half))
	for index in cells:
		points.append(Vector2(-half, half - float(index) * step))
	return points

## Prairie skirt: rings of low-poly rolling hills from the map edge out past the
## fog, so flying to a boundary never shows the valley ending in a rectangular
## drop-off. Ring spacing grows with distance, keeping near facets small and far
## ones cheap.
func _build_horizon_hills() -> void:
	var cells := maxi(terrain_cells, 8)
	var step := terrain_size / float(cells)
	var half := terrain_size * 0.5
	var rings := maxi(horizon_rings, 2)
	var edge_points := _map_edge_points(cells, step, half)
	if edge_points.is_empty():
		return

	var body := StaticBody3D.new()
	body.name = "HorizonHillsBody"
	body.collision_layer = LAYER_TERRAIN
	body.collision_mask = 0
	add_child(body)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()

	var inner := PackedVector3Array()
	inner.resize(edge_points.size())
	for index in edge_points.size():
		var point: Vector2 = edge_points[index]
		inner[index] = Vector3(point.x, _horizon_height(point.x, point.y), point.y)

	for ring in rings:
		var factor := 1.0 + horizon_extent * pow(float(ring + 1) / float(rings), 1.8) / half
		var outer := PackedVector3Array()
		outer.resize(edge_points.size())
		for index in edge_points.size():
			var point: Vector2 = edge_points[index] * factor
			outer[index] = Vector3(point.x, _horizon_height(point.x, point.y), point.y)
		for index in edge_points.size():
			var next := (index + 1) % edge_points.size()
			_add_horizon_triangle(surface, faces, inner[index], inner[next], outer[next])
			_add_horizon_triangle(surface, faces, inner[index], outer[next], outer[index])
		inner = outer

	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.98
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var hills := MeshInstance3D.new()
	hills.name = "HorizonHills"
	hills.mesh = surface.commit()
	hills.material_override = material
	# Distant hills sit past the directional shadow range, so the skirt casts nothing.
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(hills)

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.name = "HorizonHillsCollision"
	collision.shape = shape
	body.add_child(collision)

func _add_horizon_triangle(surface: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	var centroid := (a + b + c) / 3.0
	_add_shaded_triangle(surface, faces, a, b, c, normal, _horizon_colour(centroid))

func _build_water() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = water_tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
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
## through the sand bed and leaves the braided islands dry. Each corner fades out
## over `water_edge_fade` of depth, so the shoreline blends into the wet sand
## instead of ending on a hard grid rim.
func _build_water_mesh() -> ArrayMesh:
	var cells := maxi(water_cells, 4)
	var step := terrain_size / float(cells)
	var half := terrain_size * 0.5
	var row := cells + 1
	# Depth below the water line at every grid corner, sampled once and shared by
	# the four cells that meet there.
	var depths := PackedFloat32Array()
	depths.resize(row * row)
	for iz in row:
		for ix in row:
			depths[iz * row + ix] = water_level - _height_at(-half + ix * step, -half + iz * step)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for iz in cells:
		for ix in cells:
			var d00 := depths[iz * row + ix]
			var d10 := depths[iz * row + ix + 1]
			var d01 := depths[(iz + 1) * row + ix]
			var d11 := depths[(iz + 1) * row + ix + 1]
			# A cell whose corners all sit above the water line stays dry.
			if maxf(maxf(d00, d10), maxf(d01, d11)) <= -0.01:
				continue
			var x0 := -half + ix * step
			var z0 := -half + iz * step
			var p00 := Vector3(x0, 0.0, z0)
			var p10 := Vector3(x0 + step, 0.0, z0)
			var p01 := Vector3(x0, 0.0, z0 + step)
			var p11 := Vector3(x0 + step, 0.0, z0 + step)
			var quad := PackedVector3Array([p00, p10, p11, p00, p11, p01])
			var quad_depths := PackedFloat32Array([d00, d10, d11, d00, d11, d01])
			for index in quad.size():
				surface.set_color(_water_vertex_colour(quad_depths[index]))
				surface.add_vertex(quad[index])
	return surface.commit()

## Water colour at one grid corner: clear where the sand meets the surface, reaching
## the exported tint once the corner is `water_edge_fade` under the water line.
func _water_vertex_colour(depth: float) -> Color:
	var wet := smoothstep(0.0, maxf(water_edge_fade, 0.01), depth)
	return Color(1.0, 1.0, 1.0, water_tint.a * wet)

## Braided sandbar islands: the .glb dune on each hump plus a low landable collider.
## Each bar is stretched, turned and bedded differently, and its long axis leans
## along the local channel flow, so the braided channels weave instead of the
## islands repeating as identical loaves.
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
		var footprint := rng.randf_range(sandbar_scale.x, sandbar_scale.y)
		var sandbar_mesh_scale := Vector3(
			footprint * rng.randf_range(sandbar_long_jitter.x, sandbar_long_jitter.y),
			footprint * rng.randf_range(sandbar_vertical_jitter.x, sandbar_vertical_jitter.y),
			footprint * rng.randf_range(sandbar_wide_jitter.x, sandbar_wide_jitter.y)
		)
		var yaw := _sandbar_yaw(bar, rng)
		var spot := Vector2(bar.x, bar.y)
		var ground := _height_at(spot.x, spot.y)
		var elevation := ground + rng.randf_range(sandbar_elevation.x, sandbar_elevation.y)
		model.name = "Sandbar%d" % (placed + 1)
		model.transform = Transform3D(
			Basis(Vector3.UP, yaw).scaled(sandbar_mesh_scale),
			Vector3(spot.x, elevation, spot.y)
		)
		add_child(model)
		_add_sandbar_collider(model)
		_sandbar_spots.append(spot)
		_sandbar_tops.append(elevation + SANDBAR_CROWN_TOP * sandbar_mesh_scale.y)
		# The wet edge is across the narrow axis, where the hump falls into the channel.
		var edge := Vector2(sin(yaw), cos(yaw)) * (1.7 * sandbar_mesh_scale.z)
		_sandbar_edges.append(spot + edge)
		_sandbar_edges.append(spot - edge)
		placed += 1

## Yaw that lays the bar's long axis along the braided channel's own flow, blended
## with a random heading by `sandbar_flow_follow` and then wobbled.
func _sandbar_yaw(bar: Vector4, rng: RandomNumberGenerator) -> float:
	var channel := _nearest_channel_index(bar.x, bar.y)
	var slope := channel_amplitudes[channel] * channel_frequency * cos(bar.y * channel_frequency + channel_phases[channel])
	var flow_yaw := atan2(-1.0, slope)
	var random_yaw := rng.randf_range(0.0, TAU)
	var yaw := lerp_angle(random_yaw, flow_yaw, sandbar_flow_follow)
	return yaw + rng.randf_range(-sandbar_yaw_jitter, sandbar_yaw_jitter)

## Index of the channel centre line closest to a world XZ.
func _nearest_channel_index(x: float, z: float) -> int:
	var nearest := 0
	var best := INF
	for index in channel_offsets.size():
		var distance := absf(x - _channel_center(index, z))
		if distance < best:
			best = distance
			nearest = index
	return nearest

## A landable collider taken from the dune's own dry-sand surface, so the bird
## stands on the visible sand. A flat cylinder was both wider than the bar and
## taller than its crown, which left the crane hanging past the wet rim and a
## hand's width above the sand.
func _add_sandbar_collider(model: Node3D) -> void:
	var faces := PackedVector3Array()
	var model_basis := model.transform.basis
	for child in model.get_children():
		if child is Node3D:
			_collect_sandbar_faces(child, Transform3D(model_basis, Vector3.ZERO), faces)
	if faces.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = String(model.name).replace("Sandbar", "SandbarBody")
	body.position = model.position
	body.collision_layer = LAYER_TERRAIN
	body.collision_mask = 0
	add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)

## Collects the landable triangles of one sandbar instance. The grass tufts and
## pebbles are left out, so a landing settles on the sand instead of balancing on
## a blade of grass.
func _collect_sandbar_faces(node: Node3D, xform: Transform3D, faces: PackedVector3Array) -> void:
	var node_name := String(node.name).to_lower()
	if node_name.contains("grass") or node_name.contains("pebble"):
		return
	var child_xform := xform * node.transform
	if node is MeshInstance3D and node.mesh is ArrayMesh:
		for vertex: Vector3 in (node.mesh as ArrayMesh).get_faces():
			faces.append(child_xform * vertex)
	for child in node.get_children():
		if child is Node3D:
			_collect_sandbar_faces(child, child_xform, faces)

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
			var tree_mesh_scale := rng.randf_range(tree_scale.x, tree_scale.y)
			var tree_basis := Basis.from_euler(Vector3(
				rng.randf_range(-0.03, 0.03),
				rng.randf_range(0.0, TAU),
				rng.randf_range(-0.03, 0.03)
			)).scaled(Vector3.ONE * tree_mesh_scale)
			transforms.append(Transform3D(tree_basis, Vector3(x, ground - 0.1, z)))
			planted += 1
	_add_multimesh("CottonwoodGroves", MODEL_COTTONWOOD, transforms, true)

## Harvested cornfield patches in a loose grid across the floodplain margins.
func _place_cornfields() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241213
	var transforms: Array[Transform3D] = []
	var full := false
	for block: Vector4 in cornfield_blocks:
		var columns := maxi(floori(block.z * 2.0 / cornfield_spacing), 1)
		var rows := maxi(floori(block.w * 2.0 / cornfield_spacing), 1)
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
				var cornfield_mesh_scale := rng.randf_range(cornfield_scale.x, cornfield_scale.y)
				var patch_basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * cornfield_mesh_scale)
				transforms.append(Transform3D(patch_basis, Vector3(x, ground - 0.02, z)))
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

## Washed-up driftwood along the sandbar edges. Each log gets its own collider layer
## so the bird flies past it instead of clipping through, and the ground probe never
## counts it as landable ground.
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
		var driftwood_mesh_scale := rng.randf_range(driftwood_scale.x, driftwood_scale.y)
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
			Basis(Vector3.UP, yaw).scaled(Vector3.ONE * driftwood_mesh_scale),
			Vector3(x, ground, z)
		)
		add_child(model)
		_add_driftwood_collider(Vector3(x, ground, z), yaw, driftwood_mesh_scale)
		_driftwood_spots.append(Vector2(x, z))

## A thin box around the log on the driftwood layer. The ground probe ignores it, so
## a fly-past never auto-lands on the log.
func _add_driftwood_collider(base: Vector3, yaw: float, mesh_scale: float) -> void:
	var body := StaticBody3D.new()
	body.name = "DriftwoodBody"
	body.collision_layer = LAYER_DRIFTWOOD
	body.collision_mask = 0
	body.position = base + Vector3(0.0, 0.32 * mesh_scale, 0.0)
	body.rotation.y = yaw
	add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(4.4 * mesh_scale, 0.55 * mesh_scale, 0.75 * mesh_scale)
	var collision := CollisionShape3D.new()
	collision.shape = box
	body.add_child(collision)

## The stopover's landmark structures, each carrying an E perch on the deck the
## crane stands on. Every entry names the height of its own walking surface, so the
## perch origin sits on the deck instead of a flat metre above the ground and the
## snap transition finishes flush. The three wooden structures are built from boxes
## in the stop's timber palette, so the vista needs no extra model files.
func _place_landmark_perches() -> void:
	var entries: Array[Dictionary] = [
		{
			"name": "Rowe Sanctuary Blind",
			"pos": Vector2(-30.0, -40.0),
			"yaw": 0.35,
			"deck": BLIND_DECK_HEIGHT,
			"kind": "blind",
		},
		{
			"name": "Crane Trust Viewing Tower",
			"pos": Vector2(40.0, -20.0),
			"yaw": -0.55,
			"deck": TOWER_DECK_HEIGHT,
			"kind": "tower",
		},
		{
			"name": "Historic Wooden Trestle",
			"pos": Vector2(0.0, 30.0),
			"yaw": 0.0,
			"deck": TRESTLE_DECK_HEIGHT,
			"kind": "trestle",
		},
		{
			"name": "Platte River Stopover Entrance",
			"pos": Vector2(-60.0, 90.0),
			"yaw": 2.1,
			"deck": PARK_SIGN_CROSSBEAM_TOP,
			"kind": "sign",
		},
	]
	for entry: Dictionary in entries:
		var pos: Vector2 = entry["pos"]
		var yaw: float = entry["yaw"]
		var ground := _height_at(pos.x, pos.y)
		var prop := _build_landmark_prop(entry["kind"] as String)
		if prop != null:
			prop.name = (entry["name"] as String).replace(" ", "")
			prop.position = Vector3(pos.x, ground, pos.y)
			prop.rotation.y = yaw
			add_child(prop)
		_add_perch(
			entry["name"] as String,
			Vector3(pos.x, ground + (entry["deck"] as float), pos.y),
			yaw,
			landmark_perch_radius,
			landmark_perch_stamina
		)
	_place_night_roost()

## Builds one landmark structure in its own local space, with its walking deck at
## the matching deck-height constant.
func _build_landmark_prop(kind: String) -> Node3D:
	if kind == "sign":
		return _instantiate_model(MODEL_PARK_SIGN)
	var prop := Node3D.new()
	match kind:
		"blind":
			_add_prop_box(prop, Vector3(3.4, 2.6, 2.8), Vector3(0.0, 1.30, 0.0), WOOD_WALL)
			_add_prop_box(prop, Vector3(2.2, 0.34, 0.08), Vector3(0.0, 1.86, 1.42), WOOD_SHADOW)
			_add_prop_box(
				prop, Vector3(3.8, 0.18, 3.2), Vector3(0.0, BLIND_DECK_HEIGHT - 0.09, 0.0), WOOD_DECK
			)
			_add_deck_rails(prop, 1.75, 1.45, BLIND_DECK_HEIGHT, 0.50)
		"tower":
			for corner: Vector2 in PROP_CORNERS:
				_add_prop_box(
					prop, Vector3(0.22, 4.6, 0.22), Vector3(corner.x * 1.25, 2.30, corner.y * 1.25), WOOD_FRAME
				)
			_add_prop_box(prop, Vector3(2.7, 0.16, 0.16), Vector3(0.0, 2.40, -1.25), WOOD_FRAME)
			_add_prop_box(prop, Vector3(2.7, 0.16, 0.16), Vector3(0.0, 2.40, 1.25), WOOD_FRAME)
			_add_prop_box(
				prop, Vector3(3.4, 0.20, 3.4), Vector3(0.0, TOWER_DECK_HEIGHT - 0.10, 0.0), WOOD_DECK
			)
			_add_deck_rails(prop, 1.55, 1.55, TOWER_DECK_HEIGHT, 0.60)
		"trestle":
			_add_prop_box(
				prop, Vector3(13.0, 0.32, 2.6), Vector3(0.0, TRESTLE_DECK_HEIGHT - 0.16, 0.0), WOOD_DECK
			)
			for x: float in [-5.2, -2.0, 2.0, 5.2]:
				for side: float in [-1.0, 1.0]:
					_add_prop_box(prop, Vector3(0.26, 3.24, 0.26), Vector3(x, 1.62, side), WOOD_FRAME)
				_add_prop_box(prop, Vector3(0.30, 0.24, 2.6), Vector3(x, 3.12, 0.0), WOOD_FRAME)
			for side: float in [-1.0, 1.0]:
				_add_prop_box(
					prop,
					Vector3(13.0, 0.12, 0.14),
					Vector3(0.0, TRESTLE_DECK_HEIGHT + 0.14, side * 0.85),
					WOOD_FRAME
				)
	return prop

## Corner posts and two side rails around a deck, so a landmark perch reads as a
## railed overlook instead of a bare slab.
func _add_deck_rails(
	parent: Node3D, half_x: float, half_z: float, deck_height: float, rail_height: float
) -> void:
	for corner: Vector2 in PROP_CORNERS:
		_add_prop_box(
			parent,
			Vector3(0.12, rail_height, 0.12),
			Vector3(corner.x * half_x, deck_height + rail_height * 0.5, corner.y * half_z),
			WOOD_FRAME
		)
	for side: float in [-1.0, 1.0]:
		_add_prop_box(
			parent,
			Vector3(half_x * 2.0, 0.10, 0.10),
			Vector3(0.0, deck_height + rail_height, side * half_z),
			WOOD_FRAME
		)

func _add_prop_box(parent: Node3D, size: Vector3, offset: Vector3, colour: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = offset
	instance.material_override = _prop_material(colour)
	parent.add_child(instance)

func _prop_material(colour: Color) -> StandardMaterial3D:
	var cached: StandardMaterial3D = _prop_materials.get(colour)
	if cached != null:
		return cached
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.92
	material.metallic = 0.0
	_prop_materials[colour] = material
	return material

## The Sandbar Night Roost: a washed-up cottonwood log bedded on the dry crown of
## the braided bar nearest the middle of the valley. The perch sits on the log's
## moss crown, so the crane lands on the wood instead of hovering above it.
func _place_night_roost() -> void:
	var index := _nearest_sandbar_index(NIGHT_ROOST_SPOT)
	if index < 0:
		return
	var model := _instantiate_model(MODEL_DRIFTWOOD)
	if model == null:
		return
	var spot := _sandbar_spots[index]
	var crown := _sandbar_tops[index]
	var yaw := 0.6
	model.name = "SandbarNightRoost"
	model.transform = Transform3D(
		Basis(Vector3.UP, yaw).scaled(Vector3.ONE * NIGHT_ROOST_SCALE),
		Vector3(spot.x, crown, spot.y)
	)
	add_child(model)
	_add_perch(
		"Sandbar Night Roost",
		Vector3(spot.x, crown + DRIFTWOOD_LOG_TOP * NIGHT_ROOST_SCALE, spot.y),
		yaw,
		landmark_perch_radius,
		landmark_perch_stamina
	)

## Index of the placed sandbar closest to `target`, or -1 when none was placed.
func _nearest_sandbar_index(target: Vector2) -> int:
	var best := -1
	var best_distance := INF
	for index in _sandbar_spots.size():
		var distance := _sandbar_spots[index].distance_to(target)
		if distance < best_distance:
			best_distance = distance
			best = index
	return best

func _add_perch(
	display_name: String,
	perch_pos: Vector3,
	yaw_rad: float,
	prompt_radius: float,
	stamina_multiplier: float
) -> void:
	var perch := PerchPoint.new()
	perch.name = "Perch_%s" % display_name.replace(" ", "_")
	perch.display_name = display_name
	perch.position = perch_pos
	perch.rotation.y = yaw_rad
	perch.prompt_radius = prompt_radius
	perch.stamina_regen_multiplier = stamina_multiplier
	perch.add_to_group("perch_points")
	add_child(perch)

## Ambient wildlife: roosting sandhill crane flocks on the wet sandbar edges and
## small deer groups grazing at the cottonwood groves. Both are visual-only and
## own their own idle animation, so flight, collisions and the ground probe are
## untouched.
func _place_wildlife() -> void:
	_place_crane_flocks()
	_place_deer_herds()

## Roosting sandhill crane flocks at the braided islands' wet edges. Each flock
## stands in the shallows where the sand falls into a channel, so the birds wade
## instead of standing on the dry crown of the bar.
func _place_crane_flocks() -> void:
	if crane_flock_sizes.is_empty() or _sandbar_edges.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = wildlife_seed
	var flock_total := crane_flock_sizes.size()
	var stride := maxi(_sandbar_edges.size() / maxi(flock_total, 1), 1)
	for index in flock_total:
		var count := clampi(crane_flock_sizes[index], 4, 12)
		var edge: Vector2 = _sandbar_edges[(index * stride) % _sandbar_edges.size()]
		var flock := SandhillCraneFlock.new()
		flock.name = "SandhillCraneFlock%d" % (index + 1)
		flock.flock_size = count
		flock.spawn_center = _wading_spot(edge, rng)
		flock.spawn_radius = crane_roost_spread
		flock.scale_range = crane_scale
		flock.water_level = water_level
		flock.bounds_radius = terrain_size * 0.5 - 8.0
		flock.height_sampler = _height_at
		flock.seed = wildlife_seed + index * 97
		add_child(flock)

## A point near `centre` where the sand sits just under the water line, so the
## flock wades at the island's edge rather than on its dry crown.
func _wading_spot(centre: Vector2, rng: RandomNumberGenerator) -> Vector2:
	var target := water_level - crane_wade_depth
	var best := centre
	var best_error := INF
	for attempt in 24:
		var angle := rng.randf_range(0.0, TAU)
		var distance := rng.randf_range(0.0, 3.5)
		var point := centre + Vector2(cos(angle), sin(angle)) * distance
		var error := absf(_height_at(point.x, point.y) - target)
		if error < best_error:
			best_error = error
			best = point
	return best

## Grazing deer groups at the cottonwood groves. Each group stands on the dry
## ground at the grove's edge, clear of the channels and the harvested cornfields.
func _place_deer_herds() -> void:
	if deer_herd_counts.is_empty() or grove_centers.is_empty():
		return
	var avoid_circles := _deer_avoid_circles()
	var herd_total := deer_herd_counts.size()
	var stride := maxi(grove_centers.size() / maxi(herd_total, 1), 1)
	for index in herd_total:
		var count := clampi(deer_herd_counts[index], 2, 4)
		var grove: Vector2 = grove_centers[(index * stride) % grove_centers.size()]
		var herd := PlatteDeerHerd.new()
		herd.name = "PlatteDeerHerd%d" % (index + 1)
		herd.herd_size = count
		herd.spawn_center = _grove_edge_spot(grove)
		herd.spawn_radius = deer_spread
		herd.scale_range = deer_scale
		herd.water_level = water_level
		herd.bounds_radius = terrain_size * 0.5 - 8.0
		herd.height_sampler = _height_at
		herd.avoid_circles = avoid_circles
		herd.seed = wildlife_seed + index * 131
		add_child(herd)

## The dry, channel-free spot nearest a grove centre, so the deer graze the edge
## of the cottonwoods instead of standing in a channel or a harvested field.
func _grove_edge_spot(grove: Vector2) -> Vector2:
	var radii: PackedFloat32Array = PackedFloat32Array([
		grove_radius * 0.75,
		grove_radius,
		grove_radius * 1.35,
		grove_radius * 1.7,
	])
	for radius: float in radii:
		for step in 12:
			var angle := TAU * float(step) / 12.0
			var point := grove + Vector2(cos(angle), sin(angle)) * radius
			if _height_at(point.x, point.y) < water_level + tree_min_dryness:
				continue
			if _channel_mask(point.x, point.y) > 0.02:
				continue
			if _inside_any_cornfield(point.x, point.y, 2.0):
				continue
			return point
	return grove

## The harvested blocks as circles the deer keep out of.
func _deer_avoid_circles() -> PackedVector3Array:
	var circles := PackedVector3Array()
	for block: Vector4 in cornfield_blocks:
		circles.append(Vector3(block.x, block.y, Vector2(block.z, block.w).length() + 2.0))
	return circles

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
	var index := clampi(roundi(ratio * float(_cornfield_patch_centers.size() - 1)), 0,
		_cornfield_patch_centers.size() - 1)
	return _cornfield_patch_centers[index]

func _add_forage_pickup(pickup_id: String, display_name: String, kind: int, spot: Vector2) -> void:
	var height := maxf(_height_at(spot.x, spot.y), water_level + 0.06)
	var pickup := ForagePickup.new()
	pickup.name = "Forage_%s" % pickup_id
	pickup.pickup_id = pickup_id
	pickup.display_name = display_name
	pickup.kind = kind as ForagePickup.Kind
	pickup.pickup_radius = forage_pickup_radius
	pickup.position = Vector3(spot.x, height, spot.y)
	add_child(pickup)

## Brings the companions already in GameState.flock_count along for the arrival,
## gliding in beside the player instead of being re-recruited at this stop.
## Places three recruitable Whooping Cranes along the Platte River: one on a sandbar,
## one flying near cornfields, one resting near a slough.
func _place_companion_birds() -> void:
	var scene := load(COMPANION_SCENE_PATH) as PackedScene
	if scene == null:
		push_warning("PlatteRiverVista: missing companion scene %s" % COMPANION_SCENE_PATH)
		return
	var specs := [
		{
			"companion_id": "PlatteSandbarCrane1",
			"position": _sandbar_spots[-1] if not _sandbar_spots.is_empty() else Vector2(40.0, 60.0),
			"slot_index": 3,
		},
		{
			"companion_id": "PlatteCornfieldCrane1",
			"position": _cornfield_patch_at(1.0),
			"slot_index": 4,
		},
		{
			"companion_id": "PlatteBackwaterCrane1",
			"position": Vector2(70.0, 90.0),
			"slot_index": 5,
		},
	]
	for spec in specs:
		var companion := scene.instantiate() as CompanionBird
		if companion == null:
			continue
		companion.companion_id = spec["companion_id"]
		companion.slot_index = spec["slot_index"]
		var pos: Vector2 = spec["position"]
		var height := _height_at(pos.x, pos.y)
		companion.position = Vector3(pos.x, height + 0.15, pos.y)
		add_child(companion)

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
	var flock_basis := Basis(Vector3.UP, heading)
	for index in count:
		var companion := scene.instantiate() as CompanionBird
		if companion == null:
			continue
		var slot: Vector3 = slots[index % slots.size()]
		companion.companion_id = "PlatteFlock%d" % (index + 1)
		companion.slot_index = index
		companion.slot = slot
		companion.starts_in_flock = true
		companion.position = origin + flock_basis * slot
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
	var child_xform := parent_transform * node.transform
	if node is MeshInstance3D:
		var source := node as MeshInstance3D
		var mesh := source.mesh
		if mesh != null:
			for surface_index in mesh.get_surface_count():
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				surface.append_from(mesh, surface_index, child_xform)
				var material := source.material_override
				if material == null:
					material = mesh.surface_get_material(surface_index)
				if material != null:
					surface.set_material(material)
				surface.commit(merged)
	for child in node.get_children():
		if child is Node3D:
			_append_meshes(child as Node3D, child_xform, merged)
