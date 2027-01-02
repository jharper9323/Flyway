class_name CompanionBird
extends Node3D

## One of three lone companion birds the player can recruit into a trailing flock.
## A companion idles near its roost in the AMBIENT_ROAM (IDLE_NEAR_ROOST) state and
## only sweeps into the flock once the player has been airborne past
## `join_grace_time` and is inside `join_trigger_radius` (or an explicit
## `request_join()` call arrives).
## It then eases through APPROACHING into its own deterministic IN_FORMATION slot
## with damped velocity, so it never snaps in or overlaps a flockmate. When the
## player perches it drops onto a nearby open spot, or circles overhead when no
## safe landing spot is reachable. Reuses the Whooping Crane model at ~0.85x.

const MODEL_PATH: String = "res://assets/models/whooping_crane.glb"
const SPECIES_PATH: String = "res://data/birds/whooping_crane.tres"
## Scale relative to the full-size Whooping Crane (~0.85x companions).
const COMPANION_SCALE: float = 0.85

## Flight lifecycle. The perched states (DESCEND/LANDED/CIRCLE) are entered only
## after the player lands and return to APPROACHING when the player takes off.
enum State {
	AMBIENT_ROAM,  ## Resting at its roost; never attaches while the player is grounded.
	APPROACHING,   ## Recruited: sweeping in from the roost toward its slot.
	IN_FORMATION,  ## Holding its deterministic V-formation slot.
	DESCEND,       ## Player perched: easing down to a landing spot nearby.
	LANDED,        ## Folded beside the perched player.
	CIRCLE,        ## Player perched with no landing spot: lazy orbit overhead.
}

## V-formation slot offsets in `slot_spacing` units (+Z behind, +Y up). Slots
## alternate left/right; the centre and far slots sit higher and further aft so
## wingtips clear the bird ahead, then the pair doubles back behind the first.
const SLOT_LAYOUT: Array[Vector3] = [
	Vector3(-1.0, 0.20, 1.80),
	Vector3(1.0, 0.20, 1.80),
	Vector3(0.0, 0.43, 2.47),
	Vector3(-1.9, 0.20, 3.30),
	Vector3(1.9, 0.20, 3.30),
	Vector3(0.0, 0.62, 4.10),
]
## Legacy named slots, used only when `slot_index` is negative (older scenes).
const LEFT_BACK_SLOT: Vector3 = Vector3(-3.0, 0.6, 5.4)
const RIGHT_BACK_SLOT: Vector3 = Vector3(3.0, 0.6, 5.4)
const REAR_WING_SLOT: Vector3 = Vector3(0.0, 1.3, 7.4)

@export_group("Recruitment")
## Seconds the player must stay airborne after leaving a perch before a
## companion will consider joining. Keeps the flock from attaching while the
## player is still perched on the nesting mound at scene spawn.
@export var join_grace_time: float = 2.0
## How close the airborne player must come before a nearby companion joins.
@export var join_trigger_radius: float = 12.0
## Unique id used so recruiting the same companion twice does not double-count.
@export var companion_id: String = ""
## Set by stopover spawners that already carry the recruited flock along: skips
## the proximity/grace gate and starts directly in formation.
@export var starts_in_flock: bool = false

@export_group("Formation")
## Deterministic slot index (0..5). Spawners assign unique indices so no two
## companions compete for the same offset. Negative uses the custom `slot`.
@export var slot_index: int = -1
## Custom formation slot used only when `slot_index` is negative.
@export var slot: Vector3 = LEFT_BACK_SLOT
## Distance between adjacent formation slots, in metres.
@export var slot_spacing: float = 3.0
## Minimum gap kept between companions, and between a companion and the player.
@export var min_separation: float = 1.8
## How quickly a companion eases toward its formation slot (1/s).
@export var follow_speed: float = 7.0
## Speed cap while sweeping in from its roost, in metres/sec.
@export var approach_speed: float = 22.0
## How close to its slot (metres) counts as arrived in formation.
@export var formation_arrive_radius: float = 1.2
## Cruise flap beats per second while following, scaled by airspeed.
@export var cruise_flap_hz: float = 1.8

