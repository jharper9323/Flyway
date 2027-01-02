extends Node

## Session-wide game state for Flyway.
## Tracks which species the player is flying and which stopover they are heading to.

signal active_species_changed(species: BirdSpecies)
signal current_stop_index_changed(index: int)
## Emitted when the bird reaches a stopover; index is that stopover's route index.
signal stop_advanced(stop_name: String, stop_index: int)
## Emitted when the bird flies through the goal ring at the final stopover.
signal migration_completed
## Emitted the first time the bird rests on a Golden Hour viewpoint; `landmark_name`
## is the landmark it overlooks and `fact` is that postcard's one-line park fact.
signal postcard_unlocked(landmark_name: String, fact: String)
## Emitted when the Golden Hour postcard cinematic starts or ends. The flight HUD
## uses it to hide every element and restore them when the shot is over.
signal postcard_mode_changed(active: bool)
## Emitted when a rare feather or pebble is picked up; `count` is 1..RARE_COLLECTIBLE_TOTAL.
signal rare_collectible_collected(display_name: String, count: int)
## Emitted when a companion bird joins the flock; count is the new flock size.
signal flock_joined(count: int)
## Emitted when a forage pickup is collected; count is 1..FORAGE_TOTAL.
signal forage_collected(display_name: String, count: int)
## Emitted when a stamina course is cleared for the first time; the manager has
## already raised max stamina by `bonus`.
signal stamina_course_completed(course_id: String, display_name: String, bonus: float)
## Emitted when the thermal chain count changes.
signal thermal_chain_changed(count: int)
## Emitted when the player chains three unique thermals without landing or flapping.
signal catch_the_draft_completed()

const DEFAULT_SPECIES_PATH: String = "res://data/birds/arctic_tern.tres"
## Fallback flyway, used when the active species does not define its own stopovers.
const MIGRATION_ROUTE := ["Arctic Tundra", "Coastal Wetlands", "Southern Estuary"]
## Rare feathers and pebbles hidden around the Wood Buffalo stopover.
const RARE_COLLECTIBLE_TOTAL: int = 5
## Forage pickups (snails, nymphs, tubers and frogs) across the Wood Buffalo wetlands.
const FORAGE_TOTAL: int = 12
## Permanent max-stamina bonus granted by each forage pickup, in stamina points.
const FORAGE_STAMINA_BONUS: float = 5.0

## Bird species currently being flown (null until a species is selected).
@export var active_species: BirdSpecies = null
## Index into the active flyway's stopovers the player is currently approaching.
@export var current_stop_index: int = -1
## Seconds spent in flight during the current migration run.
var migration_elapsed_sec: float = 0.0
## Landmark display names discovered this run (in memory).
var discovered_landmarks: Array[String] = []
## Stable ids behind those names (e.g. "WoodBisonHerd1" or "SaltPlains"). The
## dictionary, not the display name, is the one-shot guard so three bison herds
## all reporting "Wood Bison Herd" can never re-fire the same banner.
var discovered_ids: Dictionary = {}
## True while a Golden Hour postcard cinematic is on screen. The HUD hides every
## element while it is set and restores its previous visibility on exit.
var postcard_mode: bool = false
## Golden Hour postcard facts keyed by landmark name, plus the discovery order the
## journal lists them in.
var postcards: Dictionary = {}
var postcard_order: Array[String] = []
## Rare feathers and pebbles found so far: their display names, in pickup order,
## and the matching ids so a collectible never counts twice.
var rare_collectibles: Array[String] = []
var rare_collectible_ids: Array[String] = []
## Number of rare collectibles found (0..RARE_COLLECTIBLE_TOTAL).
var rare_collectibles_count: int = 0
## Companion birds that have joined the player's flock (Lost Flock bonus).
var flock_count: int = 0
## Companion ids already recruited, so a bird is never counted twice.
var _joined_flock_ids: Array[String] = []
## Forage pickups found this run: display names in pickup order, and the stable ids
## so a pickup never counts twice (0..FORAGE_TOTAL).
var forage_count: int = 0
var forage_ids: Array[String] = []
## Per-stop counters. Each stopover scene starts fresh with begin_stop(), while the
## run-wide totals above keep the whole migration's tally for the journal.
var stop_discoveries: int = 0
var stop_forage: int = 0
## True while the bird is flying through the current stop's departure tailwind.
var departure_ready: bool = false
## Permanent max-stamina upgrades earned from forage. BirdPlayer adds this on top of
## the species' base stamina, so every upgrade survives the stopover scene change.
var max_stamina_bonus: float = 0.0
## One-shot ids of stamina courses cleared this run. A course can only award its
## +15..+20 max-stamina bonus once, even if its final gate is re-entered.
var completed_stamina_course_ids: Array[String] = []
## Consecutive unique thermals entered without landing or flapping (Catch the Draft bonus).
var thermal_chain_count: int = 0
## Thermal ids in the current chain, kept unique so re-entries don't double-count.
var _thermal_chain: Array[String] = []
## Whether the Catch the Draft bonus objective is already complete.
var catch_the_draft_complete: bool = false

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
## Pass announce = false when a departure gate advances the route and the next
## stopover scene announces its own arrival instead.
func advance_stop(announce: bool = true) -> void:
	var route := get_route()
	if current_stop_index >= route.size():
		return
	var reached_index := current_stop_index
	current_stop_index += 1
	var arrived_index := current_stop_index - 1
	if announce and arrived_index >= 0 and arrived_index < route.size():
		stop_advanced.emit(route[arrived_index], arrived_index)
	current_stop_index_changed.emit(current_stop_index)
	if is_migration_complete():
		_clock_running = false
		migration_completed.emit()

