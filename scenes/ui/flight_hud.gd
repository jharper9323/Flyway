extends CanvasLayer

## Cozy flight HUD: a compact warm telemetry panel instead of a raw dev-text stack.
##
## The panel shows the active species and stop, stamina and forage as progress
## bars with small value labels, the flock as pips plus a count, and the
## discovery/rare-find tally. The top-centre arrival and discovery banners keep
## their soft dark pills so they stay readable against the daylight sky.
##
## Golden Hour postcard mode is driven by GameState.postcard_mode (set by the
## vista when the cinematic camera starts and finishes). While it is active every
## element under CozyHudRoot is hidden; when the shot ends the previous visibility
## is restored.

const MIGRATION_COMPLETE_SCENE_PATH: String = "res://scenes/ui/migration_complete.tscn"
## How long the arrival banner stays fully visible before fading out.
const TOAST_HOLD_SEC: float = 2.5
const TOAST_FADE_SEC: float = 0.6
## Arrival banners ("Took off"/"Landed") are short so a status never sits over
## the next discovery or forage pickup; hold plus fade totals ~1.2s.
const ARRIVAL_HOLD_SEC: float = 0.7
const ARRIVAL_FADE_SEC: float = 0.5
## Landmark discovery banner timing; it sits on its own label so it never hides
## an arrival banner.
const DISCOVERY_HOLD_SEC: float = 3.2
const DISCOVERY_FADE_SEC: float = 0.8
## Short pause on the final arrival so the banner is readable before the hand-off.
const COMPLETE_DELAY_SEC: float = 1.6

## The arrival and landmark banners sit at the top centre, where the bright amber
## sunset sky of a stopover washes out pale text. Each one gets a soft dark pill
## behind it plus a blurred drop shadow, so it stays crisp over both the glare and
## the dark riverbanks below.
const BANNER_PILL_COLOR: Color = Color(0.02, 0.04, 0.07, 0.42)
const BANNER_PILL_BORDER_COLOR: Color = Color(0.86, 0.93, 1.0, 0.14)
const BANNER_PILL_BORDER_WIDTH: int = 1
const BANNER_PILL_CORNER_RADIUS: int = 16
const BANNER_PILL_PAD_X: float = 22.0
const BANNER_PILL_PAD_Y: float = 4.0
const BANNER_SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
const BANNER_SHADOW_OFFSET: Vector2i = Vector2i(0, 2)
## Blur radius of the shadow behind the glyphs; kept small so it reads as a soft
## halo rather than a second outline.
const BANNER_SHADOW_SOFTNESS: int = 6

## Compass strip geometry: eight directions per 360-degree turn, one cycle
## across the 320 px viewport. Three cycles are laid side by side so the strip
## can wrap seamlessly while the heading label stays centred under the caret.
const COMPASS_CYCLE: float = 320.0
const COMPASS_STEP: float = COMPASS_CYCLE / 8.0
const COMPASS_CENTER: float = COMPASS_CYCLE * 0.5
const COMPASS_REPEATS: int = 3
const COMPASS_LABEL_CARDINAL: int = 16
const COMPASS_LABEL_INTERCARDINAL: int = 13

## Cozy palette: warm cream on a low-alpha brown panel, amber for stamina and
## sage for forage. All values are opaque-ish so the HUD stays crisp over both
## bright skies and dark tree lines at 1280x800 and 1920x1080.
const COZY_PANEL_BG: Color = Color(0.10, 0.075, 0.055, 0.68)
const COZY_PANEL_BORDER: Color = Color(1.0, 0.86, 0.62, 0.22)
const COZY_TEXT: Color = Color(1.0, 0.965, 0.89, 1.0)
const COZY_TEXT_DIM: Color = Color(0.84, 0.82, 0.74, 0.95)
const COZY_AMBER: Color = Color(1.0, 0.78, 0.42, 1.0)
const COZY_SAGE: Color = Color(0.66, 0.84, 0.62, 1.0)
const COZY_TRACK: Color = Color(0.035, 0.028, 0.022, 0.72)
const COZY_PIP_INACTIVE: Color = Color(0.9, 0.85, 0.7, 0.2)
const COZY_FONT_SIZE: int = 18
const COZY_SMALL_FONT_SIZE: int = 13
const COZY_BAR_HEIGHT: float = 10.0