## While perched, a companion looks for the nearest open ground/perch spot
## within this radius and descends no more than this far for a gentle landing.
const LANDING_SEARCH_RADIUS: float = 7.0
const MAX_LANDING_DROP: float = 6.0
## How far the player may move away from a landed companion before it takes off
## and picks a new spot. Wide enough that a player shuffling around a perch keeps
## the flock settled and folded instead of lifting off every frame.
const LANDED_STAY_RADIUS: float = 5.0
## Minimum gap between two grounded companions, in metres, so the flock fans out
## around the player instead of stacking on one spot.
const LANDING_SEPARATION: float = 1.8
## Half-width of the rear semi-circle the grounded flock fans out over, in radians.
const FAN_HALF_ANGLE: float = 0.9
## Distance at which a descending companion counts as landed.
const LANDING_SETTLE_RADIUS: float = 0.35
const DESCENT_SPEED: float = 2.2
const DESCENT_HORIZONTAL_SPEED: float = 2.0
## Wide, slow orbit used when no open spot is nearby.
const ORBIT_RADIUS: float = 8.0
const ORBIT_HEIGHT: float = 8.0
const ORBIT_SPEED: float = 0.45
const ORBIT_EASE: float = 1.2
const ORBIT_FLAP_HZ: float = 1.15
## Folded perch pose, in radians. The sweep swings each wing back along the body
## so the plates lie against the flanks instead of splaying out sideways like
## planks, and the drop tips their trailing edge down onto the body. Both angles
## are negated per side so the pair tucks symmetrically.
const FOLDED_WING_SWEEP: float = 1.2
const FOLDED_WING_DROP: float = 0.28
## Minimum height a companion keeps above terrain/roofs while perched or steering,
## in metres. The old grass-level perch hover and low swoops violated this floor.
const MIN_COMPANION_CLEARANCE: float = 3.0
## Bison are visual-only, so raycasts cannot see them; keep this much altitude
## above a herd and this much horizontal distance when orbiting near one.
const BISON_CLEARANCE_HEIGHT: float = 5.0
const BISON_AVOID_RADIUS: float = 7.0
## Collision layers the companion treats as solid floor/roof: terrain, nest, park
## sign and delta tower. The player and the companion itself are excluded per query.
const COMPANION_COLLISION_MASK: int = 1 | 4 | 8 | 16
## How quickly the wings ease between the flapping and folded poses.
const FOLD_WING_RESPONSE: float = 6.0
## Slowest beat while airborne, in beats/sec. The beat scales with the player's
## airspeed, which falls to zero whenever the player hovers or lands, so without
## a floor a companion freezes mid-beat with its wings held open.
const MIN_FLAP_HZ: float = 0.9
const COMPANION_BODY_RADIUS: float = 0.5
## How strongly companions push apart when closer than `min_separation` (1/s).
const SEPARATION_GAIN: float = 9.0
## Heading easing rates while flying, per second.
const HEADING_RESPONSE: float = 6.0
const APPROACH_HEADING_RESPONSE: float = 3.0
## Mirrors FlightState.PERCHED in flight_controller.gd (FLYING=0,
## APPROACHING_PERCH=1, PERCHED=2).
const PLAYER_PERCHED_STATE: int = 2

var _state: State = State.AMBIENT_ROAM
var _player: Node3D = null
var _proximity: Area3D = null
var _model: Node3D = null
var _collision_shape: CollisionShape3D = null
## Where this companion rests while unrecruited.
var _rest_position: Vector3 = Vector3.ZERO
var _rest_yaw: float = 0.0
var _joined: bool = false
## Damped world velocity used to sweep into the slot instead of lerping position.
var _velocity: Vector3 = Vector3.ZERO
## Continuous seconds the player has been airborne; resets whenever it perches.
var _player_airborne_time: float = 0.0
## True while the player's body is inside the recruit Area3D.
var _player_near: bool = false
## Set by request_join() so an explicit flock call can arm recruitment.
var _join_requested: bool = false
## Wing beat phase.
var _flap_phase: float = 0.0
## Slow orbit while the player is perched.
var _orbit_phase: float = 0.0
var _landing_target: Vector3 = Vector3.ZERO
var _landing_heading: float = 0.0
## Quick flap burst for the moment the companion or the player takes off.
var _takeoff_flap: float = 0.0
## Gentle idle bob while resting.
var _idle_phase: float = 0.0
var _wing_nodes: Array[Node3D] = []
var _wing_rest: Array[Vector3] = []
var _wing_rest_basis: Array[Basis] = []
var _wing_sides: Array[float] = []
## 0..1 blend between the flapping pose and the folded perch pose.
var _fold_blend: float = 0.0
## Cached bison nodes for the low-altitude avoidance pass (refreshed once a second).
var _bison_cache: Array[Node3D] = []
var _bison_cache_timer: float = 0.0

