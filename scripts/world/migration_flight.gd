class_name MigrationFlight
extends Node3D

## Hand-off flight between stopovers.
##
## Presets used by the Wood Buffalo legs:
## - Demo: demo_mode = true, min_flight_duration = 16.0.
## - Full game: demo_mode = false, min_flight_duration = 7.0.
##
## The departure gate fades to this scene and hands over the destination without
## advancing the route. This scene loads the destination threaded in full game
## mode, or waits out the demo flight and ends on the demo screen. The stop index
## moves to the destination only immediately before the final swap, so the main
## HUD can never show Stop 2 while the bird is still over Wood Buffalo or in the
## migration scene.

const FADE_COLOR: Color = Color(1.0, 0.98, 0.95, 1.0)
const DEFAULT_DEMO_END_SCREEN: String = "res://scenes/ui/demo_end_screen.tscn"
const DEFAULT_NEXT_SCENE: String = "res://scenes/stops/platte_river.tscn"
const DEFAULT_MIN_FLIGHT_DURATION: float = 7.0
const DEFAULT_STOP_INDEX: int = 1

## Demo builds skip the full stopover and end on the dedicated demo screen.
@export var demo_mode: bool = false
## Destination scene loaded with ResourceLoader.load_threaded_request.
@export var next_scene_path: String = DEFAULT_NEXT_SCENE
## Minimum flight time in seconds before the destination is swapped in.
@export var min_flight_duration: float = DEFAULT_MIN_FLIGHT_DURATION
## Screen shown when demo mode completes; missing paths fall back cleanly.
@export var demo_end_screen_path: String = DEFAULT_DEMO_END_SCREEN
## Route index of the destination (1 is Stop 2/3: Platte River Stopover).
@export var target_stop_index: int = DEFAULT_STOP_INDEX
## Warm cloud-white fade duration in seconds.
@export var fade_duration: float = 0.5

signal migration_demo_complete
signal migration_load_failed(error: int)

var _elapsed: float = 0.0
var _transitioning: bool = false
var _load_failed: bool = false
var _load_complete: bool = false
var _demo_completed: bool = false
var _loaded_scene: PackedScene = null
var _load_error: int = OK
var _progress: Array[float] = []
var _fade: ColorRect = null
var _fade_layer: CanvasLayer = null
var _fade_tween: Tween = null
var _fade_callback: Callable = Callable()


func _ready() -> void:
	_apply_transition_config()
	_elapsed = 0.0
	_transitioning = false
	_load_failed = false
	_load_complete = false
	_demo_completed = false
	_loaded_scene = null
	_load_error = OK
	_progress = []
	fade_duration = clampf(fade_duration, 0.0, 5.0)
	min_flight_duration = clampf(min_flight_duration, 0.0, 3600.0)
	_build_fade_overlay()
	if demo_mode:
		# Demo builds may strip the full stopover scene. Never request it
		# threaded; the demo ends on the dedicated end screen instead.
		return
	if next_scene_path.is_empty():
		_abort_transition("MigrationFlight: next_scene_path is empty; cannot load the destination.")
		return
	var err: int = ResourceLoader.load_threaded_request(next_scene_path)
	if err == OK or err == ERR_ALREADY_IN_USE:
		_load_error = OK
		return
	_load_error = err
	_abort_transition("MigrationFlight: failed to start a threaded load of '%s' (error %d)." % [next_scene_path, err])


func _process(delta: float) -> void:
	if _transitioning or _demo_completed:
		return
	_elapsed += delta
	if demo_mode:
		if _elapsed >= min_flight_duration:
			_begin_final_fade(_on_demo_flight_complete)
		return
	if _load_failed:
		return
	if _load_complete:
		if _elapsed >= min_flight_duration:
			_begin_final_fade(_on_full_flight_complete)
		return
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(next_scene_path, _progress)
	if status == ResourceLoader.ThreadLoadStatus.THREAD_LOAD_LOADED:
		var loaded: Resource = ResourceLoader.load_threaded_get(next_scene_path)
		var packed: PackedScene = loaded as PackedScene
		if packed == null:
			_abort_transition("MigrationFlight: threaded load of '%s' finished without a PackedScene." % next_scene_path)
			return
		_loaded_scene = packed
		_load_complete = true
		if _elapsed >= min_flight_duration:
			_begin_final_fade(_on_full_flight_complete)
	elif status == ResourceLoader.ThreadLoadStatus.THREAD_LOAD_FAILED:
		_abort_transition("MigrationFlight: threaded load of '%s' failed." % next_scene_path)


