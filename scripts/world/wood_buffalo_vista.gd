class_name WoodBuffaloVista
extends Node3D

## Cozy low-poly landing vista for the Whooping Crane's Wood Buffalo stopover.
##
## Everything is generated in code from the exported tuning values below, so the
## whole vista stays one editable node in the flight scene: gently rolling marsh
## shelves and dry spruce/tamarack ridges, a shallow tinted water plane with a
## winding river bend, scattered wetland props, the crane nest landmark, the
## sightseeing landmarks arranged by real-world compass direction, the World's
## Largest Beaver Dam in the southern delta marsh and a roaming wood bison herd
## on the salt plains meadow.
##
## Gameplay is untouched: the scattered props are visual-only (the entrance sign
## and delta tower also carry a box collider), the terrain collider only sits
## below the flight corridor, and nothing here changes the player, camera, wind
## currents, thermals or goal ring.

## Fired the first time the bird flies close to a landmark, so the HUD can name it.
signal landmark_discovered(display_name: String, world_position: Vector3)
## Same event with the stable discovery id, so one display name shared by several
## volumes (the three wood bison herds) still produces a single banner.
signal landmark_discovery_id(discovery_id: String, display_name: String, world_position: Vector3)

const MODEL_SPRUCE: String = "res://assets/models/spruce_tree.glb"
const MODEL_TAMARACK: String = "res://assets/models/tamarack_tree.glb"
const MODEL_CATTAILS: String = "res://assets/models/cattails.glb"
const MODEL_ROCK: String = "res://assets/models/marsh_rock.glb"
const MODEL_DRIFTWOOD: String = "res://assets/models/driftwood_log.glb"
const MODEL_NEST: String = "res://assets/models/crane_nest_mound.glb"
const MODEL_PARK_SIGN: String = "res://assets/models/park_sign.glb"
const MODEL_KARST: String = "res://assets/models/karst_sinkhole.glb"
const MODEL_SALT_PLAINS: String = "res://assets/models/salt_plains.glb"
const MODEL_DELTA_TOWER: String = "res://assets/models/delta_tower.glb"
const MODEL_BEAVER_DAM: String = "res://assets/models/beaver_dam.glb"
const MODEL_SALT_MOUND_PERCH: String = "res://assets/models/wb_salt_mound_perch.glb"
const MODEL_KARST_LEDGE: String = "res://assets/models/wb_karst_limestone_ledge.glb"
const MODEL_BISON_BLIND: String = "res://assets/models/wb_bison_blind.glb"
const MODEL_FALLEN_LOG_PERCH: String = "res://assets/models/wb_perch_fallen_log.glb"
const MODEL_BEAVER_LODGE: String = "res://assets/models/wb_beaver_lodge.glb"
const MODEL_FLOODED_STUMP: String = "res://assets/models/wb_flooded_stump.glb"
const THERMAL_SCENE_PATH: String = "res://scenes/world/thermal_column.tscn"
const WIND_CURRENT_SCENE_PATH: String = "res://scenes/world/wind_current.tscn"
## Three non-timed stamina courses built by this manager scene.
const STAMINA_COURSE_SCENE_PATH: String = "res://scenes/world/stamina_courses.tscn"
## Lone companion birds the player can recruit into a trailing flock (Lost Flock bonus).
const COMPANION_SCENE_PATH: String = "res://scenes/world/companion_bird.tscn"

## How far a landmark base sinks into its pad, hiding the seam against the terrain.
const LANDMARK_GROUND_SINK: float = 0.04

## Golden Hour postcard facts, keyed by landmark node name. Each is one real-world
## Wood Buffalo fact, unlocked by resting on that landmark's viewpoint and listed
## in the migration journal.
const POSTCARD_FACTS := {
	"SaltPlains": "The Salt Plains are a broad natural salt flat in Wood Buffalo, where mineral springs push brine up through the muskeg and leave white mineral crusts behind.",
	"DeltaTower": "The Peace–Athabasca Delta below the tower is one of the world's largest inland freshwater deltas, a maze of lakes and channels fed by two great rivers.",
	"KarstSinkhole": "Wood Buffalo sits on a karst landscape of gypsum and limestone, where groundwater slowly dissolves the rock into sinkholes and caves.",
	"BeaverDam": "Wood Buffalo is home to the world's largest beaver dam, roughly 850 metres long, which went unnoticed until satellite images revealed it in 2007.",
}

## Collision layers for generated surfaces. Terrain is the default layer 1, the
## crane nest is layer 4, and the two tall landmark bodies use layers 8/16 so
## BirdPlayer can collide with them while keeping them out of its ground probe
## (which uses terrain + nest only and relies on E for elevated perches).
const LAYER_NEST := 4
const LAYER_PARK_SIGN := 8
const LAYER_DELTA_TOWER := 16

## One sightseeing landmark: which model stands where, how big it is, and whether
## it is solid enough to collide with.
class Landmark:
	var display_name: String
	var node_name: String
	var model_path: String
	## World XZ on the terrain grid; -Z is north, +Z south, -X west, +X east.
	var position: Vector2
	var yaw_deg: float
	var scale: float
	## Radius of the flat pad the terrain blends under the model, in metres.
	var pad_radius: float
	## Minimum pad height above the water line, so a clearing never floods.
	var pad_above_water: float
	## When true the landmark height is pinned to `pad_above_water` over the water
	## line instead of following the ground, so a negative value floods a pad and a
	## dam can be seated across a river channel.
	var pad_fixed: bool = false
	## When false the ground under the model is left alone, for props that
	## span an existing channel instead of standing on a cleared pad.
	var flatten: bool = true
	## Blend width from the pad back into the marsh; 0 uses landmark_pad_falloff.
	var pad_falloff: float = 0.0
	## Optional capsule keepout for scattered props: radius and half length
	## along the model's local X axis. A zero half length falls back to the pad radius.
	var keepout_radius: float = 0.0
	var keepout_half_length: float = 0.0
	## Bison keepout radius; 0 falls back to pad_radius + landmark_clearance.
	var bison_avoid_radius: float = 0.0
	## Extra clearance trees keep beyond this landmark, so its sightline stays open.
	var tree_clearance: float = 0.0
	## Local X/Z half extents of the model, used to size the dam's capsule keepout.
	var half_extents: Vector2 = Vector2.ZERO
	## Optional terrain cut-out under the model, in model units: the ground drops
	## `pit_depth` below the pad inside `pit_radius` and blends back up across
	## `pit_falloff`. Keeps a sunken bowl from filling back in with terrain.
	var pit_radius: float = 0.0
	var pit_falloff: float = 0.0
	var pit_depth: float = 0.0
	## Solid landmarks get a box collider so the bird cannot fly through them.
	var solid: bool
	## Dressing props still use pads/keepouts but must not fire a discovery, so the
	## HUD's six unique discoveries stay stable.
	var discoverable: bool = true
	## Layer for the solid body; 0 means no collider.
	var collision_layer: int = 0
	## Terrain height of the pad, sampled once the vista is configured.
	var pad_height: float = 0.0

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
## The surface is a grid so it can be holed under the sunken karst pit.
@export var water_cells: int = 64
@export var water_tint: Color = Color(0.20, 0.37, 0.39, 0.82)
@export var water_metallic: float = 0.45
@export var water_roughness: float = 0.08

@export_group("Scatter")
@export var scatter_seed: int = 20241207
## Jittered grid spacing for each prop type, in metres.
@export var tree_spacing: float = 2.6
@export var meadow_tree_spacing: float = 4.5
@export var cattail_spacing: float = 2.4
@export var rock_spacing: float = 9.0
@export var driftwood_spacing: float = 9.0
## Chance a candidate grid cell spawns a prop.
@export var tree_chance: float = 0.85
@export var meadow_tree_chance: float = 0.7
@export var cattail_chance: float = 0.35
@export var rock_chance: float = 0.5
@export var driftwood_chance: float = 0.6
## Hard caps so the vista stays light.
@export var max_trees: int = 720
@export var max_meadow_trees: int = 300
@export var max_cattails: int = 420
@export var max_rocks: int = 22
@export var max_driftwood: int = 12
## Random scale range applied per instance.
@export var tree_scale: Vector2 = Vector2(0.75, 1.35)
@export var cattail_scale: Vector2 = Vector2(0.8, 1.7)
@export var rock_scale: Vector2 = Vector2(0.6, 1.3)
@export var driftwood_scale: Vector2 = Vector2(0.8, 1.3)
## Trees need dry ground this far above the water line.
@export var tree_min_dryness: float = 0.28
## The outer meadows and river banks are wetter, so their framing trees stand lower.
@export var wet_tree_min_dryness: float = 0.14
## Tall props stay at least this far from the flight corridor.
@export var tree_corridor_clearance: float = 20.0
## Forest belts: ridges above this weight, a ring around the Karst Sinkhole
## clearing, the outer meadow framing the Salt Plains, and the river banks.
@export var ridge_tree_threshold: float = 0.30
@export var karst_tree_ring: Vector2 = Vector2(4.0, 22.0)
@export var salt_plains_tree_ring: Vector2 = Vector2(6.0, 26.0)
@export var river_bank_band: Vector2 = Vector2(6.0, 22.0)
## The outer meadow ring that frames the whole basin, eased in from this radius.
@export var meadow_ring_start: float = 55.0
@export var meadow_ring_falloff: float = 25.0
## The forest also keeps clear of the nest mound and the herds' grazing meadows.
@export var nest_tree_clearance: float = 12.0
@export var bison_lane_clearance: float = 22.0

@export_group("Landmark")
## XZ of the crane nest mound, on the marsh flat just ahead of the spawn.
@export var nest_position: Vector2 = Vector2(6.5, -11.0)
@export var nest_scale: float = 1.2
@export var nest_yaw_deg: float = -28.0
## Radius of the shallow flat the nest sits on.
@export var nest_flat_radius: float = 7.0
## Nest flat height, relative to the water line.
@export var nest_flat_above_water: float = 0.32