func _ready() -> void:
	_rest_position = global_position
	_rest_yaw = rotation.y
	_model = _load_model()
	_proximity = get_node_or_null("Proximity") as Area3D
	if _proximity != null:
		_proximity.body_entered.connect(_on_proximity_body_entered)
		_proximity.body_exited.connect(_on_proximity_body_exited)
		_collision_shape = get_node_or_null("Proximity/Shape") as CollisionShape3D
		if _collision_shape != null and _collision_shape.shape is SphereShape3D:
			# Duplicate so per-companion tuning never mutates the shared scene shape.
			var sphere := _collision_shape.shape.duplicate() as SphereShape3D
			sphere.radius = join_trigger_radius
			_collision_shape.shape = sphere
	_collect_wings(_model if _model != null else self)
	if starts_in_flock:
		# The arrival scene already counted this bird in GameState.flock_count,
		# so it starts settled in formation instead of re-recruiting.
		_joined = true
		_state = State.IN_FORMATION
		_player_airborne_time = join_grace_time

func _process(delta: float) -> void:
	_idle_phase += delta * 2.0
	if _player == null:
		_find_player()
		if _player == null:
			return

	_track_player_flight(delta)

	if not _joined:
		if _can_join():
			_begin_approach()
		else:
			# Resting companions (on the ground, in the sinkhole bowl or on a rim)
			# hold the folded pose instead of sitting with their wings out.
			_update_ambient_roam(delta)
			_apply_visuals(delta)
			return

	if _is_player_perched():
		_update_while_perched(delta)
	else:
		if _state != State.APPROACHING and _state != State.IN_FORMATION:
			# The player is airborne again: rejoin the V-formation with a quick
			# flap burst instead of dropping out of the sky.
			_state = State.APPROACHING
			_takeoff_flap = 1.0
		if _state == State.APPROACHING:
			_update_approaching(delta)
		else:
			_update_in_formation(delta)
	_apply_visuals(delta)

## Public flock call: arms recruitment for the next frame. The airborne grace and
## proximity rules still apply, so a perched or grounded player cannot pull a bird in.
func request_join() -> void:
	_join_requested = true

## Seconds the player has stayed airborne since it last left a perch.
func get_airborne_time() -> float:
	return _player_airborne_time

## True once the player has been airborne long enough to recruit companions.
func is_player_ready_to_recruit() -> bool:
	return _player_airborne_time >= join_grace_time

## The V-formation slot offset this companion owns, relative to the player basis.
func get_formation_offset() -> Vector3:
	return _formation_offset()

## Computes a canonical formation slot from its index and spacing. Kept static so
## spawners and tests can query the same layout the companion flies.
static func formation_slot(index: int, spacing: float) -> Vector3:
	return SLOT_LAYOUT[posmod(index, SLOT_LAYOUT.size())] * spacing

func _formation_offset() -> Vector3:
	if slot_index >= 0:
		return formation_slot(slot_index, slot_spacing)
	return slot

func _formation_target() -> Vector3:
	return _player.global_position + _player.global_transform.basis * _formation_offset()

## Counts airborne time and resets it the moment the player settles on a perch, so
## companions cannot join while the player is still spawning on the nesting mound.
func _track_player_flight(delta: float) -> void:
	if _is_player_perched():
		_player_airborne_time = 0.0
		return
	_player_airborne_time += delta

## Recruitment requires both a finished takeoff (grace) and proximity or an
## explicit flock call, so the flock never attaches at spawn on the nest.
func _can_join() -> bool:
	if _player_airborne_time < join_grace_time:
		return false
	return _join_requested or _player_near or _player_within_join_radius()

func _player_within_join_radius() -> bool:
	if _player == null:
		return false
	return _player.global_position.distance_to(global_position) <= join_trigger_radius