var _player: Node = null
var _toast_remaining: float = 0.0
var _toast_hold: float = TOAST_HOLD_SEC
var _toast_fade: float = TOAST_FADE_SEC
var _discovery_remaining: float = 0.0
var _transitioning: bool = false

var _compass_viewport: Control = null
var _compass_scroll: Control = null
var _toast_pill: Panel = null
var _discovery_pill: Panel = null
var _counter_label: Label = null
var _flock_label: Label = null
var _forage_label: Label = null
var _perch_prompt_label: Label = null

## Cozy panel parts.
var _hud_root: Control = null
var _stamina_bar: ProgressBar = null
var _forage_bar: ProgressBar = null
var _stamina_value_label: Label = null
var _forage_value_label: Label = null
var _flock_pips: Array[Panel] = []
var _flock_pip_styles: Array[StyleBoxFlat] = []
var _flock_pip_total: int = 6

## One-shot discovery guards. The id is the stable volume id from the vista
## ("WoodBisonHerd1", "SaltPlains", ...); the display name is the fallback for
## scenes/streams that only emit the old two-argument signal.
var _discovery_ids: Dictionary = {}
var _announced_names: Dictionary = {}

## True while a Golden Hour postcard cinematic owns the screen.
var _postcard_mode: bool = false

const DISCOVERY_TOTAL: int = 6

## Landmarks this stopover can reveal; the scene overrides it for its own map.
@export var discovery_total: int = DISCOVERY_TOTAL

@onready var info_label: Label = $InfoLabel
@onready var toast_label: Label = $ToastLabel
@onready var discovery_label: Label = $DiscoveryLabel
@onready var complete_timer: Timer = $CompleteTimer

func _ready() -> void:
	_player = get_node_or_null("../Player")
	_create_hud_extras()
	_style_banners()
	if _player != null:
		if _player.has_signal("perch_prompt_changed"):
			_player.perch_prompt_changed.connect(_on_perch_prompt_changed)
		if _player.has_signal("perched"):
			_player.perched.connect(_on_perched)
		if _player.has_signal("took_off"):
			_player.took_off.connect(_on_took_off)
		if _player.has_signal("landed"):
			_player.landed.connect(_on_landed)
		if _player.has_signal("flapped"):
			_player.flapped.connect(_on_flapped)
	toast_label.text = ""
	toast_label.modulate.a = 0.0
	discovery_label.text = ""
	discovery_label.modulate.a = 0.0
	complete_timer.timeout.connect(_on_complete_timer_timeout)
	GameState.stop_advanced.connect(_on_stop_advanced)
	GameState.migration_completed.connect(_on_migration_completed)
	GameState.postcard_unlocked.connect(_on_postcard_unlocked)
	GameState.rare_collectible_collected.connect(_on_rare_collectible_collected)
	if GameState.has_signal("flock_joined"):
		GameState.flock_joined.connect(_on_flock_joined)
	if GameState.has_signal("catch_the_draft_completed"):
		GameState.catch_the_draft_completed.connect(_on_catch_the_draft_completed)
	if GameState.has_signal("forage_collected"):
		GameState.forage_collected.connect(_on_forage_collected)
	if GameState.has_signal("stamina_course_completed"):
		GameState.stamina_course_completed.connect(_on_stamina_course_completed)
	if GameState.has_signal("postcard_mode_changed"):
		GameState.postcard_mode_changed.connect(_on_postcard_mode_changed)
	var vista := get_node_or_null("../WoodBuffaloVista")
	if vista == null:
		vista = get_node_or_null("../PlatteRiverVista")
	if vista != null and vista.has_signal("landmark_discovered_id"):
		# The new signal carries the stable id, which is what makes three bison
		# herds report one "Discovered: Wood Bison Herd" banner.
		vista.landmark_discovered_id.connect(_on_landmark_discovery_id)
	if vista != null and vista.has_signal("landmark_discovered"):
		vista.landmark_discovered.connect(_on_landmark_discovered)
	_apply_postcard_mode(GameState.postcard_mode)
	_refresh()
	_update_forage()
	_update_counter()
	_update_flock()

