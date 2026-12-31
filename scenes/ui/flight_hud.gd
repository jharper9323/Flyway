extends CanvasLayer

## Minimal flight HUD: active species, remaining stamina, and the current
## stopover along the migration route.

@onready var info_label: Label = $InfoLabel

var _player: Node = null

func _ready() -> void:
	_player = get_node_or_null("../Player")
	_refresh()

func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	var lines := PackedStringArray()
	lines.append("Species: %s" % GameState.get_active_species_name())
	lines.append("Stamina: %s" % _stamina_text())
	if GameState.is_migration_complete():
		lines.append("Route: %s" % GameState.get_current_stop_name())
	else:
		lines.append("Stop %d/%d: %s" % [
			clampi(GameState.current_stop_index + 1, 1, GameState.get_stop_count()),
			GameState.get_stop_count(),
			GameState.get_current_stop_name(),
		])
	info_label.text = "\n".join(lines)

func _stamina_text() -> String:
	if _player == null:
		return "--"
	var stamina := float(_player.get("stamina"))
	var max_stamina := float(_player.get("max_stamina"))
	if max_stamina <= 0.0:
		return "%d" % int(stamina)
	return "%d / %d" % [int(stamina), int(max_stamina)]
