class_name DepartureGate
extends Area3D

## A stopover's departure gate: an invisible tailwind corridor the bird flies into
## to leave for the next leg of the flyway.
##
## The corridor carries every CharacterBody3D along wind_direction and eases the
## player's stamina drain, so entering it reads as catching the tailwind. The first
## time the player bird enters, the gate advances the route to the next stopover
## (without an arrival banner in the departing scene) and hands the run to
## `next_scene_path`. The next stopover announces its own arrival.

## Emitted once the route has been advanced; carries the stopover being flown to.
signal departed(next_stop_name: String)
signal departure_triggered()

## Short name for the gate, e.g. "Platte River Tailwind".
@export var gate_name: String = "Departure Gate"
## Scene handed the run when the bird enters. Empty keeps the bird in this scene.
@export var next_scene_path: String = ""
## Route index handed to the next stopover. -1 advances exactly one stop.
@export var next_stop_index: int = -1
## Only depart when the stopover at `next_stop_index` has this route name. Empty
## lets any species use the gate; a name keeps a species-specific stopover scene
## from hijacking another bird's flyway.
@export var required_next_stop_name: String = ""
## Announce the arrival here instead of leaving it to the next scene.
## Kept for scene compatibility; the destination scene announces its own arrival.
@export var announce_arrival: bool = false
## Minimum forage required before southward departure.
@export var min_forage_for_departure: int = 6
## Minimum flock count required before southward departure.
@export var min_flock_for_departure: int = 3
## Demo builds skip the full stopover threaded load and end on the demo screen.
## Wood Buffalo demo preset: demo_mode = true, min_flight_duration = 16.0.
@export var migration_demo_mode: bool = false
## Minimum flight time in seconds before the destination scene is swapped in.
## Wood Buffalo full-game preset: demo_mode = false, min_flight_duration = 7.0.
@export var migration_min_flight_duration: float = 7.0
## Seconds the tailwind corridor carries the bird before the hand-off.
## Retained for scene compatibility; the transition manager owns the hand-off.
@export var transition_delay: float = 0.9

@export var wind_direction: Vector3 = Vector3(0.0, 0.0, 1.0):
	set(value):
		wind_direction = value
		if wind_direction.length() > 0.0:
			wind_direction = wind_direction.normalized()

@export var boost_speed: float = 14.0
## Stamina drain multiplier for the player while inside (1.0 = normal drain).
@export var stamina_drain_multiplier: float = 0.35

var _bodies: Array[CharacterBody3D] = []
var _triggered: bool = false

func _ready() -> void:
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	departure_triggered.connect(_on_departure_triggered)

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		_bodies.append(body)
	if _triggered or not _is_bird(body) or not _can_depart():
		return
	_triggered = true
	_depart()

## True when this gate belongs to the active species' current leg. A named
## next stopover keeps a crane-only scene from hijacking another bird's flyway.
func _can_depart() -> bool:
	var target: int = _target_index()
	if target < 0 or GameState.current_stop_index > target:
		return false
	if required_next_stop_name.is_empty():
		return true
	var route: PackedStringArray = GameState.get_route()
	if target >= route.size():
		return false
	return route[target] == required_next_stop_name

func _target_index() -> int:
	if next_stop_index >= 0:
		return next_stop_index
	return GameState.current_stop_index + 1

func _on_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		_bodies.erase(body)

func _physics_process(delta: float) -> void:
	if _bodies.is_empty():
		return
	var push := wind_direction * boost_speed * delta
	for body in _bodies:
		if _is_bird(body):
			# flight_controller rebuilds velocity from input every frame, so the
			# corridor carries the bird instead of nudging a velocity it discards.
			body.move_and_collide(push)
		else:
			body.velocity += push
	_apply_stamina_relief(delta)

## Hands the run to the migration flight. The route is deliberately not advanced
## here: the transition manager swaps in the destination and updates the stop
## metadata only at the final swap, so the departing HUD cannot show Stop 2 while
## the bird is still over Wood Buffalo or in the migration scene.
func _depart() -> void:
	GameState.departure_ready = true
	var target: int = _target_index()
	departed.emit(_target_stop_name(target))
	if next_scene_path.is_empty():
		return
	departure_triggered.emit()

func _on_departure_triggered() -> void:
	GameState.request_migration_transition(next_scene_path, _target_index(), migration_demo_mode, migration_min_flight_duration)

func _target_stop_name(target: int) -> String:
	var route: PackedStringArray = GameState.get_route()
	if target >= 0 and target < route.size():
		return route[target]
	return GameState.get_current_stop_name()

## The player bird is the CharacterBody3D that exposes stamina.
func _is_bird(body: Node) -> bool:
	return body.get("stamina") is float

func _apply_stamina_relief(delta: float) -> void:
	var relief := 1.0 - clampf(stamina_drain_multiplier, 0.0, 1.0)
	if relief <= 0.0:
		return
	var bird := _find_bird()
	if bird == null or not _bodies.has(bird):
		return
	var max_stamina := float(bird.get("max_stamina"))
	if max_stamina <= 0.0:
		return
	var stamina := clampf(float(bird.get("stamina")) + relief * 18.0 * delta, 0.0, max_stamina)
	bird.set("stamina", stamina)
	bird.emit_signal("stamina_changed", stamina / max_stamina)

func _find_bird() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var node := tree.root.find_child("Player", true, false)
	if node == null or not node.get("stamina") is float:
		return null
	return node
