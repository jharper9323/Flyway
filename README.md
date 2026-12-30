# Flyway
A cozy 3D bird migration game in Godot 4. Choose a species, soar realistic flyways, catch thermals, and explore scenic stopovers. Inspired by A Short Hike.

## Phase 1 — Greybox flight test

- `data/birds/bird_species.gd` — `BirdSpecies` Resource (`species_name`, `wingspan_m`, `max_flap_stamina`, `glide_sink_curve`, `flap_impulse`, `turn_rate`, `cruise_speed`).
- `data/birds/arctic_tern.tres` — sample Arctic Tern species.
- `autoload/game_state.gd` — `GameState` autoload tracking `active_species` and `current_stop_index` (defaults to the Arctic Tern, stop index `-1`).
- `scenes/player/flight_controller.gd` + `scenes/player/bird_player.tscn` — `CharacterBody3D` player with `SpringArm3D`/`Camera3D`. WASD/arrows steer, spacebar flaps (spends stamina), glides using the species glide sink curve, and the camera eases with configurable lag.
- `scenes/world/thermal_column.tscn` + `thermal_column.gd` — glowing Area3D thermal that lifts the bird and refills stamina.
- `scenes/world/test_flight.tscn` — flat ground with 3 glowing thermals and the player; set as the main scene.

### Controls (test flight)
- `WASD` / arrows — steer
- `Space` — flap (refill by circling thermals)

Open `test_flight.tscn` (or run the project) to fly, and circle a thermal to climb and restore stamina.