## Enters a stopover scene: pins the route index, clears the per-stop counters and
## starts the flight clock. The run-wide totals, journal and stamina upgrades stay.
func begin_stop(stop_index: int) -> void:
	current_stop_index = clampi(stop_index, 0, get_route().size())
	stop_discoveries = 0
	stop_forage = 0
	departure_ready = false
	_clock_running = true
	current_stop_index_changed.emit(current_stop_index)

## Re-emits the current stopover's arrival so the new scene's HUD can welcome the
## bird after a departure gate hands the run over.
func announce_stop_arrival() -> void:
	var route := get_route()
	if current_stop_index < 0 or current_stop_index >= route.size():
		return
	stop_advanced.emit(route[current_stop_index], current_stop_index)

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
	stop_discoveries = 0
	stop_forage = 0
	departure_ready = false
	max_stamina_bonus = 0.0
	completed_stamina_course_ids.clear()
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

## Records a landmark/wildlife discovery. `discovery_id` is the stable volume id
## ("WoodBisonHerd1", "SaltPlains", ...); when omitted the display name is used.
## Returns false when that id was already announced, so the same banner can never
## fire twice per session even if several volumes report the same display name.
func discover_landmark(display_name: String, discovery_id: String = "") -> bool:
	if display_name.is_empty():
		return false
	var id := discovery_id if not discovery_id.is_empty() else display_name
	if discovered_ids.has(id):
		return false
	if discovered_landmarks.has(display_name):
		# A different id shares a display name (e.g. a second bison herd): the
		# name is already on the player's list, so stay quiet and keep the first id.
		discovered_ids[id] = display_name
		return false
	discovered_ids[id] = display_name
	discovered_landmarks.append(display_name)
	stop_discoveries += 1
	return true

## Enters or leaves Golden Hour postcard mode. The HUD observes this signal and
## hides/restores every element as a unit.
func set_postcard_mode(active: bool) -> void:
	if postcard_mode == active:
		return
	postcard_mode = active
	postcard_mode_changed.emit(active)

## Stores a Golden Hour postcard the first time its viewpoint is rested on.
## Returns false when the landmark already has one, so the camera pan can stay
## repeatable while the journal entry only lands once.
func unlock_postcard(landmark_name: String, fact: String) -> bool:
	if landmark_name.is_empty() or postcards.has(landmark_name):
		return false
	postcards[landmark_name] = fact
	postcard_order.append(landmark_name)
	postcard_unlocked.emit(landmark_name, fact)
	return true

## Landmark names with a postcard, in the order the player unlocked them.
func get_postcard_names() -> PackedStringArray:
	return PackedStringArray(postcard_order)

func get_postcard_fact(landmark_name: String) -> String:
	return String(postcards.get(landmark_name, ""))