func _process(delta: float) -> void:
	_refresh()
	_update_toast(delta)
	_update_discovery(delta)
	_update_compass()
	_update_counter()
	_update_flock()
	_update_forage()
	_update_banner_pill(_toast_pill, toast_label)
	_update_banner_pill(_discovery_pill, discovery_label)

func _refresh() -> void:
	_update_header()
	_update_stamina()

func _update_header() -> void:
	if not is_instance_valid(info_label):
		return
	var stop_line := "Stop %d/%d: %s" % [
		clampi(GameState.current_stop_index + 1, 1, GameState.get_stop_count()),
		GameState.get_stop_count(),
		GameState.get_current_stop_name(),
	]
	if GameState.is_migration_complete():
		stop_line = "Route complete"
	info_label.text = "%s\n%s" % [GameState.get_active_species_name().to_upper(), stop_line]

func _update_stamina() -> void:
	if _stamina_bar == null:
		return
	var ratio := _stamina_ratio()
	_stamina_bar.value = ratio * 100.0
	if _stamina_value_label != null:
		_stamina_value_label.text = "%d%%" % int(round(ratio * 100.0))

func _stamina_ratio() -> float:
	if _player == null:
		return 0.0
	# Read the variants first: a missing property yields null (and float(null)
	# is an error), so guard before casting.
	var stamina_value: Variant = _player.get("stamina")
	var max_value: Variant = _player.get("max_stamina")
	if stamina_value == null or max_value == null:
		return 0.0
	var stamina := float(stamina_value)
	var max_stamina := float(max_value)
	if max_stamina <= 0.0:
		return 0.0
	return clampf(stamina / max_stamina, 0.0, 1.0)

func _update_toast(delta: float) -> void:
	if _toast_remaining <= 0.0:
		if toast_label.text != "":
			toast_label.text = ""
		toast_label.modulate.a = 0.0
		return
	_toast_remaining = maxf(_toast_remaining - delta, 0.0)
	toast_label.modulate.a = clampf(_toast_remaining / _toast_fade, 0.0, 1.0)
	if _toast_remaining <= 0.0:
		toast_label.text = ""

func _show_toast(message: String, arrival: bool = false) -> void:
	toast_label.text = message
	_toast_hold = ARRIVAL_HOLD_SEC if arrival else TOAST_HOLD_SEC
	_toast_fade = ARRIVAL_FADE_SEC if arrival else TOAST_FADE_SEC
	_toast_remaining = _toast_hold + _toast_fade
	toast_label.modulate.a = 1.0

## Clear the arrival/status toast at once so a newer discovery or forage banner
## never shares the screen with a stale "Took off"/"Landed" message.
func _hide_toast() -> void:
	toast_label.text = ""
	toast_label.modulate.a = 0.0
	_toast_remaining = 0.0

func _update_discovery(delta: float) -> void:
	if _discovery_remaining <= 0.0:
		return
	_discovery_remaining = maxf(_discovery_remaining - delta, 0.0)
	discovery_label.modulate.a = clampf(_discovery_remaining / DISCOVERY_FADE_SEC, 0.0, 1.0)

