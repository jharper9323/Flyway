extends Node

## Session-wide game state for Flyway.
## Tracks which species the player is flying and which stopover they are heading to.

signal active_species_changed(species: BirdSpecies)
signal current_stop_index_changed(index: int)
## Emitted when the bird reaches a stopover; index is that stopover's route index.
signal stop_advanced(stop_name: String, stop_index: int)
## Emitted when the bird flies through the goal ring at the final stopover.
signal migration_completed

const DEFAULT_SPECIES_PATH: String = "res://data/birds/arctic_tern.tres"
## Fallback flyway, used when the active species does not define its own stopovers.
const MIGRATION_ROUTE := ["Arctic Tundra", "Coastal Wetlands", "Southern Estuary"]

## Bird species currently being flown (null until a species is selected).
@export var active_species: BirdSpecies = null
## Index into the active flyway's stopovers the player is currently approaching.
@export var current_stop_index: int = -1
## Seconds spent in flight during the current migration run.
var migration_elapsed_sec: float = 0.0
## Landmark display names discovered this run (in memory).
var discovered_landmarks: Array[String] = []

var _clock_running: bool = false

func _ready() -> void:
	if active_species == null:
		load_default_species()

func _process(delta: float) -> void:
	if _clock_running:
		migration_elapsed_sec += delta

## Loads the default species from disk so GameState is always usable in isolation.
func load_default_species() -> BirdSpecies:
	var resource := load(DEFAULT_SPECIES_PATH) as BirdSpecies
	if resource != null:
		active_species = resource
		active_species_changed.emit(active_species)
	return active_species

## Replaces the active species (e.g. when the player picks one at the hub).
func set_active_species(species: BirdSpecies) -> void:
	if species == null or active_species == species:
		return
	active_species = species
	current_stop_index = clampi(current_stop_index, -1, get_route().size())
	active_species_changed.emit(active_species)
	current_stop_index_changed.emit(current_stop_index)

## Stopovers for the active species, or the default route when it defines none.
func get_route() -> PackedStringArray:
	var route := PackedStringArray()
	if active_species != null:
		route = active_species.stop_names
	if route.is_empty():
		route = PackedStringArray(MIGRATION_ROUTE)
	return route

## Moves the player's target stopover forward or backward along the flyway.
func advance_stop() -> void:
	var route := get_route()
	if current_stop_index >= route.size():
		return
	var reached_index := current_stop_index
	current_stop_index += 1
	if reached_index >= 0:
		stop_advanced.emit(route[reached_index], reached_index)
	current_stop_index_changed.emit(current_stop_index)
	if is_migration_complete():
		_clock_running = false
		migration_completed.emit()

func retreat_stop() -> void:
	if current_stop_index <= -1:
		return
	current_stop_index -= 1
	current_stop_index_changed.emit(current_stop_index)

## Sends the player back to the first stopover, e.g. after picking a species.
## Restarts the migration clock unless start_clock is false.
func reset_stops(start_clock: bool = true) -> void:
	current_stop_index = 0
	migration_elapsed_sec = 0.0
	_clock_running = start_clock
	current_stop_index_changed.emit(current_stop_index)

## Total flight time of the current run, formatted as m:ss.
func get_migration_time_string() -> String:
	var total_sec := int(migration_elapsed_sec)
	return "%d:%02d" % [floori(total_sec / 60.0), total_sec % 60]

func get_stop_count() -> int:
	return get_route().size()

## Name of the stopover being approached, for the flight HUD.
func get_current_stop_name() -> String:
	var route := get_route()
	if current_stop_index < 0:
		return "Departure pending"
	if current_stop_index >= route.size():
		return "Migration complete"
	return route[current_stop_index]

func is_migration_complete() -> bool:
	return current_stop_index >= get_route().size()

func get_active_species_name() -> String:
	return active_species.species_name if active_species != null else "Unknown"

## Adds stamina to the player (e.g. from a thermal updraft), clamped to max.
func refill_stamina(amount: float) -> void:
	var bird := _find_bird()
	if bird == null:
		return
	var max_stamina: float = bird.get("max_stamina")
	if max_stamina <= 0.0:
		return
	bird.set("stamina", clampf(bird.get("stamina") + amount, 0.0, max_stamina))
	bird.stamina_changed.emit(bird.get("stamina") / max_stamina)

## Restores the bird's stamina to full, e.g. when it reaches a stopover.
func refill_stamina_to_max() -> void:
	var bird := _find_bird()
	if bird == null:
		return
	var max_stamina: float = bird.get("max_stamina")
	if max_stamina <= 0.0:
		return
	bird.set("stamina", max_stamina)
	bird.stamina_changed.emit(1.0)

func discover_landmark(display_name: String) -> bool:
	if display_name in discovered_landmarks:
		return false
	discovered_landmarks.append(display_name)
	return true

func _find_bird() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var node := tree.root.find_child("Player", true, false)
	# Only accept the player controller (it exposes stamina/max_stamina).
	if node == null or not node.get("stamina") is float:
		return null
	return node