## Recruits this companion: hop into the air, then sweep into formation.
func _begin_approach() -> void:
	if _joined:
		return
	_joined = true
	_join_requested = false
	_state = State.APPROACHING
	_velocity = Vector3.UP * 3.0
	_takeoff_flap = 1.0
	_flap_phase = 0.0
	var gs := _find_game_state()
	var id: String = companion_id if not companion_id.is_empty() else String(name)
	var count := 0
	if gs != null and gs.has_method("join_flock"):
		count = gs.join_flock(id)
	print("CompanionBird %s joined the flock (%d / 6)" % [id, count])

## Ambient pose on the roost: a slow idle bob until recruited.
func _update_ambient_roam(_delta: float) -> void:
	var bob := sin(_idle_phase) * 0.04
	global_position = Vector3(_rest_position.x, _rest_position.y + bob, _rest_position.z)
	rotation.y = _rest_yaw + sin(_idle_phase * 0.5) * 0.08
	if _model != null:
		_model.position = Vector3.ZERO
		_model.rotation = Vector3.ZERO

## Sweeps in from the roost toward the slot, then settles into formation.
func _update_approaching(delta: float) -> void:
	var target := _formation_target()
	_pursue(target, delta, approach_speed)
	var heading := _player_heading()
	if _velocity.length() > 1.0:
		heading = _yaw_to_direction(_velocity)
	_turn_toward(heading, delta, APPROACH_HEADING_RESPONSE)
	if global_position.distance_to(target) <= formation_arrive_radius:
		_state = State.IN_FORMATION

## Holds the slot behind the player, facing the player's heading.
func _update_in_formation(delta: float) -> void:
	_pursue(_formation_target(), delta, approach_speed)
	_turn_toward(_player_heading(), delta, HEADING_RESPONSE)

## Damped pursuit: inherit the player's velocity, pull toward the slot, push away
## from any flockmate that is closer than `min_separation`, then ease the actual
## velocity toward that target so entries and exits sweep instead of snapping.
func _pursue(target: Vector3, delta: float, max_speed: float) -> void:
	var desired := _player_velocity() + (target - global_position) * follow_speed + _separation_push()
	if desired.length() > max_speed:
		desired = desired.normalized() * max_speed
	_velocity = _velocity.lerp(desired, 1.0 - exp(-follow_speed * delta))
	global_position += _velocity * delta
	# The formation/approach floor keeps a low flyby near the bison herd from
	# dragging a companion into the ground or a landmark collider.
	global_position = _raise_for_clearance(global_position, false)

## Combined push away from the player and every flockmate inside `min_separation`.
func _separation_push() -> Vector3:
	var push := Vector3.ZERO
	if _player != null:
		push += _separation_from(_player.global_position)
	for other in _companions():
		if other == self:
			continue
		push += _separation_from(other.global_position)
	return push * SEPARATION_GAIN

func _separation_from(point: Vector3) -> Vector3:
	var offset := global_position - point
	var distance := offset.length()
	if distance <= 0.001 or distance >= min_separation:
		return Vector3.ZERO
	return offset / distance * (min_separation - distance)

func _turn_toward(target_yaw: float, delta: float, response: float) -> void:
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-response * delta))

func _player_heading() -> float:
	return _player.global_rotation.y if _player != null else rotation.y

## Copies the player's public CharacterBody3D velocity so the flock keeps pace.
func _player_velocity() -> Vector3:
	if _player == null:
		return Vector3.ZERO
	var value: Variant = _player.get("velocity")
	return value if value is Vector3 else Vector3.ZERO

func _companions() -> Array[CompanionBird]:
	var list: Array[CompanionBird] = []
	var parent := get_parent()
	if parent == null:
		return list
	for child in parent.get_children():
		var other := child as CompanionBird
		if other != null:
			list.append(other)
	return list

## Perched behavior: every companion circles cleanly overhead at a safe
## altitude. It never descends to a grass-level landing or hovers low near the
## bison herd; taking off returns it to the V-formation.
func _update_while_perched(delta: float) -> void:
	if not _is_player_perched():
		# The player left the perch: rejoin the V with a quick flap burst.
		if _state != State.APPROACHING and _state != State.IN_FORMATION:
			_state = State.APPROACHING
			_takeoff_flap = 1.0
		if _state == State.APPROACHING:
			_update_approaching(delta)
		else:
			_update_in_formation(delta)
		return

	if _state != State.CIRCLE:
		_begin_circle()
	_update_circling(delta)

