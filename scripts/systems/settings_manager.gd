extends Node
class_name SettingsManager

const SETTINGS_PATH := "user://settings.cfg"

signal settings_changed
signal camera_sensitivity_changed(value: float)
signal invert_pitch_changed(value: bool)

var audio_master: float = 1.0
var audio_ambience: float = 1.0
var audio_sfx: float = 1.0
var audio_music: float = 1.0

var msaa_index: int = 2 # 0 Off, 1 2x, 2 4x
var fullscreen: bool = false
var vsync: bool = true

var camera_sensitivity: float = 1.0
var invert_pitch: bool = false

const AUDIO_BUS_NAMES := {
	"master": "Master",
	"ambience": "Ambience",
	"sfx": "SFX",
	"music": "Music",
}

func _ready() -> void:
	load_settings()
	apply_all()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	if err != OK:
		# Use defaults.
		return
	audio_master = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.0)
	audio_ambience = clampf(float(cfg.get_value("audio", "ambience", 1.0)), 0.0, 1.0)
	audio_sfx = clampf(float(cfg.get_value("audio", "sfx", 1.0)), 0.0, 1.0)
	audio_music = clampf(float(cfg.get_value("audio", "music", 1.0)), 0.0, 1.0)
	msaa_index = clampi(int(cfg.get_value("graphics", "msaa", 2)), 0, 2)
	fullscreen = bool(cfg.get_value("graphics", "fullscreen", false))
	vsync = bool(cfg.get_value("graphics", "vsync", true))
	camera_sensitivity = clampf(float(cfg.get_value("controls", "camera_sensitivity", 1.0)), 0.5, 2.0)
	invert_pitch = bool(cfg.get_value("controls", "invert_pitch", false))

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", audio_master)
	cfg.set_value("audio", "ambience", audio_ambience)
	cfg.set_value("audio", "sfx", audio_sfx)
	cfg.set_value("audio", "music", audio_music)
	cfg.set_value("graphics", "msaa", msaa_index)
	cfg.set_value("graphics", "fullscreen", fullscreen)
	cfg.set_value("graphics", "vsync", vsync)
	cfg.set_value("controls", "camera_sensitivity", camera_sensitivity)
	cfg.set_value("controls", "invert_pitch", invert_pitch)
	cfg.save(SETTINGS_PATH)

func apply_all() -> void:
	apply_audio()
	apply_graphics()
	camera_sensitivity_changed.emit(camera_sensitivity)
	invert_pitch_changed.emit(invert_pitch)
	settings_changed.emit()

func apply_audio() -> void:
	_set_bus_volume("Master", audio_master)
	# Ambience/SFX/Music may not exist yet; guard.
	_set_bus_volume("Ambience", audio_ambience)
	_set_bus_volume("SFX", audio_sfx)
	_set_bus_volume("Music", audio_music)

func _set_bus_volume(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(value, 0.0, 1.0)))

func apply_graphics() -> void:
	var vp := get_viewport()
	if vp != null:
		match msaa_index:
			0: vp.msaa_3d = Viewport.MSAA_DISABLED
			1: vp.msaa_3d = Viewport.MSAA_2X
			_: vp.msaa_3d = Viewport.MSAA_4X
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if vsync:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

func set_audio(key: String, value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	match key:
		"master": audio_master = value
		"ambience": audio_ambience = value
		"sfx": audio_sfx = value
		"music": audio_music = value
	apply_audio()
	save_settings()

func set_msaa(index: int) -> void:
	msaa_index = clampi(index, 0, 2)
	apply_graphics()
	save_settings()

func set_fullscreen(value: bool) -> void:
	fullscreen = value
	apply_graphics()
	save_settings()

func set_vsync(value: bool) -> void:
	vsync = value
	apply_graphics()
	save_settings()

func set_camera_sensitivity(value: float) -> void:
	camera_sensitivity = clampf(value, 0.5, 2.0)
	camera_sensitivity_changed.emit(camera_sensitivity)
	save_settings()

func set_invert_pitch(value: bool) -> void:
	invert_pitch = value
	invert_pitch_changed.emit(invert_pitch)
	save_settings()