@export_group("Sightseeing Landmarks")
## Every landmark below uses one compass frame: -Z is north, +Z south, -X west,
## +X east. Sizes are tuned against the ~6 m spruce/tamarack and the 3.4 m
## wingspan of the Whooping Crane, so the props read at bird scale.
##
## Park entrance sign on the northeastern Highway 5 boundary, close enough to the
## nest spawn to read on takeoff but well clear of the northbound corridor.
@export var park_sign_position: Vector2 = Vector2(14.5, -15.5)
@export var park_sign_scale: float = 1.7
@export var park_sign_yaw_deg: float = -43.0
## Karst sinkhole clearing inside the northeastern spruce/tamarack ridge.
@export var karst_position: Vector2 = Vector2(40.0, -32.0)
@export var karst_scale: float = 1.6
@export var karst_yaw_deg: float = 20.0
## Salt plains clearing west-southwest of the entrance and nest mound. The
## refreshed sheet is ~52 m across at this scale, so its level pad covers the
## whole pan and keeps every tree off the crust.
@export var salt_plains_position: Vector2 = Vector2(-48.0, 16.0)
@export var salt_plains_scale: float = 1.0
@export var salt_plains_yaw_deg: float = -15.0
## Delta tower on the southern river bend, straight down the migration axis.
@export var delta_tower_position: Vector2 = Vector2(18.0, 98.0)
@export var delta_tower_scale: float = 1.5
@export var delta_tower_yaw_deg: float = 0.0
## World's Largest Beaver Dam, across the southern river channel by the delta.
## The refreshed dam is ~63 m wide with its own banks, so it is seated at the
## water line and spans the existing channel instead of flooding a circular pad.
@export var beaver_dam_position: Vector2 = Vector2(11.0, 80.0)
@export var beaver_dam_scale: float = 1.25
@export var beaver_dam_yaw_deg: float = 0.0
@export var beaver_dam_pad_above_water: float = 0.0
## Reed bed planted along the channel banks around the dam.
@export var beaver_dam_cattails: int = 72
## How close the bird must fly to a landmark to discover it, in metres.
@export var landmark_discovery_radius: float = 18.0
## Height above a landmark base of the discovery sphere's centre.
@export var landmark_discovery_height: float = 6.0
## Scattered props keep this far outside every landmark pad.
@export var landmark_clearance: float = 3.0
## Width of the slope that blends each flat pad back into the rolling marsh.
@export var landmark_pad_falloff: float = 6.0
## Extra pad width around a landmark whose pad is sized from its model footprint.
@export var landmark_pad_margin: float = 1.5

@export_group("Sub-Zones")
## Six non-discoverable dressing props anchor the five sightline sub-zones around
## the delta tower. They still flatten their pads and keep trees/herds clear, but
## they never emit a discovery, so the HUD's six unique discoveries stay stable.
## Salt Plains Wind Corridor (west): a perch on the salt crust.
@export var salt_perch_position: Vector2 = Vector2(-62.0, 10.0)
@export var salt_perch_scale: float = 1.0
@export var salt_perch_yaw_deg: float = -20.0
## Karst Sinkhole & Pine Lake Cliffs (north): a limestone ledge on the rim.
@export var karst_ledge_position: Vector2 = Vector2(46.0, -26.0)
@export var karst_ledge_scale: float = 1.15
@export var karst_ledge_yaw_deg: float = 35.0
## Wood Bison Meadow (east): a blind and a fallen-log perch for the herd.
@export var bison_blind_position: Vector2 = Vector2(50.0, -50.0)
@export var bison_blind_scale: float = 1.1
@export var bison_blind_yaw_deg: float = 150.0
@export var fallen_log_position: Vector2 = Vector2(58.0, -60.0)
@export var fallen_log_scale: float = 1.2
@export var fallen_log_yaw_deg: float = 60.0
## World's Largest Beaver Dam & Stepped Ponds (south-central): a lodge and a
## flooded stump inside the terraced ponds, with a southern overlook.
@export var beaver_lodge_position: Vector2 = Vector2(-22.0, 94.0)
@export var beaver_lodge_scale: float = 1.1
@export var beaver_lodge_yaw_deg: float = 0.0
@export var flooded_stump_position: Vector2 = Vector2(2.0, 97.0)
@export var flooded_stump_scale: float = 1.0
## Four stepped pond basins in the beaver-dam marsh: (x, z, outer radius, depth).
@export var stepped_ponds: PackedVector4Array = PackedVector4Array([
	Vector4(-10.0, 93.0, 7.0, 1.4),
	Vector4(2.0, 98.0, 8.0, 1.8),
	Vector4(-6.0, 105.0, 6.0, 1.2),
	Vector4(2.0, 106.0, 5.0, 1.6),
])
## Salt corridor thermals and the tall karst thermal.
@export var salt_thermal_positions: PackedVector2Array = PackedVector2Array([
	Vector2(-80.0, -14.0),
	Vector2(-90.0, 2.0),
	Vector2(-80.0, 18.0),
])
@export var salt_thermal_strength: float = 12.0
@export var salt_thermal_stamina: float = 30.0
@export var karst_thermal_position: Vector2 = Vector2(58.0, -52.0)
@export var karst_thermal_strength: float = 20.0
@export var karst_thermal_stamina: float = 50.0
## Tailwind currents in the salt corridor: (x, z, direction_x, direction_z).
@export var wind_current_specs: PackedVector4Array = PackedVector4Array([
	Vector4(-70.0, -4.0, 1.0, 0.18),
	Vector4(-74.0, 16.0, 1.0, -0.12),
])
@export var wind_current_speed: float = 16.0

@export_group("Wood Bison Herds")
## Three herds: the main one on the salt plains' western grassy edge, one in the
## central-north boreal meadow by the river bend, and a smaller one on the
## southern delta flats near the tower. Counts add up to 24 animals.
@export var bison_herd_centers: PackedVector2Array = PackedVector2Array([
	Vector2(-80.0, 40.0),
	Vector2(30.0, -62.0),
	Vector2(34.0, 96.0),
])
@export var bison_herd_radii: PackedFloat32Array = PackedFloat32Array([9.0, 12.0, 8.0])
@export var bison_herd_counts: PackedInt32Array = PackedInt32Array([11, 8, 5])
@export var bison_scale: Vector2 = Vector2(0.95, 1.15)
## Low-flying discovery volume over each herd: radius and half height, in metres.
@export var bison_discovery_radius: float = 30.0
@export var bison_discovery_height: float = 7.0

@export_group("Golden Hour Viewpoints")
## Seconds the bird must rest on a viewpoint before the camera pan and postcard.
@export var viewpoint_linger_seconds: float = 1.2
## How close to the marker a resting bird still counts as being on the viewpoint.
@export var viewpoint_linger_radius: float = 9.0
## Camera pan: ease onto the landmark, hold the framing, then ease back to the bird.
@export var viewpoint_pan_in_sec: float = 1.0
@export var viewpoint_pan_hold_sec: float = 1.6
@export var viewpoint_pan_out_sec: float = 1.1
## How far from the landmark the shot sits, and how high above it.
@export var viewpoint_frame_distance: float = 30.0
@export var viewpoint_frame_height: float = 10.0
## Radius of the stacked stones that mark each viewpoint, in metres.
@export var viewpoint_marker_radius: float = 0.30

@export_group("Rare Collectibles")
## How close the bird must come to pick up a hidden feather or pebble, in metres.
@export var rare_pickup_radius: float = 2.6

@export_group("Forage")
## Shoreline forage pickups for the Whooping Crane: snails, nymphs, tubers and
## frogs placed across the real Wetlands habitats of the stopover.
## How close the bird must come (skimming, walking or landing) to collect one.
@export var forage_pickup_radius: float = 2.2
## Total forage pickups across the stopover; GameState.FORAGE_TOTAL matches this.
const FORAGE_PICKUP_TOTAL: int = 12

var _rolling := FastNoiseLite.new()
var _hummocks := FastNoiseLite.new()
var _species := FastNoiseLite.new()
var _landmarks: Array[Landmark] = []
## (x, z, radius, height) of every flattened landmark pad, with the blend width
## for each pad in `_landmark_pad_falloffs`.
var _landmark_pads: PackedVector4Array = PackedVector4Array()
var _landmark_pad_falloffs: PackedFloat32Array = PackedFloat32Array()
## (x, z, radius, floor height) of every terrain cut-out, with its blend width in
## `_landmark_pit_falloffs`.
var _landmark_pits: PackedVector4Array = PackedVector4Array()
var _landmark_pit_falloffs: PackedFloat32Array = PackedFloat32Array()
## (x, z, radius) of every water-plane hole, so a dry pit is not flooded.
var _water_holes: PackedVector3Array = PackedVector3Array()
## Stepped pond basins: (x, z, radius, floor height) and their blend widths.
var _pond_pits: PackedVector4Array = PackedVector4Array()
var _pond_pit_falloffs: PackedFloat32Array = PackedFloat32Array()
## Dry benches stepping up around each basin: (x, z, radius, height).
var _pond_rims: PackedVector4Array = PackedVector4Array()
var _pond_rim_falloffs: PackedFloat32Array = PackedFloat32Array()
## Lowest terrain height the mesh may reach, lowered for any deep cut-out.
var _terrain_floor: float = 0.0
var _discovered: Dictionary = {}
## Cinematic camera shared by the Golden Hour viewpoints.
var _golden_hour_camera: GoldenHourCamera = null
## Optional stamina course manager placed by _place_stamina_courses().
var _stamina_course_manager: Node = null

func _ready() -> void:
	_terrain_floor = water_level - 1.6
	_configure_noise()
	_configure_landmarks()
	_build_terraced_ponds()
	_create_golden_hour_camera()
	_create_perches()
	_create_viewpoints()
	_build_terrain()
	_build_water()
	_build_southern_apron()
	_place_southern_dressing()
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

