class_name CompanionBird
extends Node3D

## One of three lone companion birds the player can recruit into a trailing flock.
## Each companion rests at a quiet corner of Wood Buffalo until the player
## approaches or perches nearby, then hops into the air and falls into a
## V-formation slot behind the player. Reuses the Whooping Crane model at
## ~0.85x so no new .glb is needed.

const MODEL_PATH: String = "res://assets/models/whooping_crane.glb"
const SPECIES_PATH: String = "res://data/birds/whooping_crane.tres"
## Scale relative to the full-size Whooping Crane (~0.85x companions).
const COMPANION_SCALE: float = 0.85
## How close the player must come (or perch) to recruit the companion.
@export var recruit_radius: float = 4.0
## Unique id used so recruiting the same companion twice does not double-count.
@export var companion_id: String = ""
## Starts already flying in the player's formation. Stopover scenes that hand the
## run over use this to bring the existing GameState.flock_count companions along
## without re-recruiting them.
@export var starts_in_flock: bool = false
## V-formation slots, relative to the player's basis (+Z behind, +Y up).
## Widened and staggered so wingtips clear the player bird and each other:
## the side slots are farther out and back, while the rear wing sits higher
## and further aft.
const LEFT_BACK_SLOT: Vector3 = Vector3(-3.0, 0.6, 5.4)
const RIGHT_BACK_SLOT: Vector3 = Vector3(3.0, 0.6, 5.4)
const REAR_WING_SLOT: Vector3 = Vector3(0.0, 1.3, 7.4)
## Formation slot flown once recruited, relative to the player's basis (+Z is behind).
@export var slot: Vector3 = LEFT_BACK_SLOT
## How quickly the companion eases toward its formation slot.
@export var follow_speed: float = 7.0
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
## How quickly the wings ease between the flapping and folded poses.
const FOLD_WING_RESPONSE: float = 6.0
## Slowest beat while airborne, in beats/sec. The beat scales with the player's
## airspeed, which falls to zero whenever the player hovers or lands, so without
## a floor a companion freezes mid-beat with its wings held open.
const MIN_FLAP_HZ: float = 0.9
const COMPANION_BODY_RADIUS: float = 0.5
## Mirrors FlightState.PERCHED in flight_controller.gd (FLYING=0,
## APPROACHING_PERCH=1, PERCHED=2).
const PLAYER_PERCED_STATE: int = 2

var _player: Node3D = null
var _proximity: Area3D = null
var _model: Node3D = null
var _collision_shape: CollisionShape3D = null
## Where this companion rests while unrecruited.
var _rest_position: Vector3 = Vector3.ZERO
var _rest_yaw: float = 0.0
var _joined: bool = false
## Hop/takeoff arc after recruitment.
var _hop_velocity: float = 0.0
var _hop_timer: float = 0.0
## Wing beat phase.
var _flap_phase: float = 0.0
## Slow orbit while the player is perched.
var _orbit_phase: float = 0.0
## Where the companion is in its perched lifecycle.
enum Phase { FOLLOW, DESCEND, LANDED, CIRCLE }
var _phase: Phase = Phase.FOLLOW
var _landing_target: Vector3 = Vector3.ZERO
var _landing_heading: float = 0.0
## Quick flap burst for the moment the player takes off again.
var _takeoff_flap: float = 0.0
## Gentle idle bob while resting.
var _idle_phase: float = 0.0
var _wing_nodes: Array[Node3D] = []
var _wing_rest: Array[Vector3] = []
var _wing_rest_basis: Array[Basis] = []
var _wing_sides: Array[float] = []
## 0..1 blend between the flapping pose and the folded perch pose.
var _fold_blend: float = 0.0

func _ready() -> void:
	_rest_position = global_position
	_rest_yaw = rotation.y
	_model = _load_model()
	_proximity = get_node_or_null("Proximity") as Area3D
	if _proximity != null:
		_proximity.body_entered.connect(_on_proximity_body_entered)
		_collision_shape = get_node_or_null("Proximity/Shape") as CollisionShape3D
		if _collision_shape != null and _collision_shape.shape is SphereShape3D:
			_collision_shape.shape.radius = recruit_radius
	_collect_wings(_model if _model != null else self)
	if starts_in_flock:
		# Already counted in GameState.flock_count: join the formation directly so
		# the arrival scene does not re-recruit (or double count) the flock.
		_joined = true
		_phase = Phase.FOLLOW

