extends Node

## Session-wide game state for Flyway.
## Tracks which species the player is flying and which stopover they are heading to.

signal active_species_changed(species: BirdSpecies)
signal current_stop_index_changed(index: int)

const DEFAULT_SPECIES_PATH: String = "res://data/birds/arctic_tern.tres"
## Stopovers along the default flyway, visited in order starting at index 0.
const MIGRATION_ROUTE := ["Arctic Tundra", "Coastal Wetlands", "Southern Estuary"]

## Bird species currently being flown (null until a species is selected).
@export var active_species: BirdSpecies = null
## Index into the active flyway's stopovers the player is currently approaching.
@export var current_stop_index: int = -1

func _ready() -> void:
	if active_species == null:
		load_default_species()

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
	active_species_changed.emit(active_species)

## Moves the player's target stopover forward or backward along the flyway.
func advance_stop() -> void:
	if current_stop_index >= MIGRATION_ROUTE.size():
		return
	current_stop_index += 1
	current_stop_index_changed.emit(current_stop_index)

func retreat_stop() -> void:
	if current_stop_index <= -1:
		return
	current_stop_index -= 1
	current_stop_index_changed.emit(current_stop_index)

## Sends the player back to the first stopover, e.g. after picking a species.
func reset_stops() -> void:
	current_stop_index = 0
	current_stop_index_changed.emit(current_stop_index)

func get_stop_count() -> int:
	return MIGRATION_ROUTE.size()

## Name of the stopover being approached, for the flight HUD.
func get_current_stop_name() -> String:
	if current_stop_index < 0:
		return "Departure pending"
	if current_stop_index >= MIGRATION_ROUTE.size():
		return "Migration complete"
	return MIGRATION_ROUTE[current_stop_index]

func is_migration_complete() -> bool:
	return current_stop_index >= MIGRATION_ROUTE.size()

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

func _find_bird() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var node := tree.root.find_child("Player", true, false)
	# Only accept the player controller (it exposes stamina/max_stamina).
	if node == null or not node.get("stamina") is float:
		return null
	return node