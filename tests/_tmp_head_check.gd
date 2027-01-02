extends SceneTree

func _initialize() -> void:
	for path in ["res://assets/models/wood_bison_v2.glb", "res://assets/models/wood_bison_grazing.glb"]:
		var scene := load(path) as PackedScene
		var inst := scene.instantiate() as Node3D
		var head := inst.find_child("Head", true, false) as Node3D
		var cranium := inst.find_child("Cranium", true, false) as Node3D
		print(path.get_file(), " head local=", head.transform, " cranium local=", cranium.transform)
		inst.free()
	quit()