## Applies the pending hand-off configuration when GameState opened this scene,
## while letting explicit scene exports win for standalone runs.
func _apply_transition_config() -> void:
	if not GameState.has_method("get_migration_transition_config"):
		return
	var config: Dictionary = GameState.get_migration_transition_config()
	if not bool(config.get("active", false)):
		return
	demo_mode = bool(config.get("demo_mode", false))
	next_scene_path = str(config.get("next_scene_path", next_scene_path))
	min_flight_duration = float(config.get("min_flight_duration", min_flight_duration))
	target_stop_index = int(config.get("stop_index", target_stop_index))


## Uses the fade owned by GameState when this scene was opened by the hand-off,
## otherwise creates one. A hand-off overlay starts opaque and is eased out so
## the flight scene is revealed instead of popping in.
func _build_fade_overlay() -> void:
	var handed_layer: CanvasLayer = null
	if GameState.migration_transition_active:
		handed_layer = GameState.hand_off_transition_fade(self)
	if handed_layer != null:
		_fade_layer = handed_layer
	else:
		_fade_layer = get_node_or_null("FadeLayer") as CanvasLayer
		if _fade_layer == null:
			_fade_layer = CanvasLayer.new()
			_fade_layer.name = "FadeLayer"
			_fade_layer.layer = 100
			add_child(_fade_layer)
	var existing: ColorRect = _fade_layer.get_node_or_null("Fade") as ColorRect
	if existing != null:
		_fade = existing
	else:
		_fade = ColorRect.new()
		_fade.name = "Fade"
		_fade.color = FADE_COLOR
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_fade_layer.add_child(_fade)
	if handed_layer != null:
		_fade.modulate.a = 1.0
		_fade_tween = create_tween()
		_fade_tween.tween_property(_fade, "modulate:a", 0.0, fade_duration)
	else:
		_fade.modulate.a = 0.0


## Starts the warm cloud-white fade into the destination. The route is advanced
## by the callback only after this fade completes.
func _begin_final_fade(callback: Callable) -> void:
	if _transitioning:
		return
	_transitioning = true
	_fade_callback = callback
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _fade == null:
		return
	_fade.modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "modulate:a", 1.0, fade_duration)
	_fade_tween.finished.connect(_on_fade_finished, CONNECT_ONE_SHOT)


func _on_fade_finished() -> void:
	if not _fade_callback.is_valid():
		return
	var callback: Callable = _fade_callback
	_fade_callback = Callable()
	callback.call()


func _on_full_flight_complete() -> void:
	if _loaded_scene == null:
		_abort_transition("MigrationFlight: destination scene is missing after a successful load.")
		return
	# Update the stopover metadata only now, immediately before the swap. The
	# arriving scene's own begin_stop() handles per-stop counters and the clock.
	GameState.set_migration_stop_index(target_stop_index)
	GameState.reset_migration_transition_state()
	get_tree().change_scene_to_packed(_loaded_scene)


func _on_demo_flight_complete() -> void:
	GameState.reset_migration_transition_state()
	var packed: PackedScene = _load_packed_scene(demo_end_screen_path)
	if packed == null:
		_emit_demo_complete()
		return
	get_tree().change_scene_to_packed(packed)


func _load_packed_scene(path: String) -> PackedScene:
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		return null
	var loaded: Resource = load(path)
	var packed: PackedScene = loaded as PackedScene
	if packed == null:
		push_error("MigrationFlight: '%s' is not a PackedScene." % path)
	return packed


## Missing demo end screen: fall back safely instead of leaving a white screen.
func _emit_demo_complete() -> void:
	_demo_completed = true
	GameState.reset_migration_transition_state()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _fade != null:
		var fade_tween: Tween = create_tween()
		fade_tween.tween_property(_fade, "modulate:a", 0.0, fade_duration)
	migration_demo_complete.emit()


func _abort_transition(message: String) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _fade != null:
		var fade_tween: Tween = create_tween()
		fade_tween.tween_property(_fade, "modulate:a", 0.0, fade_duration)
	GameState.reset_migration_transition_state()
	_transitioning = false
	_load_failed = true
	if _load_error != OK:
		migration_load_failed.emit(_load_error)
	push_error(message)