## Strict one-shot discovery guard. The stable id is authoritative; the display
## name is also recorded so the old two-argument signal cannot re-fire a banner
## for a name already announced by another volume.
func _register_discovery(display_name: String, discovery_id: String) -> void:
	if display_name.is_empty():
		return
	var id := discovery_id if not discovery_id.is_empty() else display_name
	if _discovery_ids.has(id) or _announced_names.has(display_name):
		return
	if not GameState.discover_landmark(display_name, id):
		# Another id already announced this display name (e.g. a second bison
		# herd). Record it so neither the id nor the name can fire again.
		_discovery_ids[id] = display_name
		_announced_names[display_name] = true
		return
	_discovery_ids[id] = display_name
	_announced_names[display_name] = true
	_update_counter()
	_show_discovery_banner(display_name)

func _on_landmark_discovered(display_name: String, _world_position: Vector3) -> void:
	_register_discovery(display_name, display_name)

func _on_landmark_discovery_id(
	discovery_id: String, display_name: String, _world_position: Vector3
) -> void:
	_register_discovery(display_name, discovery_id)

func _show_discovery_banner(display_name: String) -> void:
	# A discovery replaces any lingering arrival/status toast immediately.
	_hide_toast()
	discovery_label.text = "Discovered: %s" % display_name
	_discovery_remaining = DISCOVERY_HOLD_SEC
	discovery_label.modulate.a = 1.0

func _on_postcard_unlocked(landmark_name: String, _fact: String) -> void:
	_show_banner("Golden Hour postcard: %s" % landmark_name)

func _on_rare_collectible_collected(display_name: String, count: int) -> void:
	_show_toast("Rare find: %s  (%d / %d)" % [display_name, count, GameState.RARE_COLLECTIBLE_TOTAL])
	_update_counter()

## Reuses the discovery banner so postcards never hide an arrival toast.
func _show_banner(message: String) -> void:
	_hide_toast()
	discovery_label.text = message
	_discovery_remaining = DISCOVERY_HOLD_SEC
	discovery_label.modulate.a = 1.0

## Gives both top-centre banners a soft dark pill and a blurred shadow so the pale
## text keeps its contrast against the sunset glare.
func _style_banners() -> void:
	_apply_banner_text_style(toast_label)
	_apply_banner_text_style(discovery_label)
	_toast_pill = _create_banner_pill(toast_label)
	_discovery_pill = _create_banner_pill(discovery_label)

func _apply_banner_text_style(label: Label) -> void:
	label.add_theme_color_override("font_shadow_color", BANNER_SHADOW_COLOR)
	label.add_theme_constant_override("shadow_offset_x", BANNER_SHADOW_OFFSET.x)
	label.add_theme_constant_override("shadow_offset_y", BANNER_SHADOW_OFFSET.y)
	label.add_theme_constant_override("shadow_outline_size", BANNER_SHADOW_SOFTNESS)

func _create_banner_pill(label: Label) -> Panel:
	var pill := Panel.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = BANNER_PILL_COLOR
	style.border_color = BANNER_PILL_BORDER_COLOR
	style.set_border_width_all(BANNER_PILL_BORDER_WIDTH)
	style.set_corner_radius_all(BANNER_PILL_CORNER_RADIUS)
	style.anti_aliasing = true
	pill.add_theme_stylebox_override("panel", style)

	# Inserted at the label's own index so the pill draws underneath the text.
	var parent := label.get_parent()
	parent.add_child(pill)
	parent.move_child(pill, label.get_index())
	return pill

## Fits the pill to the banner text and fades it in step with the label.
func _update_banner_pill(pill: Panel, label: Label) -> void:
	if pill == null or label == null:
		return
	var alpha := label.modulate.a
	pill.visible = alpha > 0.0 and label.text != "" and label.is_visible_in_tree()
	if not pill.visible:
		return
	pill.modulate.a = alpha
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var text_size := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	# The pill hugs the text and may sit a pixel or two proud of the label band, so
	# glyph descenders always stay inside the backing shape.
	var pill_size := Vector2(
		minf(text_size.x + BANNER_PILL_PAD_X * 2.0, label.size.x),
		text_size.y + BANNER_PILL_PAD_Y * 2.0,
	)
	pill.size = pill_size
	pill.position = label.position + (label.size - pill_size) * 0.5

