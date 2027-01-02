extends CanvasLayer

## Wood Buffalo Field Guide — a cozy, non-combat discovery journal.
##
## Open with J (or Tab), gamepad Y, or the on-screen Close button. Q / E or
## LB / RB switch between the Landmarks and Wildlife tabs; Esc / gamepad B
## closes. The guide pauses the world while it is open, just like the migration
## journal.
##
## Entries are plain FieldGuideEntry resources. Discovery is read-only from
## GameState.discovered_landmarks (and any optional wildlife sighting list), so
## cards unlock automatically as the player flies near landmarks and bison herds.
## A WoodBuffaloVista.landmark_discovered signal is also watched when one exists.

const TOGGLE_ACTION: String = "toggle_field_guide"
const TAB_NEXT_ACTION: String = "field_guide_tab_next"
const TAB_PREV_ACTION: String = "field_guide_tab_prev"

const ENTRY_PATHS: Array[String] = [
	"res://data/field_guide/salt_plains.tres",
	"res://data/field_guide/karst_sinkhole.tres",
	"res://data/field_guide/beaver_dam.tres",
	"res://data/field_guide/boreal_overlook.tres",
	"res://data/field_guide/whooping_crane.tres",
	"res://data/field_guide/sandhill_crane.tres",
	"res://data/field_guide/wood_bison.tres",
	"res://data/field_guide/boreal_deer.tres",
]

## Optional GameState fields some builds use for wildlife sightings. The guide
## also accepts wildlife names inside discovered_landmarks, so no new state is
## required for the bundled entries.
const WILDLIGHT_PROPERTIES: Array[String] = [
	"wildlife_sightings",
	"sightings",
	"discovered_wildlife",
	"wildlife_discovered",
	"observed_wildlife",
]

const INK: Color = Color(0.14, 0.16, 0.13, 1.0)
const MUTED_INK: Color = Color(0.42, 0.36, 0.25, 1.0)
const SOFT_INK: Color = Color(0.55, 0.49, 0.37, 1.0)
const CREAM: Color = Color(0.98, 0.95, 0.87, 1.0)
const ACCENT: Color = Color(0.52, 0.38, 0.20, 1.0)
const DISCOVERED_BG: Color = Color(0.95, 0.91, 0.80, 1.0)
const LOCKED_BG: Color = Color(0.09, 0.12, 0.12, 0.97)
const LOCKED_TEXT: Color = Color(0.68, 0.71, 0.67, 0.92)
const LOCKED_MUTED: Color = Color(0.55, 0.62, 0.58, 0.9)
const DISCOVERED_TEXT: Color = Color(0.20, 0.34, 0.22, 1.0)
const FOCUS_GOLD: Color = Color(0.98, 0.84, 0.48, 1.0)

@onready var _menu: Control = $Menu
@onready var _dim: ColorRect = $Menu/Dim
@onready var _frame: PanelContainer = $Menu/Center/Frame
@onready var _counter_label: Label = $Menu/Center/Frame/Margin/VBox/HeaderRow/Counter
@onready var _landmarks_tab: Button = $Menu/Center/Frame/Margin/VBox/TabsRow/LandmarksTab
@onready var _wildlife_tab: Button = $Menu/Center/Frame/Margin/VBox/TabsRow/WildlifeTab
@onready var _cards_grid: VBoxContainer = $Menu/Center/Frame/Margin/VBox/CardsGrid
@onready var _hint_label: Label = $Menu/Center/Frame/Margin/VBox/FooterRow/Hint
@onready var _close_button: Button = $Menu/Center/Frame/Margin/VBox/FooterRow/CloseButton

## All seeded entries in display order: four landmarks, then four wildlife.
var entries: Array[FieldGuideEntry] = []

var _cards: Array[Card] = []
var _rows: Array[HBoxContainer] = []
var _discovered: Dictionary = {}
var _tab: int = 0
var _vista_connected: bool = false
var _vista: Node = null


class Card:
	var entry: FieldGuideEntry
	var panel: PanelContainer
	var title_label: Label
	var subtitle_label: Label
	var body_label: Label
	var status_label: Label
	var icon_rect: TextureRect = null
	var icon_panel: PanelContainer = null
	var icon_placeholder: Label = null
	var hovered: bool = false


