extends CanvasLayer

## Standalone pause overlay: Escape (ui_cancel) freezes the tree and shows
## Resume, Return to Bird Select and Quit; Escape again resumes.
##
## Add scenes/ui/pause_menu.tscn as a child of any scene to get a pause menu —
## it needs no wiring and no other file to change.

const BIRD_SELECT_SCENE_PATH: String = "res://scenes/ui/bird_select.tscn"
## The journal is optional; the pause menu only wires to it when a scene has one.
const JOURNAL_GROUP: String = "migration_journal"
## Group the journal looks up so the two overlays never stack.
const PAUSE_MENU_GROUP: String = "pause_menu"
const WISHLIST_URL: String = "https://store.steampowered.com/"

@onready var _menu: Control = $Menu
@onready var _resume_button: Button = $Menu/Center/Frame/Margin/VBox/ResumeButton
@onready var _settings_button: Button = $Menu/Center/Frame/Margin/VBox/SettingsButton
@onready var _wishlist_button: Button = $Menu/Center/Frame/Margin/VBox/WishlistButton
@onready var _journal_button: Button = $Menu/Center/Frame/Margin/VBox/JournalButton
@onready var _bird_select_button: Button = $Menu/Center/Frame/Margin/VBox/BirdSelectButton
@onready var _quit_button: Button = $Menu/Center/Frame/Margin/VBox/QuitButton
@onready var _settings_panel: SettingsPanel = $SettingsPanel

func _ready() -> void:
	# Input and buttons must keep answering while the rest of the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(PAUSE_MENU_GROUP)
	_resume_button.pressed.connect(close)
	_settings_button.pressed.connect(_on_settings_pressed)
	_wishlist_button.pressed.connect(_on_wishlist_pressed)
	_journal_button.pressed.connect(_on_journal_pressed)
	_bird_select_button.pressed.connect(_on_bird_select_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _settings_panel.visible:
		_settings_panel.close()
		_settings_button.grab_focus()
		get_viewport().set_input_as_handled()
		return
	# The journal owns Escape while it is open, so it can close itself first.
	if _journal_is_open():
		return
	toggle()
	get_viewport().set_input_as_handled()

## Shows the overlay and pauses the tree.
func open() -> void:
	_menu.visible = true
	_settings_panel.visible = false
	get_tree().paused = true
	_resume_button.grab_focus()

func _on_settings_pressed() -> void:
	_menu.visible = false
	_settings_panel.open()
	if not _settings_panel.closed.is_connected(_on_settings_closed):
		_settings_panel.closed.connect(_on_settings_closed)

func _on_settings_closed() -> void:
	_menu.visible = true
	_settings_button.grab_focus()

func _on_wishlist_pressed() -> void:
	var steam := get_node_or_null("/root/SteamService")
	if steam != null and steam.has_method("open_wishlist"):
		steam.call("open_wishlist")
	else:
		OS.shell_open(WISHLIST_URL)

## Hides the overlay and resumes the tree.
func close() -> void:
	_menu.visible = false
	get_tree().paused = false

## Opens the overlay if it is closed, closes it otherwise.
func toggle() -> void:
	if _menu.visible:
		close()
	else:
		open()

func is_open() -> bool:
	return _menu.visible

## Hands the screen to the journal; it pauses the tree itself, so the pause
## overlay steps aside instead of stacking two full-screen panels.
func _on_journal_pressed() -> void:
	var journal := get_tree().get_first_node_in_group(JOURNAL_GROUP)
	if journal == null:
		return
	close()
	journal.open()

func _journal_is_open() -> bool:
	var journal := get_tree().get_first_node_in_group(JOURNAL_GROUP)
	return journal != null and journal.has_method("is_open") and journal.is_open()

func _on_bird_select_pressed() -> void:
	# Unpause first, otherwise the scene we load starts out frozen.
	get_tree().paused = false
	get_tree().change_scene_to_file(BIRD_SELECT_SCENE_PATH)

func _on_quit_pressed() -> void:
	get_tree().quit()