func _on_perch_prompt_changed(show_prompt: bool, text: String) -> void:
	if _perch_prompt_label == null:
		return
	_perch_prompt_label.visible = show_prompt
	_perch_prompt_label.text = text
	_perch_prompt_label.modulate.a = 1.0 if show_prompt else 0.0

func _on_took_off() -> void:
	_show_toast("Took off", true)

func _on_landed() -> void:
	_show_toast("Landed", true)
	GameState.reset_thermal_chain()

func _on_perched(perch_name: String) -> void:
	_show_toast("Perched: %s" % perch_name)
	GameState.reset_thermal_chain()

func _on_flapped() -> void:
	GameState.reset_thermal_chain()

func _on_flock_joined(count: int) -> void:
	_show_toast("Joined the flock! (%d / 6)" % [count])

func _on_catch_the_draft_completed() -> void:
	if not GameState.catch_the_draft_complete:
		return
	_show_toast("Bonus Complete: Catch the Draft!")

func _update_flock() -> void:
	if _flock_label == null:
		return
	_flock_label.text = "%d / %d" % [GameState.flock_count, _flock_pip_total]
	var active := clampi(GameState.flock_count, 0, _flock_pip_total)
	for index in _flock_pips.size():
		var pip := _flock_pips[index]
		var style := _flock_pip_styles[index] if index < _flock_pip_styles.size() else null
		if pip == null or style == null:
			continue
		style.bg_color = COZY_AMBER if index < active else COZY_PIP_INACTIVE

func _on_forage_collected(display_name: String, count: int) -> void:
	_show_toast("Foraged %s! +5 Max Stamina" % display_name)
	_update_forage()

func _on_stamina_course_completed(_course_id: String, display_name: String, bonus: float) -> void:
	_show_toast("%s cleared! +%d Max Stamina" % [display_name, int(bonus)])

func _update_forage() -> void:
	if _forage_label == null:
		return
	_forage_label.text = "%d / %d" % [GameState.stop_forage, GameState.FORAGE_TOTAL]
	if _forage_bar != null:
		var total := maxf(float(GameState.FORAGE_TOTAL), 1.0)
		_forage_bar.value = float(GameState.stop_forage) / total * 100.0

func _on_stop_advanced(stop_name: String, _stop_index: int) -> void:
	_show_toast("Arrived at %s" % stop_name)
	GameState.refill_stamina_to_max()

func _on_migration_completed() -> void:
	if _transitioning:
		return
	_transitioning = true
	# The final arrival banner is still on screen; do not clobber it.
	if _toast_remaining <= 0.0:
		_show_toast("Migration complete")
	complete_timer.start(COMPLETE_DELAY_SEC)

func _on_complete_timer_timeout() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MIGRATION_COMPLETE_SCENE_PATH)

func _stamina_text() -> String:
	if _player == null:
		return "--"
	var stamina := int(round(float(_player.get("stamina"))))
	var max_stamina := int(round(float(_player.get("max_stamina"))))
	if max_stamina <= 0:
		return "%d" % stamina
	return "%d / %d" % [stamina, max_stamina]

func _update_compass() -> void:
	if _player == null or _compass_scroll == null:
		return
	var yaw_deg := fposmod(rad_to_deg(_player.global_rotation.y), 360.0)
	# Each 45-degree step moves one label (COMPASS_STEP px), so a full turn
	# scrolls exactly one 320 px cycle. Keep the heading label centred; the
	# offset wraps by whole cycles at 360 degrees so the loop is seamless.
	var heading_step := yaw_deg / 45.0 * COMPASS_STEP
	_compass_scroll.offset_left = COMPASS_CENTER - heading_step

