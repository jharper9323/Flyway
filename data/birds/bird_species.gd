class_name BirdSpecies
extends Resource

## Static data describing a migration-capable bird species.

@export var species_name: String = "Arctic Tern"
@export var wingspan_m: float = 0.66
@export var max_flap_stamina: float = 100.0
## Per-frame normalized sink rate used while gliding (0.0 = floats, 1.0 = steep dive).
@export var glide_sink_curve: Curve
@export var flap_impulse: float = 8.0
@export var turn_rate: float = 1.8
@export var cruise_speed: float = 12.0