## Builds the landmark list and samples every pad height from the bare terrain
## before any pad is applied, so neighbouring pads never stack their flattening.
func _configure_landmarks() -> void:
	var park_sign := _make_landmark("Wood Buffalo Entrance", "ParkSign", MODEL_PARK_SIGN, park_sign_position, park_sign_yaw_deg, park_sign_scale, 5.0, 0.30, true)
	park_sign.collision_layer = LAYER_PARK_SIGN
	park_sign.tree_clearance = 2.0
	# The sinkhole is a sunken bowl, so its terrain is cut away below the pit rim
	# instead of being flattened across it. The pad itself is sized from the model,
	# which keeps the forest-floor apron flush and the trees off the rim.
	var karst := _make_landmark("Karst Sinkhole", "KarstSinkhole", MODEL_KARST, karst_position, karst_yaw_deg, karst_scale, 0.0, 0.0, false)
	karst.pit_radius = 6.0
	karst.pit_falloff = 3.0
	karst.pit_depth = 3.5
	# The refreshed salt sheet is ~52 m across at this scale, so the pad is sized
	# from the model to keep the crust flush and the trees clear of the whole sheet.
	var salt_plains := _make_landmark("Salt Plains", "SaltPlains", MODEL_SALT_PLAINS, salt_plains_position, salt_plains_yaw_deg, salt_plains_scale, 0.0, 0.40, false)
	salt_plains.pad_falloff = 12.0
	# Let the main herd graze the grassy apron rather than the bare salt crust.
	salt_plains.bison_avoid_radius = 31.0
	# Trees frame the sheet from its outer meadow, keeping the pan and its rim open.
	salt_plains.tree_clearance = 4.0
	var delta_tower := _make_landmark("Peace–Athabasca Delta Tower", "DeltaTower", MODEL_DELTA_TOWER, delta_tower_position, delta_tower_yaw_deg, delta_tower_scale, 6.0, 0.55, true)
	delta_tower.collision_layer = LAYER_DELTA_TOWER
	delta_tower.tree_clearance = 10.0
	# The dam spans the existing river channel: its own banks meet the shore, so
	# no pad is flattened and the model is seated at the water line.
	var beaver_dam := _make_landmark("World's Largest Beaver Dam", "BeaverDam", MODEL_BEAVER_DAM, beaver_dam_position, beaver_dam_yaw_deg, beaver_dam_scale, 0.0, beaver_dam_pad_above_water, false)
	beaver_dam.flatten = false
	beaver_dam.pad_fixed = true
	beaver_dam.tree_clearance = 4.0
	_landmarks = [park_sign, karst, salt_plains, delta_tower, beaver_dam]

	# The six sub-zone props are dressing, not sightseeing targets: they flatten
	# pads and keep trees/herds clear, but never emit a discovery.
	_landmarks.append(_make_subzone_prop(
		"Salt Mound Perch", "SaltMoundPerch", MODEL_SALT_MOUND_PERCH,
		salt_perch_position, salt_perch_yaw_deg, salt_perch_scale,
		3.0, 0.16, 5.0, 0.0, false, true
	))
	_landmarks.append(_make_subzone_prop(
		"Karst Limestone Ledge", "KarstLimestoneLedge", MODEL_KARST_LEDGE,
		karst_ledge_position, karst_ledge_yaw_deg, karst_ledge_scale,
		4.0, 0.10, 8.0, 0.0, false, true
	))
	_landmarks.append(_make_subzone_prop(
		"Bison Blind", "BisonBlind", MODEL_BISON_BLIND,
		bison_blind_position, bison_blind_yaw_deg, bison_blind_scale,
		4.0, 0.10, 8.0, 20.0, false, true
	))
	_landmarks.append(_make_subzone_prop(
		"Fallen Log Perch", "FallenLogPerch", MODEL_FALLEN_LOG_PERCH,
		fallen_log_position, fallen_log_yaw_deg, fallen_log_scale,
		3.5, 0.10, 6.0, 12.0, false, true
	))
	_landmarks.append(_make_subzone_prop(
		"Beaver Lodge", "BeaverLodge", MODEL_BEAVER_LODGE,
		beaver_lodge_position, beaver_lodge_yaw_deg, beaver_lodge_scale,
		4.0, 0.14, 4.0, 8.0, false, true
	))
	_landmarks.append(_make_subzone_prop(
		"Flooded Stump", "FloodedStump", MODEL_FLOODED_STUMP,
		flooded_stump_position, 0.0, flooded_stump_scale,
		0.0, 0.03, 0.0, 3.0, true, false
	))

	for landmark in _landmarks:
		if landmark.pad_radius <= 0.0 or landmark.node_name == "BeaverDam":
			var bounds := _model_local_bounds(landmark.model_path)
			if landmark.pad_radius <= 0.0:
				landmark.pad_radius = _footprint_radius(bounds) * landmark.scale + landmark_pad_margin
			landmark.half_extents = Vector2(
				maxf(absf(bounds.position.x), absf(bounds.end.x)),
				maxf(absf(bounds.position.z), absf(bounds.end.z))
			) * landmark.scale
			if landmark.node_name == "BeaverDam":
				# A long, narrow capsule keeps reeds and trees off the dam without
				# clearing a huge circle out of the southern marsh.
				landmark.keepout_half_length = landmark.half_extents.x
				landmark.keepout_radius = landmark.half_extents.y + 1.0
		var ground := _height_at(landmark.position.x, landmark.position.y)
		landmark.pad_height = (
			water_level + landmark.pad_above_water
			if landmark.pad_fixed
			else maxf(ground, water_level + landmark.pad_above_water)
		)
	for landmark in _landmarks:
		if landmark.flatten:
			_landmark_pads.append(Vector4(
				landmark.position.x, landmark.position.y, landmark.pad_radius, landmark.pad_height
			))
			_landmark_pad_falloffs.append(
				landmark.pad_falloff if landmark.pad_falloff > 0.0 else landmark_pad_falloff
			)
		if landmark.pit_depth <= 0.0:
			continue
		var floor_height := landmark.pad_height - landmark.pit_depth * landmark.scale
		_landmark_pits.append(Vector4(
			landmark.position.x, landmark.position.y, landmark.pit_radius * landmark.scale, floor_height
		))
		_landmark_pit_falloffs.append(landmark.pit_falloff * landmark.scale)
		_terrain_floor = minf(_terrain_floor, floor_height - 0.1)
		if floor_height < water_level:
			# The water plane would otherwise flood the pit and hide its pool. The hole
			# only has to clear the pit mouth: the forest-floor apron hides the rest.
			_water_holes.append(Vector3(
				landmark.position.x,
				landmark.position.y,
				landmark.pit_radius * landmark.scale + 1.0
			))

## Local-space bounds of a model, instantiated just long enough to measure it.
func _model_local_bounds(model_path: String) -> AABB:
	var model := _instantiate_model(model_path)
	if model == null:
		return AABB()
	var bounds := _model_bounds(model)
	model.free()
	return bounds

## Distance from a model's origin to the furthest corner of its bounds, so a pad
## sized from it always covers the whole prop at the landmark's scale.
func _footprint_radius(bounds: AABB) -> float:
	var low := bounds.position
	var high := bounds.end
	return maxf(
		maxf(Vector2(low.x, low.z).length(), Vector2(low.x, high.z).length()),
		maxf(Vector2(high.x, low.z).length(), Vector2(high.x, high.z).length())
	)

## Arguments follow Landmark's fields: name, node name, model, XZ, yaw, scale,
## pad radius, pad height above the water line, solid.
func _make_landmark(
	display_name: String,
	node_name: String,
	model_path: String,
	landmark_pos: Vector2,
	yaw_deg: float,
	landmark_scale: float,
	pad_radius: float,
	pad_above_water: float,
	solid: bool
) -> Landmark:
	var landmark := Landmark.new()
	landmark.display_name = display_name
	landmark.node_name = node_name
	landmark.model_path = model_path
	landmark.position = landmark_pos
	landmark.yaw_deg = yaw_deg
	landmark.scale = landmark_scale
	landmark.pad_radius = pad_radius
	landmark.pad_above_water = pad_above_water
	landmark.solid = solid
	return landmark

## Dressing prop variant of `_make_landmark`: same placement and keepouts, but it
## never fires a discovery and can be pinned to the water line instead of ground.
func _make_subzone_prop(
	display_name: String,
	node_name: String,
	model_path: String,
	prop_position: Vector2,
	yaw_deg: float,
	prop_scale: float,
	pad_radius: float,
	pad_above_water: float,
	tree_clearance: float,
	bison_avoid_radius: float,
	pad_fixed: bool,
	flatten: bool
) -> Landmark:
	var landmark := _make_landmark(
		display_name, node_name, model_path, prop_position, yaw_deg, prop_scale,
		pad_radius, pad_above_water, false
	)
	landmark.discoverable = false
	landmark.tree_clearance = tree_clearance
	landmark.bison_avoid_radius = bison_avoid_radius
	landmark.pad_fixed = pad_fixed
	landmark.flatten = flatten
	return landmark

## Terrain height at a world XZ, shared by the mesh, the collider and prop placement.
func _height_at(x: float, z: float) -> float:
	var ridge := _ridge_sample(x, z)
	var height := lerpf(marsh_floor, ridge.y, ridge.x)
	height += _rolling.get_noise_2d(x, z) * marsh_relief
	height += _hummocks.get_noise_2d(x, z) * hummock_relief * ridge.x

	var river_cut := 1.0 - smoothstep(river_width * 0.5, river_width, absf(x - _river_x_at(z)))
	height = lerpf(height, water_level - river_depth, river_cut)

	var spawn_blend := 1.0 - smoothstep(spawn_flat_radius * 0.55, spawn_flat_radius, Vector2(x, z).length())
	height = lerpf(height, landing_height, spawn_blend)
	var nest_flat := water_level + nest_flat_above_water
	var nest_blend := 1.0 - smoothstep(nest_flat_radius * 0.5, nest_flat_radius, (Vector2(x, z) - nest_position).length())
	height = lerpf(height, nest_flat, nest_blend)

	# Landmarks sit on level pads so their bases meet the ground without a seam.
	for i in _landmark_pads.size():
		var pad := _landmark_pads[i]
		var pad_blend := 1.0 - smoothstep(
			pad.z, pad.z + _landmark_pad_falloffs[i], (Vector2(x, z) - Vector2(pad.x, pad.y)).length()
		)
		height = lerpf(height, pad.w, pad_blend)

	# Cut-outs drop the ground under a sunken model, so the terrain cannot fill a
	# pit back in. They are applied last so they win over the pad flattening.
	for i in _landmark_pits.size():
		var pit := _landmark_pits[i]
		var pit_blend := 1.0 - smoothstep(
			pit.z, pit.z + _landmark_pit_falloffs[i], (Vector2(x, z) - Vector2(pit.x, pit.y)).length()
		)
		if pit_blend > 0.0:
			height = lerpf(height, pit.w, pit_blend)

	# Stepped pond basins cut after the landmark pads, then dry benches step back
	# up around the rim so the pit reads as a terraced floodplain, not a hole.
	for i in _pond_pits.size():
		var pond_pit := _pond_pits[i]
		var pond_pit_blend := 1.0 - smoothstep(
			pond_pit.z,
			pond_pit.z + _pond_pit_falloffs[i],
			(Vector2(x, z) - Vector2(pond_pit.x, pond_pit.y)).length()
		)
		if pond_pit_blend > 0.0:
			height = lerpf(height, pond_pit.w, pond_pit_blend)
	for i in _pond_rims.size():
		var pond_rim := _pond_rims[i]
		var pond_rim_blend := 1.0 - smoothstep(
			pond_rim.z,
			pond_rim.z + _pond_rim_falloffs[i],
			(Vector2(x, z) - Vector2(pond_rim.x, pond_rim.y)).length()
		)
		height = lerpf(height, pond_rim.w, pond_rim_blend)

	return clampf(height, _terrain_floor, max_terrain_height)