func _update_counter() -> void:
	if _counter_label == null:
		return
	_counter_label.text = "DISCOVERIES %d / %d    RARE %d / %d" % [
		GameState.stop_discoveries,
		discovery_total,
		GameState.rare_collectibles_count,
		GameState.RARE_COLLECTIBLE_TOTAL,
	]

## Builds the compact cozy panel and every HUD element the raw labels used to
## represent. The three scene-authored banner labels are moved under the root so
## postcard mode can hide them (and their pills) with a single visible toggle.
func _create_hud_extras() -> void:
	_create_cozy_hud()

	# Scrolling strip with three copies of the eight-direction cycle. The cycle
	# sits at -320, 0 and 320 px so the strip stays covered while it wraps.
	_compass_viewport = Control.new()
	_compass_viewport.name = "CompassViewport"
	_compass_viewport.clip_contents = true
	_compass_viewport.anchor_left = 0.5
	_compass_viewport.anchor_right = 0.5
	_compass_viewport.anchor_top = 0.0
	_compass_viewport.offset_left = -160.0
	_compass_viewport.offset_right = 160.0
	_compass_viewport.offset_top = 8.0
	_compass_viewport.offset_bottom = 36.0
	_hud_root.add_child(_compass_viewport)

	_compass_scroll = Control.new()
	_compass_scroll.name = "CompassScroll"
	_compass_scroll.clip_contents = false
	_compass_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass_scroll.offset_left = 0.0
	_compass_scroll.offset_top = 0.0
	_compass_scroll.offset_right = COMPASS_CYCLE * COMPASS_REPEATS
	_compass_scroll.offset_bottom = 28.0
	_compass_viewport.add_child(_compass_scroll)

	var directions := [
		{"text": "N", "index": 0, "cardinal": true},
		{"text": "NE", "index": 1, "cardinal": false},
		{"text": "E", "index": 2, "cardinal": true},
		{"text": "SE", "index": 3, "cardinal": false},
		{"text": "S", "index": 4, "cardinal": true},
		{"text": "SW", "index": 5, "cardinal": false},
		{"text": "W", "index": 6, "cardinal": true},
		{"text": "NW", "index": 7, "cardinal": false},
	]
	for repeat in range(COMPASS_REPEATS):
		var base := float(repeat - 1) * COMPASS_CYCLE
		for direction in directions:
			var cardinal: bool = direction["cardinal"]
			var centre: float = base + float(direction["index"]) * COMPASS_STEP

			var label := Label.new()
			label.text = direction["text"]
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.add_theme_font_size_override(
				"font_size", (COMPASS_LABEL_CARDINAL if cardinal else COMPASS_LABEL_INTERCARDINAL)
			)
			var label_color := Color(0.95, 1.0, 0.95, 1.0) if cardinal else Color(0.72, 0.84, 0.82, 0.62)
			label.add_theme_color_override("font_color", label_color)
			label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
			label.add_theme_constant_override("outline_size", 4)
			label.offset_left = centre - COMPASS_STEP * 0.5
			label.offset_right = centre + COMPASS_STEP * 0.5
			label.offset_top = 0.0
			label.offset_bottom = 28.0
			_compass_scroll.add_child(label)

			# Subtle tick in the cell boundary between this label and the next.
			var tick := ColorRect.new()
			tick.color = Color(1.0, 1.0, 1.0, 0.32)
			tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var tick_x: float = base + (float(direction["index"]) + 0.5) * COMPASS_STEP
			tick.offset_left = tick_x - 1.0
			tick.offset_right = tick_x + 1.0
			tick.offset_top = 9.0
			tick.offset_bottom = 19.0
			_compass_scroll.add_child(tick)

	var caret := Label.new()
	caret.text = "▼"
	caret.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caret.anchor_left = 0.5
	caret.anchor_right = 0.5
	caret.offset_left = -8.0
	caret.offset_right = 8.0
	caret.offset_top = 16.0
	caret.offset_bottom = 40.0
	_hud_root.add_child(caret)

	# Contextual perch prompt, shown by BirdPlayer when an elevated perch is near.
	_perch_prompt_label = Label.new()
	_perch_prompt_label.name = "PerchPrompt"
	_perch_prompt_label.text = ""
	_perch_prompt_label.visible = false
	_perch_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_perch_prompt_label.anchor_left = 0.5
	_perch_prompt_label.anchor_right = 0.5
	_perch_prompt_label.anchor_top = 1.0
	_perch_prompt_label.anchor_bottom = 1.0
	_perch_prompt_label.offset_left = -260.0
	_perch_prompt_label.offset_right = 260.0
	_perch_prompt_label.offset_top = -118.0
	_perch_prompt_label.offset_bottom = -78.0
	_perch_prompt_label.add_theme_font_size_override("font_size", 22)
	_perch_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72, 1.0))
	_perch_prompt_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	_perch_prompt_label.add_theme_constant_override("outline_size", 8)
	_hud_root.add_child(_perch_prompt_label)

	# Quiet reminder that the journal is always a keypress away.
	var journal_hint := Label.new()
	journal_hint.text = "J — Journal"
	journal_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	journal_hint.anchor_left = 1.0
	journal_hint.anchor_right = 1.0
	journal_hint.anchor_top = 1.0
	journal_hint.anchor_bottom = 1.0
	journal_hint.offset_left = -180.0
	journal_hint.offset_right = -16.0
	journal_hint.offset_top = -40.0
	journal_hint.offset_bottom = -8.0
	journal_hint.add_theme_font_size_override("font_size", 16)
	journal_hint.add_theme_color_override("font_color", Color(0.9, 0.92, 0.88, 0.85))
	journal_hint.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	journal_hint.add_theme_constant_override("outline_size", 6)
	_hud_root.add_child(journal_hint)