func _ready() -> void:
	# Input must answer while the world is paused behind the guide.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("field_guide")
	_ensure_input_actions()
	_load_entries()
	_build_cards()
	_set_tab(_tab)
	_close_button.pressed.connect(close)
	_landmarks_tab.pressed.connect(func() -> void: _set_tab(0))
	_wildlife_tab.pressed.connect(func() -> void: _set_tab(1))
	_dim.gui_input.connect(_on_dim_gui_input)
	_bind_live_discoveries()
	_hint_label.text = "J / Tab close    Q / E switch tab    Esc closes    Up/Down or W/S move focus"
	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_layout)
	_update_layout()
	_refresh()


func _load_entries() -> void:
	for path in ENTRY_PATHS:
		var resource := load(path)
		if resource is FieldGuideEntry:
			entries.append(resource)
		else:
			push_warning("FieldGuide: could not load entry %s" % path)


func _build_cards() -> void:
	var landmarks: Array[FieldGuideEntry] = []
	var wildlife: Array[FieldGuideEntry] = []
	for entry in entries:
		if entry.is_landmark():
			landmarks.append(entry)
		else:
			wildlife.append(entry)

	# Two rows per tab, two cards per row. HBox rows guarantee two equal columns
	# at 1280x800 even when a card's intrinsic minimum width is small.
	var layouts: Array = [landmarks, wildlife]
	for tab_index in layouts.size():
		var tab_entries: Array[FieldGuideEntry] = layouts[tab_index]
		for row_index in range(0, tab_entries.size(), 2):
			var row := HBoxContainer.new()
			row.name = "Row_%d_%d" % [tab_index, row_index / 2]
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_constant_override("separation", 16)
			row.add_to_group("field_guide_row")
			_rows.append(row)
			for offset in range(2):
				var index := row_index + offset
				if index >= tab_entries.size():
					continue
				var card := _make_card(tab_entries[index])
				_cards.append(card)
				row.add_child(card.panel)
			_cards_grid.add_child(row)


func _make_card(entry: FieldGuideEntry) -> Card:
	var card := Card.new()
	card.entry = entry

	var panel := PanelContainer.new()
	panel.name = "Card_%s" % entry.id
	panel.focus_mode = Control.FOCUS_ALL
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_to_group("field_guide_card")
	card.panel = panel

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	card.icon_placeholder = _make_icon_placeholder()
	if entry.icon != null:
		var texture := TextureRect.new()
		texture.texture = entry.icon
		texture.custom_minimum_size = Vector2(40, 40)
		texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.icon_rect = texture
		header.add_child(texture)
	else:
		card.icon_panel = _wrap_icon_placeholder(card.icon_placeholder)
		header.add_child(card.icon_panel)

	card.status_label = _make_label("", 11, MUTED_INK, false)
	card.status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(card.status_label)

	card.title_label = _make_label("", 20, INK, true)
	card.subtitle_label = _make_label("", 13, SOFT_INK, true)
	card.body_label = _make_label("", 15, INK, true)
	vbox.add_child(card.title_label)
	vbox.add_child(card.subtitle_label)
	vbox.add_child(card.body_label)

	panel.focus_entered.connect(_on_card_focus_entered.bind(card))
	panel.focus_exited.connect(_on_card_focus_exited.bind(card))
	panel.mouse_entered.connect(_on_card_mouse_entered.bind(card))
	panel.mouse_exited.connect(_on_card_mouse_exited.bind(card))
	panel.gui_input.connect(_on_card_gui_input.bind(card))
	return card


func _wrap_icon_placeholder(placeholder: Label) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(44, 44)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", _icon_style(false))
	placeholder.add_theme_font_size_override("font_size", 20)
	panel.add_child(placeholder)
	return panel


func _make_icon_placeholder() -> Label:
	var label := Label.new()
	label.text = "?"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", LOCKED_TEXT)
	return label


func _make_label(text: String, font_size: int, color: Color, wrap: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return label


func _ensure_input_actions() -> void:
	_ensure_action(TOGGLE_ACTION, [KEY_J, KEY_TAB], [JOY_BUTTON_Y])
	_ensure_action(TAB_NEXT_ACTION, [KEY_E], [JOY_BUTTON_RIGHT_SHOULDER])
	_ensure_action(TAB_PREV_ACTION, [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER])


func _ensure_action(action_name: String, keys: Array, buttons: Array) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action_name, event)
	for button in buttons:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		InputMap.action_add_event(action_name, event)