## Ridge weight (0..1) and peak height at a world XZ; the tree scatter reads the
## weight too, so the forest thickens over the same dry ridges the terrain raises.
func _ridge_sample(x: float, z: float) -> Vector2:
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
	return Vector2(ridge_weight, ridge_peak)

## Centre line of the winding river channel at a given Z.
func _river_x_at(z: float) -> float:
	return river_offset + river_amplitude * sin((z + river_phase) * river_frequency)

## Distance from a world XZ to the nearest landmark keepout edge; negative inside.
## `skip_node_name` lets a prop placed against one landmark ignore that landmark.
func _landmark_clearance_at(x: float, z: float, skip_node_name: String = "") -> float:
	var closest := INF
	for landmark in _landmarks:
		if landmark.node_name == skip_node_name:
			continue
		closest = minf(closest, _landmark_clearance_for(landmark, x, z))
	return closest

## Clearance trees keep from every landmark, including that landmark's own open
## sightline margin, so the salt sheet, tower and dam stay framed but unobstructed.
func _tree_clearance_at(x: float, z: float) -> float:
	var closest := INF
	for landmark in _landmarks:
		closest = minf(closest, _landmark_clearance_for(landmark, x, z) - landmark.tree_clearance)
	return closest

## Distance from a world XZ to one landmark's keepout edge; negative inside.
func _landmark_clearance_for(landmark: Landmark, x: float, z: float) -> float:
	var point := Vector2(x, z)
	if landmark.keepout_half_length > 0.0:
		var yaw := deg_to_rad(landmark.yaw_deg)
		var axis := Vector2(cos(yaw), -sin(yaw))
		var start := landmark.position - axis * landmark.keepout_half_length
		var end := landmark.position + axis * landmark.keepout_half_length
		var nearest := Geometry2D.get_closest_point_to_segment(point, start, end)
		return point.distance_to(nearest) - landmark.keepout_radius
	return point.distance_to(landmark.position) - landmark.pad_radius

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
	var shader := load("res://shaders/stylized_water.gdshader") as Shader
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("shallow_color", water_tint)

	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = _build_water_mesh()
	water.material_override = material
	water.position = Vector3(0.0, water_level, 0.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

## Flat water surface as a grid rather than one quad, so it can be holed under any
## cut-out whose floor sinks below the water line: the karst pit stays dry and its
## emerald pool is the only water visible in it.
func _build_water_mesh() -> ArrayMesh:
	var cells := maxi(water_cells, 4)
	var step := water_size / float(cells)
	var half := water_size * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for iz in cells:
		for ix in cells:
			var x0 := -half + ix * step
			var z0 := -half + iz * step
			if _water_cell_holed(x0, z0, step):
				continue
			var p00 := Vector3(x0, 0.0, z0)
			var p10 := Vector3(x0 + step, 0.0, z0)
			var p01 := Vector3(x0, 0.0, z0 + step)
			var p11 := Vector3(x0 + step, 0.0, z0 + step)
			for vertex: Vector3 in [p00, p10, p11, p00, p11, p01]:
				surface.add_vertex(vertex)
	return surface.commit()

## True when a water cell touches a hole, so the hole always covers the full radius.
func _water_cell_holed(x0: float, z0: float, step: float) -> bool:
	for hole: Vector3 in _water_holes:
		var nearest := Vector2(
			maxf(absf(x0 + step * 0.5 - hole.x) - step * 0.5, 0.0),
			maxf(absf(z0 + step * 0.5 - hole.y) - step * 0.5, 0.0)
		)
		if nearest.length() < hole.z:
			return true
	return false

## Builds the four stepped pond basins in the beaver-dam marsh. Each basin is a
## terrain pit with three dry benches outside it and a shader disc at the water
## line, so the southern marsh reads as terraced floodplain. The pits and holes
## are recorded before the terrain/water meshes are built; the discs are added now.
func _build_terraced_ponds() -> void:
	for pond in stepped_ponds:
		var center := Vector2(pond.x, pond.y)
		var radius := pond.z
		var floor := water_level - pond.w
		_pond_pits.append(Vector4(center.x, center.y, radius, floor))
		_pond_pit_falloffs.append(radius * 0.5)
		# The big water plane is holed under the disc; the disc is the visible water.
		_water_holes.append(Vector3(center.x, center.y, radius * 1.02))
		# Benches step up away from the water: 0.05, 0.15, 0.27 m above the line.
		var bench_offsets := [1.0, 2.8, 4.8]
		var bench_heights := [0.05, 0.15, 0.27]
		for i in bench_offsets.size():
			_pond_rims.append(Vector4(
				center.x, center.y, radius + bench_offsets[i],
				water_level + bench_heights[i]
			))
			_pond_rim_falloffs.append(1.8)
		_add_pond_water(center, radius * 1.02, water_level + 0.01)

## Flat shader disc covering one pond basin at the water line.
func _add_pond_water(center: Vector2, radius: float, height: float) -> void:
	var shader := load("res://shaders/stylized_water.gdshader") as Shader
	if shader == null:
		return
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("shallow_color", water_tint)
	material.set_shader_parameter("deep_color", water_tint.darkened(0.45))
	material.set_shader_parameter("edge_fade_distance", 2.5)
	material.set_shader_parameter("foam_width", 0.4)
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.08
	disc.radial_segments = 48
	var water := MeshInstance3D.new()
	water.name = "PondWater"
	water.mesh = disc
	water.material_override = material
	water.position = Vector3(center.x, height - 0.03, center.y)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

## Covers the boxy southern terrain border with a low, fog-blended apron that
## rises from the marsh and fades into the existing horizon haze. The collision
## box keeps the player behind the same hidden edge.
func _build_southern_apron() -> void:
	var start_z := 114.0
	var end_z := 190.0
	var x_half := 165.0
	var step := 10.0
	var cols := int(x_half * 2.0 / step) + 1
	var rows := int((end_z - start_z) / step) + 1
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows - 1:
		var z0 := start_z + r * step
		var z1 := start_z + (r + 1) * step
		var h0 := _apron_height(z0)
		var h1 := _apron_height(z1)
		for c in cols - 1:
			var x0 := -x_half + c * step
			var x1 := -x_half + (c + 1) * step
			var colour0 := _apron_colour(x0, z0, h0)
			var colour1 := _apron_colour(x1, z0, h0)
			var colour2 := _apron_colour(x1, z1, h1)
			var colour3 := _apron_colour(x0, z1, h1)
			# Triangle (x0,z0), (x1,z0), (x1,z1)
			var normal := (Vector3(x1, h0, z0) - Vector3(x0, h0, z0)).cross(Vector3(x1, h1, z1) - Vector3(x0, h0, z0))
			if normal.y < 0.0:
				normal = -normal
			surface.set_normal(normal)
			surface.set_color(colour0)
			surface.add_vertex(Vector3(x0, h0, z0))
			surface.set_color(colour1)
			surface.add_vertex(Vector3(x1, h0, z0))
			surface.set_color(colour2)
			surface.add_vertex(Vector3(x1, h1, z1))
			# Triangle (x0,z0), (x1,z1), (x0,z1)
			normal = (Vector3(x1, h1, z1) - Vector3(x0, h0, z0)).cross(Vector3(x0, h1, z1) - Vector3(x0, h0, z0))
			if normal.y < 0.0:
				normal = -normal
			surface.set_normal(normal)
			surface.set_color(colour0)
			surface.add_vertex(Vector3(x0, h0, z0))
			surface.set_color(colour2)
			surface.add_vertex(Vector3(x1, h1, z1))
			surface.set_color(colour3)
			surface.add_vertex(Vector3(x0, h1, z1))
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var apron := MeshInstance3D.new()
	apron.name = "SouthernApron"
	apron.mesh = surface.commit()
	apron.material_override = material
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(apron)

	# A low invisible wall keeps the player from flying out of the hidden edge.
	var body := StaticBody3D.new()
	body.name = "SouthernApronBody"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(x_half * 2.0, 8.0, end_z - start_z + 4.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(0.0, 4.0, start_z + (end_z - start_z) * 0.5)
	body.add_child(shape)

func _apron_height(z: float) -> float:
	var t := clampf((z - 114.0) / (190.0 - 114.0), 0.0, 1.0)
	return lerpf(0.35, 7.0, smoothstep(0.0, 0.55, t)) + sin(t * PI) * 1.2

func _apron_colour(x: float, z: float, height: float) -> Color:
	var t := clampf((z - 114.0) / (190.0 - 114.0), 0.0, 1.0)
	var fog_t := smoothstep(0.35, 0.85, t)
	var colour := MUD_DEEP.lerp(Color(0.72, 0.77, 0.82, 1.0), fog_t)
	if height > water_level + 0.4:
		colour = colour.lerp(DRY_GRASS, clampf((height - water_level - 0.4) / 3.0, 0.0, 1.0) * 0.5)
	var facet := fmod(absf(sin(x * 0.7 + z * 1.3) * 43758.5453), 1.0)
	return colour.lightened((facet - 0.5) * 0.06)

## Reeds and a few flooded stumps along the hidden southern edge, so the apron
## base reads as marsh rather than a mesh seam.
func _place_southern_dressing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed + 77
	var candidates: Array[Transform3D] = []
	for i in 110:
		var x := rng.randf_range(-115.0, 115.0)
		var z := rng.randf_range(112.0, 124.0)
		var ground := _height_at(x, z)
		if z > 114.0:
			ground = _apron_height(z)
		if ground < water_level - 0.6 or ground > water_level + 1.4:
			continue
		if _landmark_clearance_at(x, z) < landmark_clearance:
			continue
		var scale := rng.randf_range(cattail_scale.x, cattail_scale.y)
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * scale)
		candidates.append(Transform3D(basis, Vector3(x, ground - 0.05, z)))
	_add_multimesh("SouthernReeds", MODEL_CATTAILS, candidates, false)

	for i in 4:
		var stump := _instantiate_model(MODEL_FLOODED_STUMP)
		if stump == null:
			continue
		stump.name = "SouthernFloodedStump%d" % i
		var x := rng.randf_range(-100.0, 100.0)
		var z := rng.randf_range(116.0, 124.0)
		var scale := rng.randf_range(0.8, 1.2)
		stump.transform = Transform3D(
			Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale),
			Vector3(x, _apron_height(z) - 0.15, z)
		)
		add_child(stump)

