extends SceneTree

func _initialize() -> void:
	for path in ["res://assets/models/wood_bison_v2.glb", "res://assets/models/wood_bison_grazing.glb"]:
		var scene := load(path) as PackedScene
		var inst := scene.instantiate() as Node3D
		var head := inst.find_child("Head", true, false) as Node3D
		var lo := [INF, INF, INF]
		var hi := [-INF, -INF, -INF]
		_collect_bounds(inst, inst.transform, lo, hi)
		var head_rot := "NO_HEAD"
		if head != null:
			head_rot = "%.3f" % head.rotation.x
		print(path.get_file(), " head_rot_x=", head_rot, " bounds min=", Vector3(lo[0], lo[1], lo[2]), " max=", Vector3(hi[0], hi[1], hi[2]))
		inst.free()
	quit()

func _collect_bounds(node: Node, xform: Transform3D, lo: Array, hi: Array) -> void:
	var xf: Transform3D = xform * node.transform
	if node is MeshInstance3D:
		var aabb := (node as MeshInstance3D).get_aabb()
		aabb = xf * aabb
		lo[0] = minf(lo[0], aabb.position.x)
		lo[1] = minf(lo[1], aabb.position.y)
		lo[2] = minf(lo[2], aabb.position.z)
		hi[0] = maxf(hi[0], aabb.end.x)
		hi[1] = maxf(hi[1], aabb.end.y)
		hi[2] = maxf(hi[2], aabb.end.z)
	for child in node.get_children():
		_collect_bounds(child, xf, lo, hi)