## Moves the descent target to the best open spot near the player, or switches
## to the overhead orbit when none is reachable.
func _retarget_landing() -> void:
	var spot := _find_landing_spot()
	if spot == Vector3.INF:
		_begin_circle()
		return
	_landing_target = spot
	_landing_heading = _player.global_rotation.y

func _begin_circle() -> void:
	_state = State.CIRCLE
	var offset := global_position - (_player.global_position + Vector3.UP * ORBIT_HEIGHT)
	_orbit_phase = atan2(offset.z, offset.x)
	_update_circling(0.0)

## Gently descends to the chosen landing spot and folds the wings on arrival.
## The descent is clearance-checked so it never cuts a corner into terrain or a
## bison mesh; an unsafe target falls back to the overhead orbit.
func _update_descending(delta: float) -> void:
	var to_target := _landing_target - global_position
	var horizontal_distance := Vector2(to_target.x, to_target.z).length()
	if horizontal_distance > 0.01:
		var speed := minf(DESCENT_HORIZONTAL_SPEED, horizontal_distance / maxf(delta, 0.001))
		global_position.x += to_target.x / horizontal_distance * speed * delta
		global_position.z += to_target.z / horizontal_distance * speed * delta

	global_position.y = move_toward(global_position.y, _landing_target.y, DESCENT_SPEED * delta)
	rotation.y = lerp_angle(rotation.y, _landing_heading, 1.0 - exp(-6.0 * delta))

	var lifted := _raise_for_clearance(global_position, true)
	if lifted.distance_to(global_position) > 0.5:
		# The straight-line path is blocked; climb/redirect rather than land.
		global_position = lifted
		return
	if global_position.distance_to(_landing_target) <= LANDING_SETTLE_RADIUS:
		_landed_on_spot()

func _landed_on_spot() -> void:
	global_position = _landing_target
	rotation.y = _landing_heading
	_state = State.LANDED
	_flap_phase = 0.0
	_takeoff_flap = 0.0

## True when the player is in the PERCHED state (or exposes is_perched()).
func _is_player_perched() -> bool:
	if _player == null:
		return false
	if _player.has_method("is_perched"):
		return bool(_player.is_perched())
	# FlightState.PERCHED == 2 in flight_controller.gd.
	var value: Variant = _player.get("state")
	return value is int and int(value) == PLAYER_PERCHED_STATE

## Finds the nearest open perch point or ground sample around the player.
## Returns Vector3.INF when nothing suitable is reachable.
func _find_landing_spot() -> Vector3:
	var origin := _player.global_position
	var best := Vector3.INF
	var best_score := INF
	var fan := _fan_bearing()
	var claims := _grounded_claims()

	# Perch points are the safest spots: flat, marked and already walkable.
	for node in get_tree().get_nodes_in_group("perch_points"):
		var perch := node as PerchPoint
		if perch == null:
			continue
		# Never target the perch the player is standing on.
		if perch.global_position.distance_to(origin) < 1.2:
			continue
		var drop := origin.y - perch.global_position.y
		if drop < -1.5 or drop > MAX_LANDING_DROP:
			continue
		var spot := perch.global_position + Vector3.UP * (COMPANION_BODY_RADIUS + 0.03)
		if _is_spot_claimed(spot, claims):
			continue
		if not _spot_has_clearance(spot):
			continue
		var score := _spot_score(spot, origin, drop, fan)
		if score < best_score:
			best = spot
			best_score = score

	# Sample open ground in rings around the player.
	for radius in [2.5, 4.0, 5.5, 7.0]:
		for i in range(12):
			var angle := TAU * float(i) / 12.0
			var candidate := origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
			var hit := _raycast_ground(candidate)
			if hit.is_empty():
				continue
			var ground_point: Vector3 = hit.position
			var normal: Vector3 = hit.normal
			if normal.y < 0.7:
				continue
			var drop := origin.y - ground_point.y
			if drop < -1.0 or drop > MAX_LANDING_DROP:
				continue
			var spot := ground_point + Vector3.UP * (COMPANION_BODY_RADIUS + 0.03)
			if not _is_spot_open(spot) or _is_spot_claimed(spot, claims):
				continue
			if not _spot_has_clearance(spot):
				continue
			var score := _spot_score(spot, origin, drop, fan)
			if score < best_score:
				best = spot
				best_score = score

	return best if best_score < INF else Vector3.INF