func _populate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed
	_place_trees()
	_place_cattails(rng)
	_place_rocks(rng)
	_place_driftwood(rng)
	_place_nest()
	_place_landmarks()
	_place_beaver_dam_cattails(rng)
	_place_bison_herds()
	_place_subzone_flows()
	_place_stamina_courses()
	_place_companion_birds()
	_place_rare_collectibles()
	_place_forage_pickups()
	_place_forage_spots()

func _place_trees() -> void:
	var spruce: Array[Transform3D] = []
	var tamarack: Array[Transform3D] = []
	for tree_transform in tree_slots():
		var origin := tree_transform.origin
		if _species.get_noise_2d(origin.x, origin.z) > 0.0:
			tamarack.append(tree_transform)
		else:
			spruce.append(tree_transform)

	_add_multimesh("SpruceTrees", MODEL_SPRUCE, spruce, true)
	_add_multimesh("TamarackTrees", MODEL_TAMARACK, tamarack, true)

## Every accepted tree slot: the forest belts plus a lighter ring across the outer
## meadows. Both passes share the same grounding and keepout tests.
func tree_slots() -> Array[Transform3D]:
	var slots := _forest_tree_slots()
	slots.append_array(_meadow_tree_slots())
	return slots

## Dense forest on the dry ridges, around the Karst Sinkhole clearing, along the
## outer meadow framing the Salt Plains and on the river banks.
func _forest_tree_slots() -> Array[Transform3D]:
	var slots: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed
	var half := terrain_size * 0.5 - tree_spacing
	var x := -half
	while x <= half:
		var z := -half
		while z <= half:
			var px := x + rng.randf_range(-tree_spacing * 0.45, tree_spacing * 0.45)
			var pz := z + rng.randf_range(-tree_spacing * 0.45, tree_spacing * 0.45)
			z += tree_spacing
			if rng.randf() > tree_chance or not _in_forest_belt(px, pz):
				continue
			var ground := _tree_ground(px, pz, _tree_min_dryness_at(px, pz))
			if is_nan(ground):
				continue
			slots.append(_tree_transform(px, pz, ground, rng))
		x += tree_spacing
	return _thin(slots, max_trees, rng)

## A lighter scatter across the outer meadows, so the basin reads as boreal forest
## all the way into the fog instead of stopping at the ridges.
func _meadow_tree_slots() -> Array[Transform3D]:
	var slots: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed + 17
	var half := terrain_size * 0.5 - meadow_tree_spacing
	var x := -half
	while x <= half:
		var z := -half
		while z <= half:
			var px := x + rng.randf_range(-meadow_tree_spacing * 0.45, meadow_tree_spacing * 0.45)
			var pz := z + rng.randf_range(-meadow_tree_spacing * 0.45, meadow_tree_spacing * 0.45)
			z += meadow_tree_spacing
			var ring := smoothstep(
				meadow_ring_start,
				meadow_ring_start + meadow_ring_falloff,
				Vector2(px, pz).length()
			)
			if ring <= 0.0 or rng.randf() > meadow_tree_chance * ring:
				continue
			var ground := _tree_ground(px, pz, wet_tree_min_dryness)
			if is_nan(ground):
				continue
			slots.append(_tree_transform(px, pz, ground, rng))
		x += meadow_tree_spacing
	return _thin(slots, max_meadow_trees, rng)

## True inside a forest belt: dry ridge ground, the karst rim ring, the Salt Plains
## outer meadow or the river banks.
func _in_forest_belt(x: float, z: float) -> bool:
	if _ridge_sample(x, z).x >= ridge_tree_threshold:
		return true
	var point := Vector2(x, z)
	var karst := _landmark_named("KarstSinkhole")
	if karst != null:
		var karst_edge := point.distance_to(karst.position) - karst.pad_radius
		if karst_edge >= karst_tree_ring.x and karst_edge <= karst_tree_ring.y:
			return true
	var salt := _landmark_named("SaltPlains")
	if salt != null:
		var salt_edge := point.distance_to(salt.position) - salt.pad_radius
		if salt_edge >= salt_plains_tree_ring.x and salt_edge <= salt_plains_tree_ring.y:
			return true
	var bank := absf(x - _river_x_at(z)) - river_width * 0.5
	return bank >= river_bank_band.x and bank <= river_bank_band.y

## The outer meadows and river banks are wetter than the dry ridges, so their trees
## are allowed to stand lower without draining the marsh.
func _tree_min_dryness_at(x: float, z: float) -> float:
	if _is_wet_meadow(x, z):
		return minf(tree_min_dryness, wet_tree_min_dryness)
	return tree_min_dryness

func _is_wet_meadow(x: float, z: float) -> bool:
	var point := Vector2(x, z)
	var salt := _landmark_named("SaltPlains")
	if salt != null:
		var salt_edge := point.distance_to(salt.position) - salt.pad_radius
		if salt_edge >= salt_plains_tree_ring.x and salt_edge <= salt_plains_tree_ring.y:
			return true
	var bank := absf(x - _river_x_at(z)) - river_width * 0.5
	if bank >= river_bank_band.x and bank <= river_bank_band.y:
		return true
	return point.length() >= meadow_ring_start

## Ground height for a tree at this spot, or NAN when it is water, a keepout or a
## cleared sightline (spawn, nest mound, flight corridor, landmarks, bison lanes).
func _tree_ground(px: float, pz: float, min_dryness: float) -> float:
	var height := _height_at(px, pz)
	if height < water_level + min_dryness:
		return NAN
	if Vector2(px, pz).length() < spawn_flat_radius + 6.0:
		return NAN
	if (Vector2(px, pz) - nest_position).length() < nest_tree_clearance:
		return NAN
	if _corridor_distance(px, pz) < tree_corridor_clearance:
		return NAN
	if _tree_clearance_at(px, pz) < landmark_clearance:
		return NAN
	if _bison_lane_clearance_at(px, pz) < bison_lane_clearance:
		return NAN
	return height

func _tree_transform(px: float, pz: float, ground: float, rng: RandomNumberGenerator) -> Transform3D:
	var tree_mesh_scale := rng.randf_range(tree_scale.x, tree_scale.y)
	var tree_basis := Basis.from_euler(Vector3(
		rng.randf_range(-0.05, 0.05),
		rng.randf_range(0.0, TAU),
		rng.randf_range(-0.05, 0.05)
	)).scaled(Vector3.ONE * tree_mesh_scale)
	return Transform3D(tree_basis, Vector3(px, ground - 0.12, pz))

## Distance to the nearest bison meadow edge; trees stay out of the grazing lanes.
func _bison_lane_clearance_at(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var total := mini(bison_herd_centers.size(), bison_herd_radii.size())
	var closest := INF
	for index in total:
		closest = minf(closest, point.distance_to(bison_herd_centers[index]) - bison_herd_radii[index])
	return closest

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
			if _landmark_clearance_at(px, pz) < landmark_clearance:
				continue
			var cattail_mesh_scale := rng.randf_range(cattail_scale.x, cattail_scale.y)
			var cattail_basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * cattail_mesh_scale)
			candidates.append(Transform3D(cattail_basis, Vector3(px, height - 0.05, pz)))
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
			if _landmark_clearance_at(px, pz) < landmark_clearance:
				continue
			var rock_mesh_scale := rng.randf_range(rock_scale.x, rock_scale.y)
			var rock_basis := Basis.from_euler(Vector3(
				rng.randf_range(-0.08, 0.08),
				rng.randf_range(0.0, TAU),
				rng.randf_range(-0.08, 0.08)
			)).scaled(Vector3.ONE * rock_mesh_scale)
			candidates.append(Transform3D(rock_basis, Vector3(px, height - 0.18, pz)))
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
			if _landmark_clearance_at(px, pz) < landmark_clearance:
				continue
			var driftwood_mesh_scale := rng.randf_range(driftwood_scale.x, driftwood_scale.y)
			# The log is authored lying along X; yaw it and roll it slightly so
			# washed-up logs do not all sit the same way.
			var yaw := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			var roll := Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
			var driftwood_basis := (yaw * roll).scaled(Vector3.ONE * driftwood_mesh_scale)
			candidates.append(Transform3D(driftwood_basis, Vector3(px, height + 0.26 * driftwood_mesh_scale, pz)))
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
	var base_y := height - 0.08
	var top_y := base_y + 0.82 * nest_scale
	_add_nest_collider(base_y, top_y, 1.8 * nest_scale, nest_position.x, nest_position.y)
	model.transform = Transform3D(
		Basis(Vector3.UP, deg_to_rad(nest_yaw_deg)).scaled(Vector3.ONE * nest_scale),
		Vector3(nest_position.x, base_y, nest_position.y)
	)
	add_child(model)

## Static cylinder matching the nest mound's visible rim so birds can land on it.
## The base is sunk slightly below the pad, same as the model.
func _add_nest_collider(base_y: float, top_y: float, radius: float, center_x: float, center_z: float) -> void:
	var body := StaticBody3D.new()
	body.name = "CraneNestCollider"
	body.position = Vector3(center_x, 0.0, center_z)
	body.collision_layer = LAYER_NEST
	body.collision_mask = 0
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = top_y - base_y
	var shape_node := CollisionShape3D.new()
	shape_node.shape = shape
	shape_node.position.y = (base_y + top_y) * 0.5
	body.add_child(shape_node)