func _create_cozy_hud() -> void:
	_hud_root = Control.new()
	_hud_root.name = "CozyHudRoot"
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# The three scene-authored banner labels stay under the HUD so their node

	var panel := Panel.new()
	panel.name = "CozyPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.0
	panel.anchor_top = 1.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 20.0
	panel.offset_top = -200.0
	panel.offset_right = 372.0
	panel.offset_bottom = -20.0
	panel.add_theme_stylebox_override("panel", _make_panel_style(COZY_PANEL_BG, COZY_PANEL_BORDER, 14))
	_hud_root.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	margin.add_child(box)

	# The old raw telemetry stack is replaced by a compact two-line cozy header.
	if is_instance_valid(info_label):
		info_label.position = Vector2(20, 16)
		info_label.size = Vector2(360, 52)
		info_label.custom_minimum_size = Vector2.ZERO
		info_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		info_label.add_theme_font_size_override("font_size", COZY_FONT_SIZE)
		info_label.add_theme_color_override("font_color", COZY_TEXT)
		info_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.75))
		info_label.add_theme_constant_override("outline_size", 4)

	var stamina_caption := _add_caption_row(box, "STAMINA", "0%")
	_stamina_value_label = stamina_caption
	_stamina_bar = _make_bar(COZY_AMBER)
	_stamina_bar.custom_minimum_size = Vector2(0, COZY_BAR_HEIGHT)
	_stamina_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_stamina_bar)

	var forage_caption := _add_caption_row(box, "FORAGE", "0 / %d" % GameState.FORAGE_TOTAL)
	_forage_value_label = forage_caption
	_forage_label = _forage_value_label
	_forage_bar = _make_bar(COZY_SAGE)
	_forage_bar.custom_minimum_size = Vector2(0, COZY_BAR_HEIGHT)
	_forage_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_forage_bar)

	# Flock: pips make the count readable at a glance; the number stays small.
	var flock_row := HBoxContainer.new()
	flock_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flock_row.add_theme_constant_override("separation", 6)
	box.add_child(flock_row)
	var flock_caption := Label.new()
	flock_caption.text = "FLOCK"
	flock_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flock_caption.add_theme_font_size_override("font_size", COZY_SMALL_FONT_SIZE)
	flock_caption.add_theme_color_override("font_color", COZY_TEXT_DIM)
	flock_row.add_child(flock_caption)
	_flock_pips.clear()
	_flock_pip_styles.clear()
	for index in _flock_pip_total:
		var style := StyleBoxFlat.new()
		style.bg_color = COZY_PIP_INACTIVE
		style.set_corner_radius_all(5)
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(9, 9)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.add_theme_stylebox_override("panel", style)
		_flock_pips.append(pip)
		_flock_pip_styles.append(style)
		flock_row.add_child(pip)
	_flock_label = Label.new()
	_flock_label.text = "0 / %d" % _flock_pip_total
	_flock_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_flock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_flock_label.add_theme_font_size_override("font_size", COZY_SMALL_FONT_SIZE)
	_flock_label.add_theme_color_override("font_color", COZY_TEXT)
	flock_row.add_child(_flock_label)

	_counter_label = Label.new()
	_counter_label.text = "DISCOVERIES 0 / %d    RARE 0 / %d" % [
		discovery_total,
		GameState.RARE_COLLECTIBLE_TOTAL,
	]
	_counter_label.add_theme_font_size_override("font_size", COZY_SMALL_FONT_SIZE)
	_counter_label.add_theme_color_override("font_color", COZY_TEXT_DIM)
	box.add_child(_counter_label)

	var divider := ColorRect.new()
	divider.color = Color(1.0, 0.9, 0.7, 0.1)
	divider.custom_minimum_size = Vector2(0, 1)
	divider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(divider)