func _input(event: InputEvent) -> void:
	if _menu.visible:
		if event.is_action_pressed("ui_cancel"):
			close()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(TAB_PREV_ACTION):
			_cycle_tab(-1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(TAB_NEXT_ACTION):
			_cycle_tab(1)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(TOGGLE_ACTION):
			var key := event as InputEventKey
			# Tab belongs to focus navigation inside the guide; J and gamepad Y
			# still toggle it.
			if key != null and _is_tab_key(key):
				return
			toggle()
			get_viewport().set_input_as_handled()
			return
		if _handle_wasd(event):
			get_viewport().set_input_as_handled()
			return
		return

	if event.is_action_pressed(TOGGLE_ACTION):
		toggle()
		get_viewport().set_input_as_handled()


func _handle_wasd(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
	match code:
		KEY_W:
			_focus_relative(-2, false)
		KEY_S:
			_focus_relative(2, false)
		KEY_A:
			_focus_relative(-1, true)
		KEY_D:
			_focus_relative(1, true)
		_:
			return false
	return true


func _is_tab_key(key: InputEventKey) -> bool:
	var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
	return code == KEY_TAB


func _on_dim_gui_input(_event: InputEvent) -> void:
	if _menu.visible:
		close()


func _on_card_focus_entered(card: Card) -> void:
	_refresh_card_style(card)


func _on_card_focus_exited(card: Card) -> void:
	_refresh_card_style(card)


func _on_card_mouse_entered(card: Card) -> void:
	card.hovered = true
	_refresh_card_style(card)


func _on_card_mouse_exited(card: Card) -> void:
	card.hovered = false
	_refresh_card_style(card)


func _on_card_gui_input(event: InputEvent, card: Card) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card.panel.grab_focus()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _menu.visible:
		_refresh()


func _refresh() -> void:
	var discovered := _collect_discovered()
	if discovered == _discovered and not _cards.is_empty():
		return
	_discovered = discovered
	_apply_card_states()


func _collect_discovered() -> Dictionary:
	var found: Dictionary = {}
	if GameState == null:
		return found
	var properties := {}
	for info in GameState.get_property_list():
		properties[String(info.name)] = true

	_append_names(found, GameState.get("discovered_landmarks"))
	for property in WILDLIGHT_PROPERTIES:
		if not properties.has(property):
			continue
		var value: Variant = GameState.get(property)
		if value is Array:
			_append_names(found, value)
		elif value is Dictionary:
			for key in value:
				_append_names(found, [str(key), str(value[key])])
	return found


func _append_names(found: Dictionary, names: Variant) -> void:
	if not (names is Array):
		return
	for name in names:
		if name is String or name is StringName:
			found[_norm(String(name))] = true


func _entry_is_discovered(entry: FieldGuideEntry, discovered: Dictionary) -> bool:
	for key in _entry_keys(entry):
		if discovered.has(key):
			return true
	return false


func _entry_keys(entry: FieldGuideEntry) -> Dictionary:
	var keys := {}
	var id := String(entry.id)
	_add_key(keys, id)
	_add_key(keys, id.replace("_", " ").replace("-", " "))
	_add_key(keys, entry.title)
	_add_key(keys, entry.title.replace("_", " "))

	match id:
		"beaver_dam":
			for alias in ["World's Largest Beaver Dam", "Worlds Largest Beaver Dam", "Beaver Dam", "World's Largest Dam"]:
				_add_key(keys, alias)
		"wood_bison":
			_add_plural_keys(keys, "Wood Bison")
		"whooping_crane":
			_add_plural_keys(keys, "Whooping Crane")
		"sandhill_crane":
			_add_plural_keys(keys, "Sandhill Crane")
		"boreal_deer":
			_add_plural_keys(keys, "Boreal Deer")

	# Generic herd/flock variants so "Wood Bison Herd" unlocks Wood Bison.
	for base in [entry.title, id.replace("_", " ")]:
		for suffix in [" herd", " herds", " flock", " flocks"]:
			_add_key(keys, base + suffix)
	return keys


func _add_plural_keys(keys: Dictionary, base: String) -> void:
	for suffix in ["", " herd", " herds", " flock", " flocks"]:
		_add_key(keys, base + suffix)


func _add_key(keys: Dictionary, value: String) -> void:
	keys[_norm(value)] = true


func _norm(value: String) -> String:
	var lowered := value.strip_edges().to_lower()
	lowered = lowered.replace("_", " ").replace("-", " ")
	lowered = lowered.replace("'", "").replace("’", "")
	var parts := lowered.split(" ", false)
	return " ".join(parts)


func _apply_card_states() -> void:
	for card in _cards:
		var discovered := _entry_is_discovered(card.entry, _discovered)
		var visible := _tab_matches(card.entry.category)
		card.panel.visible = visible
		card.status_label.text = "DISCOVERED" if discovered else "UNDISCOVERED"
		card.status_label.add_theme_color_override(
			"font_color", DISCOVERED_TEXT if discovered else LOCKED_MUTED
		)
		card.title_label.visible = discovered
		card.subtitle_label.visible = discovered
		card.body_label.visible = true
		if discovered:
			card.title_label.text = card.entry.title
			card.subtitle_label.text = card.entry.subtitle
			card.body_label.text = card.entry.description
			card.body_label.add_theme_color_override("font_color", INK)
		else:
			# Keep the title and subtitle private until discovery.
			card.title_label.text = ""
			card.subtitle_label.text = ""
			card.body_label.text = card.entry.hint
			card.body_label.add_theme_color_override("font_color", LOCKED_TEXT)
		if card.icon_rect != null:
			card.icon_rect.visible = discovered
		if card.icon_panel != null:
			card.icon_panel.visible = true
			card.icon_placeholder.text = "•" if discovered else "?"
			card.icon_placeholder.add_theme_color_override(
				"font_color", DISCOVERED_TEXT if discovered else LOCKED_TEXT
			)
			card.icon_panel.add_theme_stylebox_override("panel", _icon_style(discovered))
		_refresh_card_style(card)
	_update_counter()
	_update_focus_neighbors()


func _tab_matches(category: String) -> bool:
	if category == "Landmark":
		return _tab == 0
	return _tab == 1


func _update_counter() -> void:
	var category := "Landmarks" if _tab == 0 else "Wildlife"
	var total := 0
	var found := 0
	for card in _cards:
		if not _tab_matches(card.entry.category):
			continue
		total += 1
		if _entry_is_discovered(card.entry, _discovered):
			found += 1
	_counter_label.text = "%s   %d / %d Discovered" % [category, found, total]


func _update_focus_neighbors() -> void:
	var visible: Array[Card] = []
	for card in _cards:
		if card.panel.is_visible_in_tree():
			visible.append(card)
	for index in visible.size():
		var card := visible[index]
		card.panel.focus_neighbor_left = NodePath("")
		card.panel.focus_neighbor_right = NodePath("")
		card.panel.focus_neighbor_top = NodePath("")
		card.panel.focus_neighbor_bottom = NodePath("")
		if index % 2 == 1:
			card.panel.focus_neighbor_left = visible[index - 1].panel.get_path()
		if index % 2 == 0 and index + 1 < visible.size():
			card.panel.focus_neighbor_right = visible[index + 1].panel.get_path()
		if index >= 2:
			card.panel.focus_neighbor_top = visible[index - 2].panel.get_path()
		if index + 2 < visible.size():
			card.panel.focus_neighbor_bottom = visible[index + 2].panel.get_path()


func _refresh_card_style(card: Card) -> void:
	if card.panel == null:
		return
	var discovered := _entry_is_discovered(card.entry, _discovered)
	var focused: bool = card.panel.has_focus()
	var hovered: bool = card.hovered
	card.panel.add_theme_stylebox_override("panel", _card_style(discovered, focused, hovered))


func _card_style(discovered: bool, focused: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var background := DISCOVERED_BG if discovered else LOCKED_BG
	if focused:
		pass
	elif hovered:
		background = background.lightened(0.045) if discovered else background.lightened(0.10)
	if focused:
		background = DISCOVERED_BG if discovered else LOCKED_BG
	style.bg_color = background
	style.border_color = FOCUS_GOLD if focused else (
		Color(0.55, 0.44, 0.28, 0.85) if discovered else Color(0.50, 0.62, 0.58, 0.55)
	)
	style.set_border_width_all(3 if focused else 1)
	if focused:
		style.shadow_color = Color(0.98, 0.84, 0.48, 0.55)
		style.shadow_size = 8
		style.shadow_offset = Vector2.ZERO
	else:
		style.shadow_color = Color(0.02, 0.03, 0.03, 0.20)
		style.shadow_size = 4
		style.shadow_offset = Vector2(0, 2)
	style.set_corner_radius_all(10)
	style.anti_aliasing = true
	return style


func _icon_style(discovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.88, 0.84, 0.72, 1.0) if discovered else LOCKED_BG
	style.border_color = Color(0.55, 0.44, 0.28, 0.8) if discovered else Color(0.50, 0.62, 0.58, 0.6)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	return style


func _set_tab(index: int) -> void:
	_tab = posmod(index, 2)
	_style_tabs()
	for row in _rows:
		row.visible = _row_visible(row)
	_apply_card_states()
	_focus_first_card()


func _row_visible(row: HBoxContainer) -> bool:
	# Rows are named Row_<tab>_<index>; the tab half of the name is authoritative.
	var parts := row.name.split("_")
	if parts.size() >= 2 and parts[1].is_valid_int():
		return int(parts[1]) == _tab
	return true


func _style_tabs() -> void:
	_style_tab(_landmarks_tab, _tab == 0)
	_style_tab(_wildlife_tab, _tab == 1)


func _style_tab(tab: Button, active: bool) -> void:
	var background := Color(0.45, 0.33, 0.17, 0.96) if active else Color(0.90, 0.86, 0.75, 0.55)
	if active:
		background = Color(0.50, 0.37, 0.19, 0.98)
	tab.add_theme_stylebox_override("normal", _tab_style(background, active))
	tab.add_theme_stylebox_override("hover", _tab_style(background.lightened(0.05), active))
	tab.add_theme_stylebox_override("pressed", _tab_style(background.darkened(0.06), active))
	tab.add_theme_stylebox_override("focus", _tab_style(background, active))
	tab.add_theme_color_override("font_color", CREAM if active else INK)
	tab.add_theme_color_override("font_hover_color", CREAM if active else Color(0.24, 0.18, 0.10, 1.0))
	tab.add_theme_color_override("font_pressed_color", CREAM)
	tab.add_theme_color_override("font_focus_color", CREAM if active else INK)


func _tab_style(background: Color, active: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = FOCUS_GOLD if active else Color(0.55, 0.45, 0.29, 0.45)
	style.set_border_width_all(2 if active else 1)
	style.set_corner_radius_all(8)
	style.anti_aliasing = true
	return style


func _cycle_tab(delta: int) -> void:
	_set_tab(_tab + delta)


func _focus_first_card() -> void:
	for card in _cards:
		if card.panel.is_visible_in_tree():
			card.panel.grab_focus()
			return


func _focus_relative(step: int, horizontal: bool) -> void:
	var visible: Array[Card] = []
	for card in _cards:
		if card.panel.is_visible_in_tree():
			visible.append(card)
	if visible.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner() as PanelContainer
	var index := -1
	if focused != null:
		for i in visible.size():
			if visible[i].panel == focused:
				index = i
				break
	if index < 0:
		visible[0].panel.grab_focus()
		return
	var target := index + step
	if horizontal:
		if target < 0 or target >= visible.size():
			return
		if target % 2 != index % 2:
			return
	else:
		target = index + step * 2
		if target < 0 or target >= visible.size():
			return
	visible[target].panel.grab_focus()


func open() -> void:
	if _menu.visible:
		return
	_close_competing_overlays()
	_bind_live_discoveries()
	_refresh()
	_menu.visible = true
	get_tree().paused = true
	_set_tab(_tab)
	_focus_first_card()


func close() -> void:
	if not _menu.visible:
		return
	_menu.visible = false
	get_tree().paused = false


func toggle() -> void:
	if _menu.visible:
		close()
	else:
		open()


func is_open() -> bool:
	return _menu.visible


## Public refresh hook for external code/tests that mutate discovery directly.
func refresh() -> void:
	_refresh()


func _close_competing_overlays() -> void:
	for node in get_tree().get_nodes_in_group("pause_menu"):
		if node != self and node.has_method("close"):
			node.call("close")
	for node in get_tree().get_nodes_in_group("migration_journal"):
		if node != self and node.has_method("close"):
			node.call("close")


func _bind_live_discoveries() -> void:
	if _vista_connected:
		return
	_vista = null
	if get_tree() == null:
		return
	var candidate := get_tree().root.find_child("WoodBuffaloVista", true, false)
	if candidate == null:
		candidate = get_node_or_null("../WoodBuffaloVista")
	if candidate != null and candidate.has_signal("landmark_discovered"):
		_vista = candidate
		_vista_connected = true
		_vista.landmark_discovered.connect(_on_vista_discovery)


func _on_vista_discovery(_display_name: String, _world_position: Vector3) -> void:
	_refresh()


func _update_layout() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var size := viewport.get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var margin := 32.0
	var width := clampf(size.x - margin * 2.0, 960.0, 1360.0)
	var height := clampf(size.y - margin * 2.0, 640.0, 900.0)
	_frame.custom_minimum_size = Vector2(width, height)