## Perch points are data-only nodes whose origin sits on the perch surface.
## The delta tower roof is flat at local y 8.45 and the park sign crossbeam top
## is flat at local y 2.02 in the authored GLBs; both are scaled by their
## landmark scale and placed on the sampled pad height.
func _create_perches() -> void:
	var delta := _landmark_named("DeltaTower")
	if delta != null:
		var surface_y := delta.pad_height - LANDMARK_GROUND_SINK + 8.45 * delta.scale + 0.02
		# The roof is the tower's railing viewpoint: it already overlooked the delta,
		# so it is promoted in place instead of growing a second marker.
		_add_viewpoint(
			"Delta Tower",
			Vector3(delta.position.x, surface_y, delta.position.y),
			deg_to_rad(delta.yaw_deg),
			22.0,
			delta,
			Vector3(delta.position.x, delta.pad_height, delta.position.y)
		)
	var sign_marker := _landmark_named("ParkSign")
	if sign_marker != null:
		# The crossbeam runs along the sign's local X, so turn the bird 90 degrees
		# to face along the beam when it perches.
		var surface_y := sign_marker.pad_height - LANDMARK_GROUND_SINK + 2.02 * sign_marker.scale + 0.02
		_add_perch(
			"Park Sign",
			Vector3(sign_marker.position.x, surface_y, sign_marker.position.y),
			deg_to_rad(sign_marker.yaw_deg + 90.0),
			16.0,
			2.6
		)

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

## The Golden Hour camera lives on the vista so the whole stopover stays one node.
func _create_golden_hour_camera() -> void:
	_golden_hour_camera = GoldenHourCamera.new()
	_golden_hour_camera.name = "GoldenHourCamera"
	_golden_hour_camera.pan_in_sec = viewpoint_pan_in_sec
	_golden_hour_camera.hold_sec = viewpoint_pan_hold_sec
	_golden_hour_camera.pan_out_sec = viewpoint_pan_out_sec
	_golden_hour_camera.frame_distance = viewpoint_frame_distance
	_golden_hour_camera.frame_height = viewpoint_frame_height
	_golden_hour_camera.pan_started.connect(_on_postcard_mode_started)
	_golden_hour_camera.pan_finished.connect(_on_postcard_mode_finished)
	add_child(_golden_hour_camera)

## Scenic perches over the salt plains, the karst bowl and the beaver dam. The
## delta tower's existing roof perch becomes the fourth one in `_create_perches`.
func _create_viewpoints() -> void:
	var salt := _landmark_named("SaltPlains")
	if salt != null:
		# On the grassy rim of the pan, turned back across the salt crust.
		var spot := salt.position + Vector2(salt.pad_radius * 0.92, salt.pad_radius * 0.3)
		_add_viewpoint(
			"Salt Plains Overlook",
			_viewpoint_on_ground("Salt Plains Overlook", spot),
			deg_to_rad(-115.0),
			18.0,
			salt,
			Vector3(salt.position.x, salt.pad_height, salt.position.y)
		)
	var karst := _landmark_named("KarstSinkhole")
	if karst != null:
		# Just outside the pit's blend ring: level ground for the cairn, with the
		# bowl dropping away in front of it.
		var rim := (karst.pit_radius + karst.pit_falloff) * karst.scale + 2.0
		var spot := karst.position + Vector2(-rim * 0.7, rim * 0.7)
		_add_viewpoint(
			"Karst Sinkhole Rim",
			_viewpoint_on_ground("Karst Sinkhole Rim", spot),
			deg_to_rad(40.0),
			16.0,
			karst,
			Vector3(karst.position.x, karst.pad_height - karst.pit_depth * karst.scale * 0.5, karst.position.y)
		)
	var dam := _landmark_named("BeaverDam")
	if dam != null:
		# On the shore at the dam's western end, looking east along the logs.
		var spot := Vector2(
			dam.position.x - dam.half_extents.x * 0.8,
			dam.position.y + dam.half_extents.y + 2.0
		)
		_add_viewpoint(
			"Beaver Dam Overlook",
			_viewpoint_on_ground("Beaver Dam Overlook", spot),
			deg_to_rad(90.0),
			18.0,
			dam,
			Vector3(dam.position.x, dam.pad_height + 1.0, dam.position.y)
		)

# South along the stepped ponds to the hidden horizon: a low cairn on the
	# apron edge, looking out over the terraced water.
	var overlook_spot := Vector2(-18.0, 110.0)
	_add_viewpoint(
		"Southern Pond Overlook",
		_viewpoint_on_ground("Southern Pond Overlook", overlook_spot),
		deg_to_rad(180.0),
		16.0,
		dam,
		Vector3(-8.0, water_level + 3.0, 150.0)
	)

## A viewpoint perch that also owns a Golden Hour postcard. It joins the same
## "perch_points" group as the plain perches, so E still snaps the bird onto it.
func _add_viewpoint(
	display_name: String,
	perch_position: Vector3,
	yaw_rad: float,
	prompt_radius: float,
	landmark: Landmark,
	focus_position: Vector3
) -> void:
	var viewpoint := GoldenHourViewpoint.new()
	viewpoint.name = "Viewpoint_%s" % display_name.replace(" ", "_")
	viewpoint.display_name = display_name
	viewpoint.position = perch_position
	viewpoint.rotation.y = yaw_rad
	viewpoint.prompt_radius = prompt_radius
	viewpoint.stamina_regen_multiplier = 2.6
	viewpoint.landmark_name = landmark.display_name
	viewpoint.postcard_fact = String(POSTCARD_FACTS.get(landmark.node_name, ""))
	viewpoint.focus_position = focus_position
	viewpoint.linger_radius = viewpoint_linger_radius
	viewpoint.linger_seconds = viewpoint_linger_seconds
	viewpoint.add_to_group("perch_points")
	viewpoint.viewpoint_entered.connect(_on_viewpoint_entered)
	add_child(viewpoint)

func _ground_or_water(spot: Vector2, clearance: float = 0.0) -> float:
	return maxf(_height_at(spot.x, spot.y), water_level + clearance)

## Drops the cairn for a ground viewpoint and returns the perch origin on top of it.
func _viewpoint_on_ground(display_name: String, spot: Vector2) -> Vector3:
	var ground := _ground_or_water(spot, 0.05)
	var marker_top := _add_viewpoint_marker(Vector3(spot.x, ground, spot.y), display_name)
	return Vector3(spot.x, ground + marker_top + 0.02, spot.y)

## A quiet trail cairn: three stacked flat stones with a small warm cap, so a
## viewpoint reads as a place to rest without shouting over the marsh.
func _add_viewpoint_marker(ground: Vector3, display_name: String) -> float:
	var marker := Node3D.new()
	marker.name = "ViewpointMarker_%s" % display_name.replace(" ", "_")
	marker.position = ground
	add_child(marker)

	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.52, 0.50, 0.45)
	stone.roughness = 0.9
	var cap := StandardMaterial3D.new()
	cap.albedo_color = Color(1.0, 0.92, 0.66)
	cap.emission_enabled = true
	cap.emission = Color(1.0, 0.82, 0.45)
	cap.emission_energy_multiplier = 1.3

	var heights := PackedFloat32Array([0.13, 0.12, 0.09])
	var widths := PackedFloat32Array([1.0, 0.74, 0.5])
	var base_y := 0.0
	for index in heights.size():
		var disc := CylinderMesh.new()
		disc.radial_segments = 6
		disc.top_radius = viewpoint_marker_radius * widths[index]
		disc.bottom_radius = viewpoint_marker_radius * widths[index] * 1.1
		disc.height = heights[index]
		var stone_node := MeshInstance3D.new()
		stone_node.name = "Stone%d" % (index + 1)
		stone_node.mesh = disc
		stone_node.material_override = cap if index == heights.size() - 1 else stone
		stone_node.position.y = base_y + heights[index] * 0.5
		stone_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.add_child(stone_node)
		base_y += heights[index]
	return base_y

func _on_viewpoint_entered(_landmark_name: String, focus_position: Vector3, perch_position: Vector3) -> void:
	if _golden_hour_camera == null:
		return
	_golden_hour_camera.play_pan(focus_position, perch_position)

## Golden Hour postcard mode: the cinematic camera owns the HUD suppression for
## the duration of the shot so the player can watch the landmark without overlay.
func _on_postcard_mode_started() -> void:
	GameState.set_postcard_mode(true)

func _on_postcard_mode_finished() -> void:
	GameState.set_postcard_mode(false)

## Five tucked-away finds: a pebble in the sinkhole bowl, a feather past the far
## end of the dam, one under the tower, one out on the salt pan and one behind the
## park sign. They are plain procedural meshes, so no new model file is needed.
func _place_rare_collectibles() -> void:
	var karst := _landmark_named("KarstSinkhole")
	if karst != null:
		# On the rim shelf just outside the bowl, so it rests on solid ground while
		# still reading as "down by the sinkhole".
		var rim := (karst.pit_radius + karst.pit_falloff) * karst.scale * 0.98
		var spot := karst.position + Vector2(rim * 0.72, rim * 0.68)
		_add_rare_collectible(
			"emerald_pebble", "Emerald Pebble",
			Vector3(spot.x, _ground_or_water(spot, 0.05), spot.y),
			RareCollectible.MeshKind.PEBBLE
		)
	var dam := _landmark_named("BeaverDam")
	if dam != null:
		# Tucked behind the far end of the dam, on the downstream bank.
		var spot := Vector2(
			dam.position.x + dam.half_extents.x * 0.92,
			dam.position.y - dam.half_extents.y - 2.0
		)
		_add_rare_collectible(
			"lodge_feather", "Lodge Feather",
			Vector3(spot.x, _ground_or_water(spot, 0.25), spot.y),
			RareCollectible.MeshKind.FEATHER
		)
	var tower := _landmark_named("DeltaTower")
	if tower != null:
		# The tower's body collider wraps its whole model, so the find sits just
		# outside that footprint, in the shade of the deck.
		var bounds := _model_local_bounds(MODEL_DELTA_TOWER)
		var half_span := maxf(absf(bounds.position.x), absf(bounds.end.x)) * tower.scale
		var axis := Vector2(cos(deg_to_rad(tower.yaw_deg)), -sin(deg_to_rad(tower.yaw_deg)))
		var spot := tower.position + axis * (half_span + 1.8)
		_add_rare_collectible(
			"tower_pebble", "Tower Pebble",
			Vector3(spot.x, tower.pad_height + 0.85, spot.y),
			RareCollectible.MeshKind.PEBBLE
		)
	var salt := _landmark_named("SaltPlains")
	if salt != null:
		# Out on the escarpment at the pan's western lip.
		var spot := salt.position + Vector2(-salt.pad_radius * 0.78, salt.pad_radius * 0.45)
		_add_rare_collectible(
			"salt_feather", "Salt Crust Feather",
			Vector3(spot.x, _ground_or_water(spot, 0.10), spot.y),
			RareCollectible.MeshKind.FEATHER
		)
	var sign_marker := _landmark_named("ParkSign")
	if sign_marker != null:
		# Behind the entrance sign, where a arriving bird would not look first.
		var spot := sign_marker.position + Vector2(-3.2, 2.8)
		_add_rare_collectible(
			"trailhead_pebble", "Trailhead Pebble",
			Vector3(spot.x, _ground_or_water(spot, 0.10) + 0.15, spot.y),
			RareCollectible.MeshKind.PEBBLE
		)