func _add_caption_row(box: VBoxContainer, caption: String, value: String) -> Label:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var caption_label := Label.new()
	caption_label.text = caption
	caption_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption_label.add_theme_font_size_override("font_size", COZY_SMALL_FONT_SIZE)
	caption_label.add_theme_color_override("font_color", COZY_TEXT_DIM)
	row.add_child(caption_label)
	var value_label := Label.new()
	value_label.text = value
	value_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_size_override("font_size", COZY_SMALL_FONT_SIZE)
	value_label.add_theme_color_override("font_color", COZY_TEXT)
	row.add_child(value_label)
	return value_label

func _make_panel_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	return style

func _make_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 0.0
	var background := StyleBoxFlat.new()
	background.bg_color = COZY_TRACK
	background.set_corner_radius_all(5)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func _make_pip(active: bool) -> Panel:
	var pip := Panel.new()
	pip.custom_minimum_size = Vector2(9, 9)
	pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = COZY_AMBER if active else COZY_PIP_INACTIVE
	style.set_corner_radius_all(5)
	pip.add_theme_stylebox_override("panel", style)
	return pip

## Golden Hour postcard mode: hide every HUD element for the cinematic and
## restore the previous visibility when it ends.
func _on_postcard_mode_changed(active: bool) -> void:
	_apply_postcard_mode(active)

func _apply_postcard_mode(active: bool) -> void:
	_postcard_mode = active
	if active:
		# Don't let a banner that was up before the shot reappear when the shot
		# ends; the cinematic is the focus and the postcard is in the journal.
		_hide_toast()
		discovery_label.text = ""
		discovery_label.modulate.a = 0.0
		_discovery_remaining = 0.0
	if _hud_root != null:
		_hud_root.visible = not active
	# The banner labels are separate children of the CanvasLayer; hide them too so
	# a HUD built without the root cannot leave a banner floating in postcard mode.
	for label in [info_label, toast_label, discovery_label]:
		if is_instance_valid(label):
			label.visible = not active

## Public hook for tests/external controllers: enter or leave postcard mode.
func set_postcard_mode(active: bool) -> void:
	GameState.set_postcard_mode(active)

func is_postcard_mode() -> bool:
	return _postcard_mode