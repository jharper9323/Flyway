# Flyway
A cozy 3D bird migration game in Godot 4. Choose a species, soar realistic flyways, catch thermals, and explore scenic stopovers. Inspired by A Short Hike.

## Phase 1 — Greybox flight test

- `data/birds/bird_species.gd` — `BirdSpecies` Resource (`species_name`, `wingspan_m`, `max_flap_stamina`, `glide_sink_curve`, `flap_impulse`, `turn_rate`, `cruise_speed`, plus the `model_*` fields that pick and size the species' model).
- `data/birds/*.tres` — Arctic Tern (all-rounder), Whooping Crane (2.3 m wingspan, long flat glide, slow turn) and Ruby-Throated Hummingbird (tiny wingspan, quick flap, tight turn, steep sink).
- `assets/models/*.glb` — low-poly Arctic Tern, Whooping Crane and Ruby-Throated Hummingbird, loaded by `scenes/player/bird_model.gd` for the active species. Each species' `model_world_span` sets its on-screen wingspan, so relative sizes stay readable.
- `autoload/game_state.gd` — `GameState` autoload tracking `active_species` and `current_stop_index` (defaults to the Arctic Tern, stop index `-1`), the 3-stop `MIGRATION_ROUTE` (Arctic Tundra → Coastal Wetlands → Southern Estuary) with `get_current_stop_name()`, plus `advance_stop()` / `reset_stops()`. Emits `stop_advanced(stop_name, stop_index)` on each stopover arrival and `migration_completed` when the final ring is flown; `migration_elapsed_sec` times the run and `get_migration_time_string()` formats it as `m:ss`.
- `scenes/ui/bird_select.tscn` + `bird_select.gd` — species picker showing each bird's key stats; picking one sets the active species, resets the route to stop 0 and loads the flight scene. Set as the main scene.
- `scenes/player/flight_controller.gd` + `scenes/player/bird_player.tscn` — `CharacterBody3D` player with `SpringArm3D`/`Camera3D`. WASD/arrows steer, spacebar flaps (spends stamina), glides using the species glide sink curve, and the camera eases with configurable lag. `scenes/player/bird_model.gd` swaps in the active species' GLB, falling back to the Arctic Tern and then to the greybox placeholder.
- `scenes/world/thermal_column.tscn` + `thermal_column.gd` — glowing Area3D thermal that lifts the bird and refills stamina.
- `scenes/world/test_flight.tscn` — flat ground with 3 glowing thermals, the player, a goal ring and the flight HUD.
- `scenes/ui/flight_hud.gd` — `CanvasLayer` label showing the active species, stamina, elapsed time and current stopover; flashes an "Arrived at …" banner and refills stamina on each stopover, then hands off to the summary screen when the route is flown.
- `scenes/ui/migration_complete.tscn` + `migration_complete.gd` — summary screen with the species, total migration time and a Fly Again button that rewinds the route and returns to the species picker.
- `scenes/world/goal_ring.gd` — `Area3D` ring that calls `GameState.advance_stop()` when the bird flies through it, relocates to the next stopover and hides once the route is complete.

### Controls (test flight)
- `WASD` / arrows — steer
- `Space` — flap (refill by circling thermals)

Run the project (or open `bird_select.tscn`) to pick a bird, then fly through the goal ring to reach each stopover. Circle a thermal to climb and restore stamina. Flying through the ring at Southern Estuary opens the migration summary, where Fly Again returns you to the species picker.