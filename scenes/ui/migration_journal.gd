extends CanvasLayer

## Cozy migration journal overlay.
##
## A quiet, cream-paper screen that lists what the bird has found around the Wood
## Buffalo stopover: the landmarks it has flown past, the Golden Hour postcards it
## unlocked by resting on a viewpoint, and the rare feathers and pebbles it picked
## up (X / 5). J toggles it, Esc closes it, and the pause menu can open it too.
##
## Everything is read straight from GameState, so the journal needs no wiring: add
## scenes/ui/migration_journal.tscn as a child of any scene to get it.

const JOURNAL_GROUP: String = "migration_journal"
## The pause overlay closes when the journal takes the screen, so two full-screen
## panels never stack.
const PAUSE_MENU_GROUP: String = "pause_menu"

@onready var _menu: Control = $Menu
@onready var _landmarks_value: RichTextLabel = $Menu/Center/Frame/Margin/VBox/Scroll/Content/LandmarksValue
@onready var _postcards_value: RichTextLabel = $Menu/Center/Frame/Margin/VBox/Scroll/Content/PostcardsValue
@onready var _collectibles_header: Label = $Menu/Center/Frame/Margin/VBox/Scroll/Content/CollectiblesHeader
@onready var _collectibles_value: RichTextLabel = $Menu/Center/Frame/Margin/VBox/Scroll/Content/CollectiblesValue
@onready var _close_button: Button = $Menu/Center/Frame/Margin/VBox/CloseButton

func _ready() -> void:
	# The journal has to answer J and Esc while the rest of the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(JOURNAL_GROUP)
	_menu.visible = false
	_close_button.pressed.connect(close)
	GameState.postcard_unlocked.connect(_on_postcard_unlocked)
	GameState.rare_collectible_collected.connect(_on_rare_collectible_collected)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("journal"):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if _menu.visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

## Shows the journal and pauses the world behind it.
func open() -> void:
	_refresh()
	for node in get_tree().get_nodes_in_group(PAUSE_MENU_GROUP):
		if node.has_method("close"):
			node.close()
	_menu.visible = true
	get_tree().paused = true
	_close_button.grab_focus()

## Hides the journal and resumes the world.
func close() -> void:
	_menu.visible = false
	get_tree().paused = false

func toggle() -> void:
	if _menu.visible:
		close()
	else:
		open()

func is_open() -> bool:
	return _menu.visible

func _on_postcard_unlocked(_landmark_name: String, _fact: String) -> void:
	if _menu.visible:
		_refresh()

func _on_rare_collectible_collected(_display_name: String, _count: int) -> void:
	if _menu.visible:
		_refresh()

func _refresh() -> void:
	_landmarks_value.text = _landmark_lines()
	_postcards_value.text = _postcard_lines()
	_collectibles_header.text = "Rare collectibles   %d / %d" % [
		GameState.rare_collectibles_count, GameState.RARE_COLLECTIBLE_TOTAL,
	]
	_collectibles_value.text = _collectible_lines()

func _landmark_lines() -> String:
	if GameState.discovered_landmarks.is_empty():
		return "Nothing yet — fly close to a landmark to note it down."
	var lines := PackedStringArray()
	for landmark in GameState.discovered_landmarks:
		lines.append("· %s" % landmark)
	return "\n".join(lines)

func _postcard_lines() -> String:
	var names := GameState.get_postcard_names()
	if names.is_empty():
		return "Rest on a Golden Hour viewpoint to unlock a postcard."
	var lines := PackedStringArray()
	for landmark_name in names:
		lines.append("· %s — %s" % [landmark_name, GameState.get_postcard_fact(landmark_name)])
	return "\n".join(lines)

func _collectible_lines() -> String:
	if GameState.rare_collectibles.is_empty():
		return "No rare finds yet — five feathers and pebbles are tucked around the park."
	var lines := PackedStringArray()
	for display_name in GameState.rare_collectibles:
		lines.append("· %s" % display_name)
	if GameState.is_rare_collection_complete():
		lines.append("All five found. A golden hour well spent.")
	return "\n".join(lines)
