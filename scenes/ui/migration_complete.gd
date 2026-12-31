extends Control

## Migration summary screen: the species that flew the flyway, the total flight
## time and a button that sends the player back to the species picker.

const BIRD_SELECT_SCENE_PATH: String = "res://scenes/ui/bird_select.tscn"

@onready var species_value: Label = $Center/Frame/Margin/VBox/SpeciesValue
@onready var time_value: Label = $Center/Frame/Margin/VBox/TimeValue
@onready var fly_again_button: Button = $Center/Frame/Margin/VBox/FlyAgainButton

func _ready() -> void:
	species_value.text = GameState.get_active_species_name()
	time_value.text = GameState.get_migration_time_string()
	fly_again_button.pressed.connect(_on_fly_again_pressed)
	fly_again_button.grab_focus()

func _on_fly_again_pressed() -> void:
	# The route is rewound here; the clock restarts when a species is picked.
	GameState.reset_stops(false)
	get_tree().change_scene_to_file(BIRD_SELECT_SCENE_PATH)
