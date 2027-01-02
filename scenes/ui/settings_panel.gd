extends Control
class_name SettingsPanel

signal closed

@onready var _master: HSlider = $VBox/AudioMaster
@onready var _ambience: HSlider = $VBox/AudioAmbience
@onready var _sfx: HSlider = $VBox/AudioSFX
@onready var _music: HSlider = $VBox/AudioMusic
@onready var _msaa: OptionButton = $VBox/Msaa
@onready var _fullscreen: CheckBox = $VBox/Fullscreen
@onready var _vsync: CheckBox = $VBox/VSync
@onready var _sens: HSlider = $VBox/Sensitivity
@onready var _invert: CheckBox = $VBox/InvertPitch
@onready var _back: Button = $VBox/Back

var _manager: SettingsManager

func _ready() -> void:
	_manager = SettingsManager.new()
	add_child(_manager)
	# populate
	_master.value = _manager.audio_master
	_ambience.value = _manager.audio_ambience
	_sfx.value = _manager.audio_sfx
	_music.value = _manager.audio_music
	_msaa.clear()
	_msaa.add_item("Off")
	_msaa.add_item("2x")
	_msaa.add_item("4x")
	_msaa.selected = _manager.msaa_index
	_fullscreen.button_pressed = _manager.fullscreen
	_vsync.button_pressed = _manager.vsync
	_sens.value = _manager.camera_sensitivity
	_invert.button_pressed = _manager.invert_pitch
	_master.value_changed.connect(func(v): _manager.set_audio("master", v))
	_ambience.value_changed.connect(func(v): _manager.set_audio("ambience", v))
	_sfx.value_changed.connect(func(v): _manager.set_audio("sfx", v))
	_music.value_changed.connect(func(v): _manager.set_audio("music", v))
	_msaa.item_selected.connect(func(i): _manager.set_msaa(i))
	_fullscreen.toggled.connect(func(v): _manager.set_fullscreen(v))
	_vsync.toggled.connect(func(v): _manager.set_vsync(v))
	_sens.value_changed.connect(func(v): _manager.set_camera_sensitivity(v))
	_invert.toggled.connect(func(v): _manager.set_invert_pitch(v))
	_back.pressed.connect(_on_back)
	_master.grab_focus()

func _on_back() -> void:
	visible = false
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_back()
		get_viewport().set_input_as_handled()

func open() -> void:
	visible = true
	_master.grab_focus()

func close() -> void:
	visible = false
	closed.emit()
