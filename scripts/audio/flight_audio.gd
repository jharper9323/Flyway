class_name FlightAudio
extends Node

## Procedural flight audio: a looping rushing wind whose pitch and volume
## scale with airspeed, plus a short filtered noise burst for wing flaps.
##
## Uses an AudioStreamGenerator, so no imported audio files are needed.
## Instance this node (or scenes/audio/flight_audio.tscn) anywhere in the
## tree, call set_speed_ratio() each frame with the bird's airspeed fraction
## (0.0 = still air, 1.0 = cruise), and call play_flap() on each flap.

## Airspeed ratio: 0.0 is still air, 1.0 is cruise. Drives wind pitch and volume.
@export var speed_ratio: float = 0.0:
	set(value):
		_target_speed_ratio = clampf(value, 0.0, 1.0)

## Smoothed live airspeed ratio.
var _speed_ratio: float = 0.0

## Target airspeed ratio smoothed into the live value.
var _target_speed_ratio: float = 0.0

## Audio bus routing.
@export var wind_bus: StringName = &"Wind"
@export var sfx_bus: StringName = &"SFX"

## Optional swappable SFX slots (drop-in .ogg/.wav). Null-safe.
@export var flap_streams: Array[AudioStream] = []
@export var rustle_streams: Array[AudioStream] = []
@export var bird_call_streams: Array[AudioStream] = []

## Thermal / tailwind state.
var _thermal_level: float = 0.0
var _thermal_target: float = 0.0
var _tailwind_level: float = 0.0
var _tailwind_target: float = 0.0
var _perched: bool = false

## Minimum wind volume (at speed_ratio 0.0).
@export var wind_min_volume: float = 0.04
## Maximum wind volume (at speed_ratio 1.0).
@export var wind_max_volume: float = 0.20
## Minimum wind pitch multiplier (at speed_ratio 0.0).
@export var wind_min_pitch: float = 0.75
## Maximum wind pitch multiplier (at speed_ratio 1.0).
@export var wind_max_pitch: float = 1.35
## Volume of the flap noise burst.
@export var flap_volume: float = 0.5

const SAMPLE_RATE: float = 44100.0
## Output samples held per noise grain. Coarser than the sample rate so the
## wind sounds like rushing air rather than harsh static.
const WIND_GRAIN_SAMPLES: int = 44
## One-pole low-pass cutoff applied to the wind (per-sample coefficient).
const WIND_LOWPASS_CUTOFF: float = 0.12
## Base LFO rate for the wind amplitude whoosh, in Hz.
const WIND_WHOOSH_HZ: float = 0.6
## Duration of the flap burst, in seconds.
const FLAP_DURATION_SEC: float = 0.14
## One-pole low-pass cutoff applied to the flap burst.
const FLAP_LOWPASS_CUTOFF: float = 0.35
## High-pass strength applied after the flap low-pass for a thumpy burst.
const FLAP_HIGHPASS_COEFF: float = 0.5
## Exponential decay rate of the flap envelope, per second.
const FLAP_DECAY_PER_SEC: float = 12.0
## Frames of lookahead kept in the generator buffer.
const BUFFER_TARGET_FRAMES: int = 1024

var generator: AudioStreamGenerator
var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback

## Wind synthesis state.
var _wind_grain: float = 0.0
var _wind_grain_left: int = 0
var _wind_lpf_state: float = 0.0
var _wind_whoosh_phase: float = 0.0
## Flap synthesis state.
var _flap_samples_left: int = 0
var _flap_lpf_state: float = 0.0
var _flap_env: float = 0.0
## Derived from speed_ratio.
var _pitch: float = 1.0
var _volume: float = 0.0

func _ready() -> void:
	player = AudioStreamPlayer.new()
	add_child(player)

	generator = AudioStreamGenerator.new()
	generator.mix_rate = int(SAMPLE_RATE)
	generator.buffer_length = 0.5
	player.stream = generator
	player.bus = wind_bus
	player.play()
	playback = player.get_stream_playback()

	_target_speed_ratio = speed_ratio
	_update_wind_params()