func _process(delta: float) -> void:
	_idle_phase += delta * 2.0
	if _player == null:
		_find_player()
		if _player == null:
			return

	if not _joined:
		_update_resting(delta)
		# Resting companions (on the ground, in the sinkhole bowl or on a rim)
		# hold the same folded pose as a landed bird instead of sitting with
		# their wings out in the flight pose.
		_apply_visuals(delta)
		return

	if _is_player_perched():
		_update_while_perched(delta)
	else:
		if _phase != Phase.FOLLOW:
			# The player is airborne again: rejoin the V-formation with a quick
			# flap burst instead of dropping out of the sky.
			_phase = Phase.FOLLOW
			_takeoff_flap = 1.0
		_update_following(delta)
	_apply_visuals(delta)

func _update_resting(_delta: float) -> void:
	# Idle bob on the ground until recruited.
	var bob := sin(_idle_phase) * 0.04
	global_position = Vector3(_rest_position.x, _rest_position.y + bob, _rest_position.z)
	rotation.y = _rest_yaw + sin(_idle_phase * 0.5) * 0.08
	if _model != null:
		_model.position = Vector3.ZERO
		_model.rotation = Vector3.ZERO

## Recruits this companion: hop into the air, then fall into formation.
func _join_flock() -> void:
	if _joined:
		return
	_joined = true
	var gs := _find_game_state()
	var id: String = companion_id if not companion_id.is_empty() else String(name)
	var count := 0
	if gs != null and gs.has_method("join_flock"):
		count = gs.join_flock(id)
	# Quick hop/takeoff into the air.
	_hop_velocity = 7.0
	_hop_timer = 0.7
	_flap_phase = 0.0
	print("CompanionBird %s joined the flock (%d / 6)" % [id, count])

func _update_following(delta: float) -> void:
	# Finish the takeoff arc before settling into the formation slot.
	if _hop_timer > 0.0:
		_hop_timer = maxf(_hop_timer - delta, 0.0)
		var t := 1.0 - _hop_timer / 0.7
		global_position.y = _rest_position.y + sin(t * PI) * 2.5
		if _hop_timer <= 0.0:
			global_position.y = _rest_position.y
		return

	var target := _player.global_position + _player.global_transform.basis * slot
	global_position = global_position.lerp(target, 1.0 - exp(-follow_speed * delta))

	# Fly in the same heading as the player.
	var target_yaw := _player.rotation.y
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-6.0 * delta))
	if _model != null:
		_model.rotation = Vector3.ZERO

## Perched behavior: land on the nearest open ground/perch spot around the
## player, or lazily circle overhead in a wide orbit if no open spot is reachable.
func _update_while_perched(delta: float) -> void:
	if _phase == Phase.CIRCLE:
		_update_circling(delta)
		return

	if _phase == Phase.LANDED:
		# Settled on the ground: hold the folded pose while the player rests within
		# reach of the spot instead of lifting off again every frame.
		if _player.global_position.distance_to(global_position) <= LANDED_STAY_RADIUS:
			return
		_phase = Phase.DESCEND

	if _phase == Phase.DESCEND:
		if _player.global_position.distance_to(_landing_target) > LANDED_STAY_RADIUS:
			_retarget_landing()
			if _phase == Phase.CIRCLE:
				_update_circling(delta)
				return
	else:
		var spot := _find_landing_spot()
		if spot == Vector3.INF:
			_begin_circle()
			return
		_landing_target = spot
		_landing_heading = _player.rotation.y
		_phase = Phase.DESCEND

	_update_descending(delta)

## Moves the descent target to the best open spot near the player, or switches
## to the overhead orbit when none is reachable.
func _retarget_landing() -> void:
	var spot := _find_landing_spot()
	if spot == Vector3.INF:
		_begin_circle()
		return
	_landing_target = spot
	_landing_heading = _player.rotation.y

