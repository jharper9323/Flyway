extends SceneTree

const ASSETS := [
	"res://assets/models/wood_bison_v2.glb",
	"res://assets/models/wood_bison_grazing.glb",
	"res://assets/models/wb_bison_blind.glb",
	"res://assets/models/wb_perch_fallen_log.glb",
	"res://assets/models/wb_karst_limestone_ledge.glb",
	"res://assets/models/wb_salt_mound_perch.glb",
	"res://assets/models/wb_beaver_lodge.glb",
	"res://assets/models/wb_flooded_stump.glb",
]

func _initialize() -> void:
	var failed := 0
	for path in ASSETS:
		var scene := load(path) as PackedScene
		if scene == null:
			print("FAIL load: ", path)
			failed += 1
			continue
		var inst := scene.instantiate()
		print("OK ", path.get_file(), " root_children=", inst.get_child_count())
		if path.get_file().begins_with("wood_bison"):
			_print_tree(inst, 0)
		inst.free()
	print("RESULT: ", "PASS" if failed == 0 else "FAIL (%d)" % failed)
	quit(0 if failed == 0 else 1)

func _print_tree(node: Node, depth: int) -> void:
	var prefix := "  ".repeat(depth)
	if node is MeshInstance3D:
		print("%s%s (mesh=%s)" % [prefix, node.name, (node.mesh as Mesh).get_surface_count()])
	else:
		print("%s%s" % [prefix, node.name])
	for child in node.get_children():
		_print_tree(child, depth + 1)