func _add_rare_collectible(
	collectible_id: String,
	display_name: String,
	collectible_pos: Vector3,
	kind: RareCollectible.MeshKind
) -> void:
	var collectible := RareCollectible.new()
	collectible.name = "Rare_%s" % collectible_id
	collectible.collectible_id = collectible_id
	collectible.display_name = display_name
	collectible.mesh_kind = kind
	collectible.pickup_radius = rare_pickup_radius
	collectible.position = collectible_pos
	add_child(collectible)

## Twelve shoreline forage pickups across the stopover's real habitats:
## freshwater snails on the river bends and beaver dam pond edges, aquatic nymphs
## inside the cattail marsh banks, bulrush tubers on the Salt Plains margins and
## marsh frogs in the Karst Sinkhole pools. Each one is a small procedural
## pickup that the bird can skim, walk up to or land beside.
func _place_forage_pickups() -> void:
	var placements := [
		# Freshwater snails / clams: shallow river bends along the winding channel.
		{ "id": "forage_snail_river_north", "name": "Freshwater Snail", "kind": ForagePickup.Kind.SNAIL, "pos": Vector2(30.6, -44.0) },
		{ "id": "forage_snail_river_mid", "name": "Freshwater Snail", "kind": ForagePickup.Kind.SNAIL, "pos": Vector2(-10.6, -76.0) },
		{ "id": "forage_snail_river_south", "name": "Freshwater Snail", "kind": ForagePickup.Kind.SNAIL, "pos": Vector2(6.7, -92.0) },
		# Freshwater snails / clams: pond edge of the World's Largest Beaver Dam.
		{ "id": "forage_snail_dam_pond", "name": "Freshwater Snail", "kind": ForagePickup.Kind.SNAIL, "pos": Vector2(26.0, 84.0) },
		# Aquatic beetle / dragonfly nymphs: tucked inside the cattail marsh banks.
		{ "id": "forage_nymph_bank_east", "name": "Aquatic Nymph", "kind": ForagePickup.Kind.NYMPH, "pos": Vector2(26.0, -58.0) },
		{ "id": "forage_nymph_bank_west", "name": "Aquatic Nymph", "kind": ForagePickup.Kind.NYMPH, "pos": Vector2(-7.9, -66.0) },
		{ "id": "forage_nymph_dam_cattails_a", "name": "Aquatic Nymph", "kind": ForagePickup.Kind.NYMPH, "pos": Vector2(22.0, 82.0) },
		{ "id": "forage_nymph_dam_cattails_b", "name": "Aquatic Nymph", "kind": ForagePickup.Kind.NYMPH, "pos": Vector2(0.0, 76.0) },
		# Bulrush tubers: muddy margins near the Salt Plains sheet.
		{ "id": "forage_tuber_salt_west", "name": "Bulrush Tuber", "kind": ForagePickup.Kind.TUBER, "pos": Vector2(-80.0, 16.0) },
		{ "id": "forage_tuber_salt_south", "name": "Bulrush Tuber", "kind": ForagePickup.Kind.TUBER, "pos": Vector2(-48.0, 44.0) },
		# Small marsh frogs: wet pools around the Karst Sinkhole clearing.
		{ "id": "forage_frog_karst_east", "name": "Marsh Frog", "kind": ForagePickup.Kind.FROG, "pos": Vector2(54.0, -26.0) },
		{ "id": "forage_frog_karst_west", "name": "Marsh Frog", "kind": ForagePickup.Kind.FROG, "pos": Vector2(28.0, -42.0) },
	]
	if placements.size() != FORAGE_PICKUP_TOTAL:
		push_warning("WoodBuffaloVista: expected %d forage pickups, placed %d" % [FORAGE_PICKUP_TOTAL, placements.size()])
	for placement in placements:
		_add_forage_pickup(
			placement["id"] as String,
			placement["name"] as String,
			placement["kind"] as int,
			placement["pos"] as Vector2,
		)

func _add_forage_pickup(pickup_id: String, display_name: String, kind: int, spot: Vector2) -> void:
	var point := Vector2(spot.x, spot.y)
	# Nudge pickups out of any landmark interior so they read as margin finds
	# rather than sitting on a pad or inside a dam bank.
	for _i in 6:
		var worst := 0.0
		var nearest: Landmark = null
		for landmark in _landmarks:
			var clearance := _landmark_clearance_for(landmark, point.x, point.y)
			if clearance < worst:
				worst = clearance
				nearest = landmark
		if worst >= 0.0 or nearest == null:
			break
		var push := Vector2(point.x - nearest.position.x, point.y - nearest.position.y)
		if push == Vector2.ZERO:
			push = Vector2(1.0, 0.0)
		push = push.normalized()
		var radius := nearest.pad_radius
		if nearest.keepout_half_length > 0.0:
			radius = nearest.keepout_radius
		point += push * (absf(worst) + radius * 0.5 + 1.5)

	var height := maxf(_height_at(point.x, point.y), water_level + 0.06)
	var pickup := ForagePickup.new()
	pickup.name = "Forage_%s" % pickup_id
	pickup.pickup_id = pickup_id
	pickup.display_name = display_name
	pickup.kind = kind as ForagePickup.Kind
	pickup.pickup_radius = forage_pickup_radius
	pickup.position = Vector3(point.x, height, point.y)
	add_child(pickup)

## Places each sightseeing landmark on its flat pad, with a box collider for the
## solid ones and a proximity area that reports the discovery to the HUD.
func _place_landmarks() -> void:
	for landmark in _landmarks:
		_place_landmark(landmark)

func _place_landmark(landmark: Landmark) -> void:
	var model := _instantiate_model(landmark.model_path)
	if model == null:
		return
	# The pad is flat at the height sampled before any pad or cut-out was applied, so
	# the model sits on its clearing rather than on the floor of a sunken pit.
	var ground := landmark.pad_height
	var landmark_basis := Basis(Vector3.UP, deg_to_rad(landmark.yaw_deg)).scaled(Vector3.ONE * landmark.scale)

	var root := Node3D.new()
	root.name = landmark.node_name
	root.transform = Transform3D(landmark_basis, Vector3(landmark.position.x, ground - LANDMARK_GROUND_SINK, landmark.position.y))
	model.name = "Model"
	root.add_child(model)
	add_child(root)

	if landmark.solid and landmark.discoverable:
		_add_landmark_collision(landmark, model, landmark_basis, ground, landmark.collision_layer)
	if landmark.discoverable:
		_add_landmark_discovery(landmark, ground)

## Solid landmarks get one box around the model's bounds, in world space, so the
## bird bumps into the sign and tower instead of flying through them.
func _add_landmark_collision(
	landmark: Landmark,
	model: Node3D,
	landmark_basis: Basis,
	ground: float,
	collision_layer: int
) -> void:
	var bounds := _model_bounds(model)
	if bounds.size.is_zero_approx():
		return
	var centre := bounds.get_center()
	var box := BoxShape3D.new()
	box.size = bounds.size * landmark.scale
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = box

	var body := StaticBody3D.new()
	body.name = landmark.node_name + "Body"
	body.collision_layer = collision_layer
	body.collision_mask = 0
	body.add_child(collision)
	body.transform = Transform3D(
		Basis(Vector3.UP, deg_to_rad(landmark.yaw_deg)),
		Vector3(landmark.position.x, ground - LANDMARK_GROUND_SINK + centre.y * landmark.scale, landmark.position.y)
			+ landmark_basis * Vector3(centre.x, 0.0, centre.z)
	)
	add_child(body)

## Sphere the bird has to enter to discover the landmark. Fires once per landmark.
func _add_landmark_discovery(landmark: Landmark, ground: float) -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = landmark_discovery_radius
	_add_discovery_area(
		landmark.node_name + "Discovery",
		landmark.display_name,
		Vector3(landmark.position.x, ground + landmark_discovery_height, landmark.position.y),
		sphere
	)

## Proximity volume that reports a one-off discovery to the HUD. The bird has to fly
## into it, so the volume doubles as the "get close enough to notice this" trigger.
## `discovery_key` keeps several volumes (one per bison herd) firing independently
## while all of them report the same display name.
func _add_discovery_area(
	node_name: String,
	display_name: String,
	centre: Vector3,
	shape: Shape3D,
	discovery_key: String = ""
) -> void:
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = shape

	var area := Area3D.new()
	area.name = node_name
	area.collision_layer = 0
	area.collision_mask = 1
	area.position = centre
	area.add_child(collision)
	var key := discovery_key if not discovery_key.is_empty() else display_name
	area.body_entered.connect(_on_discovery_body_entered.bind(display_name, centre, key))
	add_child(area)

func _on_discovery_body_entered(body: Node3D, display_name: String, centre: Vector3, discovery_key: String) -> void:
	if not body is CharacterBody3D or _discovered.has(discovery_key):
		return
	_discovered[discovery_key] = true
	landmark_discovered.emit(display_name, centre)
	landmark_discovery_id.emit(discovery_key, display_name, centre)

## Reed bed along the channel banks around the dam. The scattered cattails keep
## out of the dam's capsule, so this plants a guaranteed cluster in the shallows.
func _place_beaver_dam_cattails(rng: RandomNumberGenerator) -> void:
	if beaver_dam_cattails <= 0:
		return
	var dam := _landmark_named("BeaverDam")
	if dam == null:
		return
	var candidates: Array[Transform3D] = []
	var half_length := dam.keepout_half_length
	var half_depth := dam.keepout_radius
	var yaw := deg_to_rad(dam.yaw_deg)
	var along := Vector2(cos(yaw), -sin(yaw))
	var across := Vector2(sin(yaw), cos(yaw))
	for attempt in beaver_dam_cattails * 16:
		if candidates.size() >= beaver_dam_cattails:
			break
		# A long band on both sides of the dam, just outside its bank footprint.
		var u := rng.randf_range(-half_length, half_length)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var v := side * rng.randf_range(half_depth * 0.8, half_depth + 6.0)
		var px := dam.position.x + along.x * u + across.x * v
		var pz := dam.position.y + along.y * u + across.y * v
		var height := _height_at(px, pz)
		# Reeds stand in the shallows either side of the channel's water line.
		if height < water_level - 0.5 or height > water_level + 0.25:
			continue
		if _landmark_clearance_at(px, pz, "BeaverDam") < landmark_clearance:
			continue
		var cattail_mesh_scale := rng.randf_range(cattail_scale.x, cattail_scale.y)
		var cattail_basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * cattail_mesh_scale)
		candidates.append(Transform3D(cattail_basis, Vector3(px, height - 0.05, pz)))
	_add_multimesh("BeaverDamCattails", MODEL_CATTAILS, candidates, false)

