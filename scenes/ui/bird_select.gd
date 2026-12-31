extends Control

## Launch screen: lists every flyable species with its key stats.
## Picking one makes it the active species, rewinds the flyway to the first
## stopover, and starts the flight test scene.

const SPECIES_PATHS := [
	"res://data/birds/arctic_tern.tres",
	"res://data/birds/whooping_crane.tres",
	"res://data/birds/ruby_throated_hummingbird.tres",
]
const FLIGHT_SCENE_PATH: String = "res://scenes/world/test_flight.tscn"

@onready var species_list: VBoxContainer = $Panel/VBox/SpeciesList

func _ready() -> void:
	for path in SPECIES_PATHS:
		var species := load(path) as BirdSpecies
		if species == null:
			push_warning("Bird species could not be loaded: %s" % path)
			continue
		species_list.add_child(_build_species_button(species))
	if species_list.get_child_count() > 0:
		var first := species_list.get_child(0) as Button
		if first != null:
			first.grab_focus()

func _build_species_button(species: BirdSpecies) -> Button:
	var button := Button.new()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0.0, 92.0)
	button.add_theme_font_size_override("font_size", 16)
	button.text = _describe(species)
	button.pressed.connect(_select_species.bind(species))
	return button

func _describe(species: BirdSpecies) -> String:
	var lines := PackedStringArray()
	lines.append(species.species_name)
	lines.append("Wingspan %.2f m    Cruise %.1f m/s    Turn %.1f    Flap %.1f    Beat %.1f Hz" % [
		species.wingspan_m, species.cruise_speed, species.turn_rate, species.flap_impulse, species.flap_hz,
	])
	lines.append("Stamina %.0f    Glide sink at full speed %.2f" % [
		species.max_flap_stamina, _sink_at_full_speed(species),
	])
	return "\n".join(lines)

func _sink_at_full_speed(species: BirdSpecies) -> float:
	if species.glide_sink_curve == null:
		return 0.0
	return species.glide_sink_curve.sample(1.0)

func _select_species(species: BirdSpecies) -> void:
	GameState.set_active_species(species)
	GameState.reset_stops()
	get_tree().change_scene_to_file(FLIGHT_SCENE_PATH)