## Ranks a candidate spot: nearer is better, with a bias toward this companion's
## own slot of the rear semi-circle so the grounded flock fans out instead of
## piling onto the single closest metre of ground.
func _spot_score(spot: Vector3, origin: Vector3, drop: float, fan: float) -> float:
	var offset := Vector2(spot.x - origin.x, spot.z - origin.z)
	var bearing := offset.angle()
	return offset.length() + absf(drop) * 0.25 + absf(wrapf(bearing - fan, -PI, PI)) * 0.9

## Bearing (radians) of this companion's own slot in the semi-circle that fans
## out behind the player, so every grounded bird owns a different arc.
func _fan_bearing() -> float:
	var rear := _player.global_transform.basis.z
	var centre := atan2(rear.z, rear.x)
	var index := 0
	var count := 0
	for other in _companions():
		if other == self:
			index = count
		count += 1
	if count <= 1:
		return centre
	var t := float(index) / float(count - 1)
	return centre + lerpf(-FAN_HALF_ANGLE, FAN_HALF_ANGLE, t)

## Landing spots already held by the other grounded companions, so a bird never
## drops onto a flockmate.
func _grounded_claims() -> Array[Vector3]:
	var claims: Array[Vector3] = []
	for other in _companions():
		if other == self or not other._joined:
			continue
		if other._state == State.DESCEND or other._state == State.LANDED:
			claims.append(other._landing_target)
	return claims

func _is_spot_claimed(spot: Vector3, claims: Array[Vector3]) -> bool:
	for claim in claims:
		if claim.distance_to(spot) < LANDING_SEPARATION:
			return true
	return false

## Raycasts straight down for terrain, excluding the companion and the player.
func _raycast_ground(candidate: Vector3) -> Dictionary:
	var origin := candidate + Vector3.UP * 4.0
	var end := candidate - Vector3.UP * 24.0
	var query := PhysicsRayQueryParameters3D.create(origin, end, 1 | 4, [self, _player])
	return _player.get_world_3d().direct_space_state.intersect_ray(query)

## True when a ground spot has a couple of metres of headroom so it reads as
## open rather than tucked under a tree or rock.
func _is_spot_open(spot: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP * 0.2, spot + Vector3.UP * 3.0, 1, [self, _player]
	)
	return _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## True when a candidate spot has at least MIN_COMPANION_CLEARANCE above the
## ground/obstacles and open sky above it. This is the floor the old landing
## logic missed: a grass-level spot could pass a simple distance check and drop
## a companion into the ground or a bison mesh.
func _spot_has_clearance(spot: Vector3) -> bool:
	if _player == null:
		return false
	var ground := _raycast_ground(spot)
	if ground.is_empty():
		return false
	if spot.y - float(ground.position.y) < MIN_COMPANION_CLEARANCE:
		return false
	var up := PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP * 0.2,
		spot + Vector3.UP * 8.0,
		COMPANION_COLLISION_MASK,
		[self, _player]
	)
	if not _player.get_world_3d().direct_space_state.intersect_ray(up).is_empty():
		return false
	return true

## Lifts `position` above terrain/roofs and bison meshes so a companion never
## sits on or inside a surface. Used by the perch orbit and by pursuit/descent.
func _raise_for_clearance(position: Vector3, avoid_bison: bool) -> Vector3:
	var result := position
	if _player == null:
		return result
	var space := _player.get_world_3d().direct_space_state
	var origin := result + Vector3.UP * 32.0
	var end := result - Vector3.UP * 64.0
	var query := PhysicsRayQueryParameters3D.create(origin, end, COMPANION_COLLISION_MASK, [self, _player])
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var surface: Vector3 = hit.position
		# Either a ground/roof below us or an overhang above us: clear it by the
		# same floor so the companion never clips the mesh.
		result.y = maxf(result.y, surface.y + MIN_COMPANION_CLEARANCE)
	if avoid_bison:
		for bison in _bison_nodes():
			var bison_pos := bison.global_position
			var flat := Vector2(result.x - bison_pos.x, result.z - bison_pos.z)
			var distance := flat.length()
			if distance < BISON_AVOID_RADIUS:
				if distance > 0.001:
					var push := (1.0 - distance / BISON_AVOID_RADIUS) * 1.5
					result.x += flat.x / distance * push
					result.z += flat.y / distance * push
				result.y = maxf(result.y, bison_pos.y + BISON_CLEARANCE_HEIGHT)
	return result

