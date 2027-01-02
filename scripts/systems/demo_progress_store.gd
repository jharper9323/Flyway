class_name DemoProgressStore
extends RefCounted

const SAVE_PATH := "user://flyway_demo_progress.cfg"
const SCHEMA_VERSION := 1

var wood_buffalo_completed: bool = false
var landmarks_found: int = 0
var wildlife_logged: int = 0
var gates_cleared: int = 0
var schema_version: int = SCHEMA_VERSION

func save(path: String = SAVE_PATH) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("demo", "schema_version", schema_version)
	cfg.set_value("demo", "wood_buffalo_completed", wood_buffalo_completed)
	cfg.set_value("demo", "landmarks_found", landmarks_found)
	cfg.set_value("demo", "wildlife_logged", wildlife_logged)
	cfg.set_value("demo", "gates_cleared", gates_cleared)
	var err := cfg.save(path)
	return err == OK

func load(path: String = SAVE_PATH) -> bool:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		# missing or corrupted -> reset defaults, no exception
		_reset()
		return false
	schema_version = int(cfg.get_value("demo", "schema_version", SCHEMA_VERSION))
	wood_buffalo_completed = bool(cfg.get_value("demo", "wood_buffalo_completed", false))
	landmarks_found = int(cfg.get_value("demo", "landmarks_found", 0))
	wildlife_logged = int(cfg.get_value("demo", "wildlife_logged", 0))
	gates_cleared = int(cfg.get_value("demo", "gates_cleared", 0))
	return true

func _reset() -> void:
	wood_buffalo_completed = false
	landmarks_found = 0
	wildlife_logged = 0
	gates_cleared = 0
	schema_version = SCHEMA_VERSION
