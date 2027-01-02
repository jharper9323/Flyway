class_name GoldenHourCamera
extends Node3D

## Tiny cinematic camera used by the Golden Hour viewpoints.
##
## It owns one extra Camera3D that is only current during a shot: the shot eases
## from whatever the player is looking through to a wide framing of the landmark,
## holds for a beat, then eases back onto the live player camera. The player's own
## camera and SpringArm are never touched, so flight control keeps running
## underneath the pan and hands straight back when it ends.

@export var fov: float = 62.0
## Ease onto the landmark, hold the framing, then ease back to the player.
@export var pan_in_sec: float = 1.0
@export var hold_sec: float = 1.6
@export var pan_out_sec: float = 1.1
## How far from the landmark the shot sits, and how high above it.
@export var frame_distance: float = 30.0
@export var frame_height: float = 10.0
## The shot aims this far above the landmark's base, so tall props stay in frame.
@export var aim_height: float = 3.0
## The shot never drops closer than this to the landmark base.
@export var min_height_above_focus: float = 2.5

var _camera: Camera3D = null
var _player_camera: Camera3D = null
var _from: Transform3D = Transform3D.IDENTITY
var _framed: Transform3D = Transform3D.IDENTITY
var _elapsed: float = 0.0
var _active: bool = false

## Emitted when a postcard shot starts and when it hands the camera back. The
## flight HUD uses these to hide every element for the shot and restore them after.
signal pan_started
signal pan_finished

func _ready() -> void:
	_camera = Camera3D.new()
	_camera.name = "GoldenHourShot"
	_camera.fov = fov
	_camera.far = 500.0
	_camera.current = false
	add_child(_camera)

## Starts a shot framing `focus` from the side the player is approaching on.
## Ignored while a shot is already running.
func play_pan(focus: Vector3, player_position: Vector3) -> void:
	if _active or _camera == null:
		return
	var previous := get_viewport().get_camera_3d()
	if previous == null or previous == _camera:
		return
	_player_camera = previous
	_from = previous.global_transform
	_framed = _frame_transform(focus, player_position)
	_camera.global_transform = _from
	_camera.current = true
	_active = true
	_elapsed = 0.0
	pan_started.emit()

func is_panning() -> bool:
	return _active

func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _elapsed < pan_in_sec:
		_blend(_from, _framed, smoothstep(0.0, 1.0, _elapsed / pan_in_sec))
		return
	if _elapsed < pan_in_sec + hold_sec:
		_camera.global_transform = _framed
		return
	var live := _player_camera.global_transform if is_instance_valid(_player_camera) else _framed
	var weight := clampf((_elapsed - pan_in_sec - hold_sec) / pan_out_sec, 0.0, 1.0)
	_blend(_framed, live, smoothstep(0.0, 1.0, weight))
	if weight >= 1.0:
		_finish()

func _blend(from: Transform3D, to: Transform3D, weight: float) -> void:
	var origin := from.origin.lerp(to.origin, weight)
	var basis_rot := Basis(from.basis.get_rotation_quaternion().slerp(
		to.basis.get_rotation_quaternion(), weight
	))
	_camera.global_transform = Transform3D(basis_rot, origin)

## A slightly off-axis wide shot, taken from the player's side of the landmark so
## the pan reads as looking past the bird rather than cutting across the map.
func _frame_transform(focus: Vector3, player_position: Vector3) -> Transform3D:
	var to_player := player_position - focus
	to_player.y = 0.0
	if to_player.length() < 0.01:
		to_player = Vector3(0.0, 0.0, 1.0)
	to_player = to_player.normalized()
	var side := to_player.cross(Vector3.UP).normalized()
	var eye := focus + (to_player * 0.85 + side * 0.35).normalized() * frame_distance
	eye.y = focus.y + maxf(frame_height, min_height_above_focus)
	var target := focus + Vector3.UP * aim_height
	return Transform3D(Basis.looking_at(target - eye, Vector3.UP), eye)

func _finish() -> void:
	_active = false
	_camera.current = false
	if is_instance_valid(_player_camera):
		_player_camera.current = true
	_player_camera = null
	pan_finished.emit()