## Records a rare feather or pebble. Returns false when the id was already found,
## so re-entering a pickup area can never double count it.
func collect_rare_collectible(collectible_id: String, display_name: String) -> bool:
	if collectible_id.is_empty() or collectible_id in rare_collectible_ids:
		return false
	rare_collectible_ids.append(collectible_id)
	rare_collectibles.append(display_name)
	rare_collectibles_count = mini(rare_collectibles_count + 1, RARE_COLLECTIBLE_TOTAL)
	rare_collectible_collected.emit(display_name, rare_collectibles_count)
	return true

func has_rare_collectible(collectible_id: String) -> bool:
	return collectible_id in rare_collectible_ids

func is_rare_collection_complete() -> bool:
	return rare_collectibles_count >= RARE_COLLECTIBLE_TOTAL

## Records a forage pickup. Returns false when the id was already found, so a
## pickup the bird skims past again can never double count.
func collect_forage(pickup_id: String, display_name: String) -> bool:
	if pickup_id.is_empty() or pickup_id in forage_ids:
		return false
	forage_ids.append(pickup_id)
	forage_count = mini(forage_count + 1, FORAGE_TOTAL)
	stop_forage = mini(stop_forage + 1, FORAGE_TOTAL)
	forage_collected.emit(display_name, stop_forage)
	return true

func has_forage(pickup_id: String) -> bool:
	return pickup_id in forage_ids

func is_forage_collection_complete() -> bool:
	return forage_count >= FORAGE_TOTAL

## Permanently raises the player's max stamina by `amount` and refills current
## stamina to the new maximum, so each forage pickup leaves the bird a little
## stronger for the rest of the migration.
func increase_max_stamina(amount: float) -> void:
	max_stamina_bonus += amount
	var bird := _find_bird()
	if bird == null:
		return
	var max_stamina: float = bird.get("max_stamina")
	if max_stamina <= 0.0:
		return
	bird.set("max_stamina", max_stamina + amount)
	bird.set("stamina", bird.get("max_stamina"))
	bird.stamina_changed.emit(1.0)

## True when this stamina course id was already cleared in the current run.
func has_completed_stamina_course(course_id: String) -> bool:
	return course_id in completed_stamina_course_ids

## Locks a one-shot course id and returns false when it was already cleared.
func register_stamina_course_completion(course_id: String) -> bool:
	if course_id.is_empty() or has_completed_stamina_course(course_id):
		return false
	completed_stamina_course_ids.append(course_id)
	return true

## Clears a stamina course exactly once: locks the id, raises max stamina by
## `bonus` (+15..+20 per course) and emits the HUD toast signal.
func complete_stamina_course(course_id: String, display_name: String, bonus: float) -> bool:
	if not register_stamina_course_completion(course_id):
		return false
	increase_max_stamina(bonus)
	stamina_course_completed.emit(course_id, display_name, bonus)
	return true

## Recruits a companion bird into the flock. Safe to call more than once per bird.
func join_flock(companion_id: String) -> int:
	if companion_id in _joined_flock_ids:
		return flock_count
	_joined_flock_ids.append(companion_id)
	flock_count = _joined_flock_ids.size()
	flock_joined.emit(flock_count)
	return flock_count

## Registers the player entering a thermal, extending the Catch the Draft chain.
## Re-entering a thermal already in the chain does not break or extend it.
func register_thermal_entry(thermal_id: String) -> int:
	if catch_the_draft_complete:
		return thermal_chain_count
	if thermal_id in _thermal_chain:
		return thermal_chain_count
	_thermal_chain.append(thermal_id)
	thermal_chain_count = _thermal_chain.size()
	thermal_chain_changed.emit(thermal_chain_count)
	if thermal_chain_count >= 3:
		catch_the_draft_complete = true
		catch_the_draft_completed.emit()
	return thermal_chain_count

## Resets the thermal chain: landing, perching or flapping between thermals.
func reset_thermal_chain() -> void:
	_thermal_chain.clear()
	thermal_chain_count = 0
	thermal_chain_changed.emit(0)

func _find_bird() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var node := tree.root.find_child("Player", true, false)
	# Only accept the player controller (it exposes stamina/max_stamina).
	if node == null or not node.get("stamina") is float:
		return null
	return node