## Bison are visual-only (no physics), so cache their nodes once a second and
## use a name fallback for the Wood Buffalo herds.
func _bison_nodes() -> Array[Node3D]:
	_bison_cache_timer -= get_process_delta_time()
	if _bison_cache_timer > 0.0 and not _bison_cache.is_empty():
		return _bison_cache
	_bison_cache_timer = 1.0
	_bison_cache.clear()
	for node in get_tree().get_nodes_in_group("wood_bison"):
		if node is Node3D:
			_bison_cache.append(node)
	if _bison_cache.is_empty():
		for node in get_tree().root.find_children("WoodBison_*", "Node3D", true, false):
			if node != self and node != _player:
				_bison_cache.append(node)
	return _bison_cache

## Circles wide and slow overhead with gentle flapping until the player takes off.
func _update_circling(delta: float) -> void:
	_orbit_phase += delta * ORBIT_SPEED
	var centre := _player.global_position + Vector3.UP * ORBIT_HEIGHT
	var offset := Vector3(cos(_orbit_phase) * ORBIT_RADIUS, 0.0, sin(_orbit_phase) * ORBIT_RADIUS)
	var target := _raise_for_clearance(centre + offset, true)
	var weight := 1.0 - exp(-ORBIT_EASE * delta)
	# Rise quickly when entering the orbit from a low perch/landing so the old
	# grass-level hover does not linger.
	if absf(target.y - global_position.y) > 2.0:
		weight = maxf(weight, 1.0 - exp(-4.5 * delta))
	global_position = global_position.lerp(target, weight)

	# Fly along the tangent so the orbit reads as a lazy circle rather than a hover.
	var tangent := Vector3(-sin(_orbit_phase), 0.0, cos(_orbit_phase))
	rotation.y = lerp_angle(rotation.y, _yaw_to_direction(tangent), 1.0 - exp(-3.0 * delta))
	if _model != null:
		_model.position = Vector3(0.0, sin(_idle_phase * 0.8) * 0.03, 0.0)
		_model.rotation = Vector3.ZERO

func _yaw_to_direction(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)

func _apply_visuals(delta: float) -> void:
	var airspeed := _player_velocity().length()
	var cruise := 15.0  # Matches the Whooping Crane cruise speed.
	var speed_fraction := clampf(airspeed / cruise, 0.0, 2.0)

	var resting := not _joined
	# Unrecruited birds are perched/resting on the ground or a rim, so they
	# hold the folded pose too; recruited birds fold when they land.
	var landing := _state == State.LANDED or resting
	var circling := _state == State.CIRCLE
	var descending := _state == State.DESCEND

	# Perched birds flap gently while circling or descending, then hold folded
	# wings once landed; following birds beat in time with the player's airspeed,
	# floored so a companion trailing a hovering player keeps beating instead of
	# freezing mid-stroke with its wings held open.
	var flap_hz := maxf(cruise_flap_hz * speed_fraction, MIN_FLAP_HZ)
	var amplitude := 0.3
	if landing:
		flap_hz = 0.0
		amplitude = 0.0
	elif circling or descending:
		flap_hz = ORBIT_FLAP_HZ
		amplitude = 0.22
	if _takeoff_flap > 0.0:
		flap_hz = maxf(flap_hz, 2.4)
		amplitude = maxf(amplitude, 0.55)
		_takeoff_flap = maxf(_takeoff_flap - delta * 1.6, 0.0)

	_flap_phase = fposmod(_flap_phase + TAU * flap_hz * delta, TAU)
	var angle := sin(_flap_phase) * amplitude

	# Ease the fold closed on landing and open again when rejoining the flock.
	_fold_blend = lerpf(_fold_blend, 1.0 if landing else 0.0, 1.0 - exp(-FOLD_WING_RESPONSE * delta))

	for i in _wing_nodes.size():
		var rest := _wing_rest[i]
		var side := _wing_sides[i]
		if _fold_blend <= 0.0:
			# Wings lie along X, so a beat is a roll about Z, mirrored per side.
			_wing_nodes[i].rotation = Vector3(rest.x, rest.y, rest.z + side * angle)
			continue

		# Perched blend: the flight pose is the slerp start and the fully folded pose
		# is the target. The slerp alone interpolates the sweep/drop, so the fold
		# scales smoothly from 0 to 1 instead of being scaled twice.
		var flight_basis := Basis.from_euler(Vector3(rest.x, rest.y, rest.z + side * angle))
		var folded_basis := _wing_rest_basis[i] * Basis(
			Vector3.UP, -side * FOLDED_WING_SWEEP
		) * Basis(Vector3.BACK, -side * FOLDED_WING_DROP)
		_wing_nodes[i].basis = flight_basis.slerp(folded_basis, _fold_blend)

	if _model != null:
		if landing:
			# Subtle idle bob while folded on the perch or ground.
			_model.position = Vector3(0.0, sin(_idle_phase * 0.8) * 0.025, 0.0)
		else:
			_model.position = Vector3(0.0, sin(_idle_phase * 3.0) * 0.05, 0.0)