## Three roaming wood bison herds. Each herd owns its own wander behaviour; this
## only hands it the terrain, a seed and the clearings to avoid.
func _place_bison_herds() -> void:
	var herd_total := mini(bison_herd_centers.size(), mini(bison_herd_radii.size(), bison_herd_counts.size()))
	if herd_total <= 0:
		return
	var avoid_circles := _bison_avoid_circles()
	for index in herd_total:
		var count := bison_herd_counts[index]
		if count <= 0:
			continue
		var centre := bison_herd_centers[index]
		var herd := WoodBisonHerd.new()
		herd.name = "WoodBisonHerd%d" % (index + 1)
		herd.herd_size = count
		herd.spawn_center = centre
		herd.spawn_radius = bison_herd_radii[index]
		herd.scale_range = bison_scale
		herd.water_level = water_level
		herd.bounds_radius = terrain_size * 0.5 - 8.0
		herd.height_sampler = _height_at
		herd.avoid_circles = avoid_circles
		herd.seed = 4127 + index * 101
		add_child(herd)

		var volume := CylinderShape3D.new()
		volume.radius = bison_discovery_radius
		volume.height = bison_discovery_height * 2.0
		var ground := _height_at(centre.x, centre.y)
		_add_discovery_area(
			"BisonHerd%dDiscovery" % (index + 1),
			"Wood Bison Herd",
			Vector3(centre.x, ground + bison_discovery_height, centre.y),
			volume,
			"WoodBisonHerd%d" % (index + 1)
		)

## Thermal columns and tailwind currents for the sightline sub-zones. The salt
## corridor gets three updrafts plus two eastward pushes; the karst gets one tall
## central lift. They are the same Area3D volumes used by the test scene.
func _place_subzone_flows() -> void:
	for index in salt_thermal_positions.size():
		var spot := salt_thermal_positions[index]
		_add_thermal(spot, salt_thermal_strength, salt_thermal_stamina, "SaltThermal%d" % (index + 1))
	_add_thermal(karst_thermal_position, karst_thermal_strength, karst_thermal_stamina, "KarstThermal")
	for spec in wind_current_specs:
		var wind := Vector3(spec.z, 0.0, spec.w).normalized()
		_add_wind_current(Vector2(spec.x, spec.y), wind, wind_current_speed)

func _add_thermal(spot: Vector2, strength: float, stamina: float, thermal_id: String) -> void:
	var scene := load(THERMAL_SCENE_PATH) as PackedScene
	if scene == null:
		push_warning("WoodBuffaloVista: missing thermal scene %s" % THERMAL_SCENE_PATH)
		return
	var thermal := scene.instantiate() as Area3D
	if thermal == null:
		return
	thermal.thermal_id = thermal_id
	# The column shape is centred on the root, so sit it on the ground plus half
	# its height to span the air above the marsh.
	thermal.position = Vector3(spot.x, _height_at(spot.x, spot.y) + 6.0, spot.y)
	thermal.strength = strength
	thermal.stamina_refill = stamina
	add_child(thermal)

func _add_wind_current(spot: Vector2, wind: Vector3, speed: float) -> void:
	var scene := load(WIND_CURRENT_SCENE_PATH) as PackedScene
	if scene == null:
		push_warning("WoodBuffaloVista: missing wind scene %s" % WIND_CURRENT_SCENE_PATH)
		return
	var current := scene.instantiate() as Area3D
	if current == null:
		return
	current.wind_direction = wind
	current.boost_speed = speed
	current.stamina_drain_multiplier = 0.35
	current.position = Vector3(spot.x, _height_at(spot.x, spot.y) + 6.0, spot.y)
	add_child(current)

## Adds the three non-timed wind-ribbon stamina courses. They are plain nodes in
## the vista, so they move with the stopover and survive the generated scene.
func _place_stamina_courses() -> void:
	if _stamina_course_manager != null:
		return
	var scene := load(STAMINA_COURSE_SCENE_PATH) as PackedScene
	if scene == null:
		push_warning("WoodBuffaloVista: missing stamina course scene %s" % STAMINA_COURSE_SCENE_PATH)
		return
	var manager := scene.instantiate() as Node
	if manager == null:
		return
	manager.name = "StaminaCourseManager"
	add_child(manager)
	_stamina_course_manager = manager

## Places three lone companion birds at quiet corners of the park for the Lost
## Flock bonus: the Salt Plains edge, the Karst Sinkhole rim and the Beaver Dam
## marsh. Each joins the trailing V-formation only after the player has taken off
## and flown within its join radius. Every bird owns a distinct deterministic
## slot index, so no two companions compete for one formation offset.
func _place_companion_birds() -> void:
	var specs := [
		{"companion_id": "MarshPartner", "position": Vector2(nest_position.x, nest_position.y), "slot_index": 0},
		{"companion_id": "BisonWatcher", "position": Vector2(fallen_log_position.x, fallen_log_position.y), "slot_index": 1},
		{"companion_id": "DamForager", "position": Vector2(beaver_dam_position.x, beaver_dam_position.y), "slot_index": 2},
		{"companion_id": "SinkholeSoarer", "position": Vector2(karst_thermal_position.x, karst_thermal_position.y), "slot_index": 3},
		{"companion_id": "SaltPlainsDrifter", "position": Vector2(salt_perch_position.x, salt_perch_position.y), "slot_index": 4},
		{"companion_id": "DeltaScout", "position": Vector2(delta_tower_position.x, delta_tower_position.y), "slot_index": 5},
	]
	for spec in specs:
		var scene := load(COMPANION_SCENE_PATH) as PackedScene
		if scene == null:
			push_warning("WoodBuffaloVista: missing companion scene %s" % COMPANION_SCENE_PATH)
			continue
		var companion := scene.instantiate() as CompanionBird
		if companion == null:
			continue
		companion.companion_id = spec["companion_id"]
		companion.slot_index = spec["slot_index"]
		var height := _height_at(spec["position"].x, spec["position"].y)
		companion.position = Vector3(spec["position"].x, height + 0.15, spec["position"].y)
		add_child(companion)

## Ground the herds must stay off: the landing shelf and every landmark keepout.
func _bison_avoid_circles() -> PackedVector3Array:
	var circles := PackedVector3Array()
	circles.append(Vector3(0.0, 0.0, spawn_flat_radius))
	for landmark in _landmarks:
		if landmark.keepout_half_length > 0.0:
			# Approximate the dam's capsule with circles along its length, so the
			# herd can still graze the marsh around its bank ends.
			var yaw := deg_to_rad(landmark.yaw_deg)
			var axis := Vector2(cos(yaw), -sin(yaw))
			for step in 3:
				var t := float(step) - 1.0
				var point := landmark.position + axis * landmark.keepout_half_length * t * 0.8
				circles.append(Vector3(point.x, point.y, landmark.keepout_radius + 2.0))
		else:
			var radius := landmark.bison_avoid_radius
			if radius <= 0.0:
				radius = landmark.pad_radius + landmark_clearance
			circles.append(Vector3(landmark.position.x, landmark.position.y, radius))
	return circles

func _landmark_named(node_name: String) -> Landmark:
	for landmark in _landmarks:
		if landmark.node_name == node_name:
			return landmark
	return null

## Axis-aligned bounds of an instantiated model, in its own local space.
func _model_bounds(root: Node3D) -> AABB:
	var boxes: Array[AABB] = []
	_collect_bounds(root, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		return AABB()
	var bounds := boxes[0]
	for i in range(1, boxes.size()):
		bounds = bounds.merge(boxes[i])
	return bounds

func _collect_bounds(node: Node3D, xform: Transform3D, boxes: Array[AABB]) -> void:
	var child_xform := xform * node.transform
	if node is MeshInstance3D and node.mesh != null:
		boxes.append(child_xform * node.get_aabb())
	for child in node.get_children():
		if child is Node3D:
			_collect_bounds(child, child_xform, boxes)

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
			_append_meshes(child, child_xform, merged)

func _place_forage_spots() -> void:
	var spots := [
		{"id":"wb_forage_wetland_01","habitat":0,"pos":Vector2(10.0,-20.0)},
		{"id":"wb_forage_wetland_02","habitat":0,"pos":Vector2(14.0,-24.0)},
		{"id":"wb_forage_wetland_03","habitat":0,"pos":Vector2(30.0,-44.0)},
		{"id":"wb_forage_wetland_04","habitat":0,"pos":Vector2(-10.0,-76.0)},
		{"id":"wb_forage_mudflat_01","habitat":1,"pos":Vector2(26.0,84.0)},
		{"id":"wb_forage_mudflat_02","habitat":1,"pos":Vector2(22.0,82.0)},
		{"id":"wb_forage_mudflat_03","habitat":1,"pos":Vector2(0.0,76.0)},
		{"id":"wb_forage_mudflat_04","habitat":1,"pos":Vector2(10.0,78.0)},
		{"id":"wb_forage_berry_01","habitat":2,"pos":Vector2(54.0,-26.0)},
		{"id":"wb_forage_berry_02","habitat":2,"pos":Vector2(28.0,-42.0)},
		{"id":"wb_forage_berry_03","habitat":2,"pos":Vector2(-48.0,44.0)},
		{"id":"wb_forage_berry_04","habitat":2,"pos":Vector2(-80.0,16.0)},
	]
	for s in spots:
		var spot := ForageSpot.new()
		spot.name = "ForageSpot_%s" % s["id"]
		spot.spot_id = s["id"]
		spot.habitat = s["habitat"]
		var p := s["pos"] as Vector2
		var height := maxf(_height_at(p.x, p.y), water_level + 0.06)
		spot.position = Vector3(p.x, height, p.y)
		add_child(spot)