func _begin_circle() -> void:
	_phase = Phase.CIRCLE
	var offset := global_position - (_player.global_position + Vector3.UP * ORBIT_HEIGHT)
	_orbit_phase = atan2(offset.z, offset.x)
	_update_circling(0.0)

## Gently descends to the chosen landing spot and folds the wings on arrival.
func _update_descending(delta: float) -> void:
	var to_target := _landing_target - global_position
	var horizontal_distance := Vector2(to_target.x, to_target.z).length()
	if horizontal_distance > 0.01:
		var speed := minf(DESCENT_HORIZONTAL_SPEED, horizontal_distance / maxf(delta, 0.001))
		global_position.x += to_target.x / horizontal_distance * speed * delta
		global_position.z += to_target.z / horizontal_distance * speed * delta

	global_position.y = move_toward(global_position.y, _landing_target.y, DESCENT_SPEED * delta)
	rotation.y = lerp_angle(rotation.y, _landing_heading, 1.0 - exp(-6.0 * delta))

	if global_position.distance_to(_landing_target) <= LANDING_SETTLE_RADIUS:
		_landed_on_spot()

func _landed_on_spot() -> void:
	global_position = _landing_target
	rotation.y = _landing_heading
	_phase = Phase.LANDED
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
	return value is int and int(value) == PLAYER_PERCED_STATE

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
	var parent := get_parent()
	if parent != null:
		for sibling in parent.get_children():
			var other := sibling as CompanionBird
			if other == null:
				continue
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
	var parent := get_parent()
	if parent == null:
		return claims
	for sibling in parent.get_children():
		var other := sibling as CompanionBird
		if other == null or other == self or not other._joined:
			continue
		if other._phase == Phase.DESCEND or other._phase == Phase.LANDED:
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

## Circles wide and slow overhead with gentle flapping until the player takes off.
func _update_circling(delta: float) -> void:
	_orbit_phase += delta * ORBIT_SPEED
	var centre := _player.global_position + Vector3.UP * ORBIT_HEIGHT
	var offset := Vector3(cos(_orbit_phase) * ORBIT_RADIUS, 0.0, sin(_orbit_phase) * ORBIT_RADIUS)
	var target := centre + offset
	global_position = global_position.lerp(target, 1.0 - exp(-ORBIT_EASE * delta))

	# Fly along the tangent so the orbit reads as a lazy circle rather than a hover.
	var tangent := Vector3(-sin(_orbit_phase), 0.0, cos(_orbit_phase))
	rotation.y = lerp_angle(rotation.y, _yaw_to_direction(tangent), 1.0 - exp(-3.0 * delta))
	if _model != null:
		_model.position = Vector3(0.0, sin(_idle_phase * 0.8) * 0.03, 0.0)
		_model.rotation = Vector3.ZERO

func _yaw_to_direction(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)

func _apply_visuals(delta: float) -> void:
	var airspeed := 0.0
	if _player != null:
		# The controller keeps its airspeed private; fall back to 0 while it is absent.
		var current: Variant = _player.get("_airspeed")
		if current is float:
			airspeed = current
	var cruise := 15.0  # Matches the Whooping Crane cruise speed.
	var speed_fraction := clampf(airspeed / cruise, 0.0, 2.0)

	var resting := not _joined
	# Unrecruited birds are perched/resting on the ground or a rim, so they
	# hold the folded pose too; recruited birds fold when they land.
	var landing := _phase == Phase.LANDED or resting
	var circling := _phase == Phase.CIRCLE
	var descending := _phase == Phase.DESCEND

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
	if _hop_timer > 0.0:
		angle += sin(_hop_timer * 24.0) * 0.6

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

func _on_proximity_body_entered(body: Node3D) -> void:
	if _joined:
		return
	if not _is_bird(body):
		return
	_join_flock()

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
	var transform := xform * node.transform
	if node is MeshInstance3D and node.mesh != null:
		boxes.append(transform * node.get_aabb())
	for child in node.get_children():
		if child is Node3D:
			_merge_bounds(child, transform, boxes)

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