## Records proximity only; the join decision runs in _process so the takeoff
## grace and airborne state are always respected.
func _on_proximity_body_entered(body: Node3D) -> void:
	if _is_bird(body):
		_player_near = true

func _on_proximity_body_exited(body: Node3D) -> void:
	if _is_bird(body):
		_player_near = false

## True for the player CharacterBody3D (exposes stamina).
func _is_bird(body: Node) -> bool:
	return body.get("stamina") is float

func _find_player() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var node := tree.root.find_child("Player", true, false)
	if node is Node3D:
		_player = node

func _find_game_state() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("/root/GameState")

## Loads the Whooping Crane model, scaled to ~0.85x of the player's crane so
## companions read as slightly smaller, re-centred on this node's origin.
func _load_model() -> Node3D:
	var scene := load(MODEL_PATH) as PackedScene
	if scene == null:
		push_warning("CompanionBird: missing model %s" % MODEL_PATH)
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		return null
	var target_span := COMPANION_SCALE * 3.4  # whooping_crane.tres model_world_span
	var species := load(SPECIES_PATH) as BirdSpecies
	if species != null and species.model_world_span > 0.0:
		target_span = COMPANION_SCALE * species.model_world_span
	var bounds := _measure(instance)
	var span := bounds.size.x
	if span > 0.001:
		var factor := target_span / span
		var centre := bounds.get_center()
		instance.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * factor), -centre * factor)
	add_child(instance)
	return instance

## Axis-aligned bounds of an instantiated model, in its own local space.
func _measure(root: Node3D) -> AABB:
	var boxes: Array[AABB] = []
	_merge_bounds(root, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		return AABB()
	var bounds := boxes[0]
	for i in range(1, boxes.size()):
		bounds = bounds.merge(boxes[i])
	return bounds

func _merge_bounds(node: Node3D, xform: Transform3D, boxes: Array[AABB]) -> void:
	var child_xform := xform * node.transform
	if node is MeshInstance3D and node.mesh != null:
		boxes.append(child_xform * node.get_aabb())
	for child in node.get_children():
		if child is Node3D:
			_merge_bounds(child, child_xform, boxes)

## Finds the wing nodes of the current model so they can be flapped.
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
		if _has_wing_child(wing, candidates):
			continue
		_wing_nodes.append(wing)
		_wing_rest.append(wing.rotation)
		_wing_rest_basis.append(wing.basis)
		_wing_sides.append(_wing_side_of(wing.name))

func _has_wing_child(node: Node3D, candidates: Array[Node3D]) -> bool:
	for other in candidates:
		if other != node and node.is_ancestor_of(other):
			return true
	return false

## -1 for left wings, +1 for right wings.
func _wing_side_of(node_name: String) -> float:
	var lower := node_name.to_lower().rstrip("0123456789")
	if lower.contains("left"):
		return -1.0
	if lower.contains("right"):
		return 1.0
	if lower.ends_with("_l") or lower.ends_with("-l") or lower.ends_with("wingl"):
		return -1.0
	return 1.0
