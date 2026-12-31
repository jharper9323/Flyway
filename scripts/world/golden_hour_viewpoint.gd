class_name GoldenHourViewpoint
extends PerchPoint

## A scenic perch that frames one Wood Buffalo landmark at golden hour.
##
## It is a normal PerchPoint, so the player still snaps onto it with E and rests
## there like any other perch. Once the bird has settled on it (or on the ground
## right beside the marker) for `linger_seconds`, the viewpoint asks the Golden
## Hour camera for a short pan across the landmark and unlocks the matching
## postcard fact in GameState. The pan re-arms when the bird leaves, while the
## journal entry itself only lands once.

## Fired when the bird has lingered long enough; the camera director listens for it.
signal viewpoint_entered(landmark_name: String, focus_position: Vector3, perch_position: Vector3)

## Landmark this viewpoint overlooks, e.g. "Salt Plains". Doubles as the postcard key.
@export var landmark_name: String = "Wood Buffalo"
## One-sentence real-world park fact stored with the postcard.
@export_multiline var postcard_fact: String = ""
## World point the camera frames; set by the vista from the landmark it overlooks.
@export var focus_position: Vector3 = Vector3.ZERO
## How close the resting bird must be to the marker for the view to count, in metres.
@export var linger_radius: float = 9.0
## Seconds the bird must rest here before the pan and the postcard.
@export var linger_seconds: float = 1.2

var _linger: float = 0.0
var _armed: bool = true
var _player: BirdPlayer = null

func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = _find_player()
		if _player == null:
			return
	var resting := (
		_player.state == BirdPlayer.FlightState.PERCHED
		and _player.global_position.distance_to(global_position) <= linger_radius
	)
	if not resting:
		# Leaving the spot re-arms the pan for the next visit.
		_linger = 0.0
		_armed = true
		return
	if not _armed:
		return
	_linger += delta
	if _linger < linger_seconds:
		return
	_linger = 0.0
	_armed = false
	_trigger()

func _trigger() -> void:
	GameState.unlock_postcard(landmark_name, postcard_fact)
	viewpoint_entered.emit(landmark_name, focus_position, global_position)

## The flight scene names its player node "Player"; GameState looks it up the same way.
func _find_player() -> BirdPlayer:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.find_child("Player", true, false) as BirdPlayer
