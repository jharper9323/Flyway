class_name BirdSpecies
extends Resource

## Static data describing a migration-capable bird species.

@export var species_name: String = "Arctic Tern"
@export var wingspan_m: float = 0.66
@export var max_flap_stamina: float = 100.0
## Per-frame normalized sink rate used while gliding (0.0 = floats, 1.0 = steep dive).
@export var glide_sink_curve: Curve
@export var flap_impulse: float = 8.0
## Wing beats per second for the cruise flap animation; a hummingbird whirs, a crane rows.
@export var flap_hz: float = 2.2
@export var turn_rate: float = 1.8
@export var cruise_speed: float = 12.0

@export_group("Model")
## .glb scene flown for this species. An empty or unloadable path falls back to
## the Arctic Tern model, then to the player's greybox placeholder.
@export var model_path: String = ""
## Wingspan, in world units, the loaded model is uniformly scaled to. This is the
## per-species size knob: raise it to make the bird larger on screen. Keep the
## order hummingbird < tern < crane so relative sizes stay readable.
@export var model_world_span: float = 2.4
## Extra rotation in degrees applied before scaling, for assets authored with a
## different forward axis. These models already face -Z (Godot's forward).
@export var model_rotation_deg: Vector3 = Vector3.ZERO

@export_group("Flyway")
## Stopovers this species visits, in order. The first entry is its starting point,
## e.g. "Wood Buffalo National Park" for the Whooping Crane. An empty list falls
## back to GameState's default route.
@export var stop_names: PackedStringArray = PackedStringArray()