func _process(delta: float) -> void:
	# Smooth damping so volume/pitch never step abruptly.
	_speed_ratio = lerpf(_speed_ratio, _target_speed_ratio, 1.0 - exp(-8.0 * delta))
	_thermal_level = lerpf(_thermal_level, _thermal_target, 1.0 - exp(-3.0 * delta))
	_tailwind_level = lerpf(_tailwind_level, _tailwind_target, 1.0 - exp(-4.0 * delta))
	if _perched:
		_speed_ratio = 0.0
	_update_wind_params()

	if playback == null:
		return

	# Keep the generator buffer filled so the mixer never underruns.
	var available: int = playback.get_frames_available()
	for _i in range(available):
		var frame: Vector2 = _mix_frame()
		playback.push_frame(frame)

## Sets the airspeed ratio and immediately updates wind pitch and volume.
func set_speed_ratio(ratio: float) -> void:
	speed_ratio = ratio

## Returns the current airspeed ratio (0.0 = still air, 1.0 = cruise).
func get_speed_ratio() -> float:
	return _speed_ratio

## Plays a short filtered noise burst for a wing flap.
func play_flap() -> void:
	_flap_samples_left = int(SAMPLE_RATE * FLAP_DURATION_SEC)
	_flap_lpf_state = 0.0
	_flap_env = 1.0

func _update_wind_params() -> void:
	var base_pitch: float = float(lerp(wind_min_pitch, wind_max_pitch, _speed_ratio))
	var base_volume: float = float(lerp(wind_min_volume, wind_max_volume, _speed_ratio))
	# Thermal swell: airy hum lift.
	_pitch = base_pitch * (1.0 + 0.12 * _thermal_level)
	_volume = base_volume * (1.0 + 0.35 * _thermal_level + 0.25 * _tailwind_level)

## Thermal updraft enter/exit.
func set_thermal(active: bool) -> void:
	_thermal_target = 1.0 if active else 0.0

## Tailwind boost.
func set_tailwind(active: bool) -> void:
	_tailwind_target = 1.0 if active else 0.0

## Perched state silences wind.
func set_perched(active: bool) -> void:
	_perched = active

## Guarded SFX playback slot helper (no-op if unassigned).
func play_stream(streams: Array[AudioStream], bus: StringName = sfx_bus) -> void:
	if streams.is_empty():
		return
	var s: AudioStream = streams[randi() % streams.size()]
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = bus
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func _mix_frame() -> Vector2:
	var frame_delta: float = 1.0 / SAMPLE_RATE

	# --- Wind: grain-held white noise, one-pole low-pass, amplitude whoosh. ---
	if _wind_grain_left <= 0:
		_wind_grain_left = WIND_GRAIN_SAMPLES
		_wind_grain = randf_range(-1.0, 1.0)
	_wind_grain_left -= 1

	_wind_lpf_state += WIND_LOWPASS_CUTOFF * (_wind_grain - _wind_lpf_state)

	_wind_whoosh_phase += TAU * WIND_WHOOSH_HZ * _pitch * frame_delta
	var whoosh: float = 0.5 + 0.5 * sin(_wind_whoosh_phase)

	var wind: float = _wind_lpf_state * _volume * whoosh

	# --- Flap: short filtered noise burst with an exponential envelope. ---
	var flap: float = 0.0
	if _flap_samples_left > 0:
		_flap_samples_left -= 1
		var noise: float = randf_range(-1.0, 1.0)
		_flap_lpf_state += FLAP_LOWPASS_CUTOFF * (noise - _flap_lpf_state)
		# High-pass: remove DC so the burst thumps instead of droning.
		var hp: float = noise - _flap_lpf_state
		hp *= FLAP_HIGHPASS_COEFF
		_flap_env = clampf(_flap_env - FLAP_DECAY_PER_SEC * frame_delta, 0.0, 1.0)
		flap = hp * flap_volume * _flap_env

	var mix: float = clampf(wind + flap, -1.0, 1.0)
	return Vector2(mix, mix)
