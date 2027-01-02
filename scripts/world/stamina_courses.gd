class_name StaminaCourseManager
extends Node3D

## Builds and runs three non-timed aerial stamina courses in Wood Buffalo.
##
## Each course is a sequence of gates. Every gate is an invisible trigger with a
## pair of flowing tapered wind ribbons; the next uncleared gate brightens
## softly. Clearing the final gate locks the course id in GameState, permanently
## raises max stamina by the course bonus (+15..+20), plays a golden mote burst
## and fires `course_completed` so the HUD can show a cozy toast.
##
## There are no timers: a course can be flown at any pace, in any order, and the
## three courses progress independently.

signal course_completed(course_id: String, display_name: String, bonus: float)

const GATE_SCENE_PATH: String = "res://scenes/world/stamina_gate.tscn"

## Course id, display name, max-stamina bonus and gate definitions (world
## position, ribbon width and ribbon height). Gate directions are derived from
## the path so each gate flows with the direction of travel.
var course_definitions: Array[Dictionary] = [
	{
		"id": "salt_plains_wind_corridor",
		"display_name": "Salt Plains Wind Corridor Slalom",
		"bonus": 18.0,
		"gates": [
			{"position": Vector3(-70.0, 12.0, -8.0), "width": 7.0, "height": 9.0},
			{"position": Vector3(-78.0, 16.0, 2.0), "width": 8.0, "height": 10.0},
			{"position": Vector3(-85.0, 14.0, 14.0), "width": 7.0, "height": 9.0},
			{"position": Vector3(-91.0, 18.0, 26.0), "width": 8.0, "height": 10.0},
		],
	},
	{
		"id": "peace_athabasca_river_bend",
		"display_name": "Peace-Athabasca Delta River Bend Swoop",
		"bonus": 15.0,
		"gates": [
			{"position": Vector3(-30.0, 16.0, 80.0), "width": 8.0, "height": 10.0},
			{"position": Vector3(-18.0, 20.0, 92.0), "width": 7.0, "height": 9.0},
			{"position": Vector3(-6.0, 24.0, 104.0), "width": 8.0, "height": 10.0},
			{"position": Vector3(4.0, 22.0, 116.0), "width": 7.0, "height": 9.0},
		],
	},
	{
		"id": "karst_sinkhole_thermal_spiral",
		"display_name": "Karst Sinkhole Upward Thermal Spiral",
		"bonus": 20.0,
		"gates": [
			{"position": Vector3(52.0, 14.0, -58.0), "width": 7.0, "height": 9.0},
			{"position": Vector3(60.0, 22.0, -48.0), "width": 8.0, "height": 10.0},
			{"position": Vector3(66.0, 30.0, -36.0), "width": 7.0, "height": 9.0},
			{"position": Vector3(70.0, 38.0, -24.0), "width": 8.0, "height": 10.0},
		],
	},
]

var _gate_scene: PackedScene = null
var _course_gates: Dictionary = {}
var _course_indices: Dictionary = {}

func _ready() -> void:
	_gate_scene = load(GATE_SCENE_PATH) as PackedScene
	if _gate_scene == null:
		push_warning("StaminaCourseManager: missing gate scene %s" % GATE_SCENE_PATH)
		return
	for course in course_definitions:
		_build_course(course)
	_refresh_active_gates()

func _build_course(course: Dictionary) -> void:
	var course_id: String = String(course["id"])
	var root: Node3D = Node3D.new()
	root.name = "Course_%s" % course_id
	add_child(root)

	var gate_data: Array = course["gates"]
	var positions: Array[Vector3] = []
	for entry in gate_data:
		positions.append(entry["position"])

	var gates: Array[StaminaGate] = []
	for index in positions.size():
		var gate: StaminaGate = _gate_scene.instantiate() as StaminaGate
		if gate == null:
			push_warning("StaminaCourseManager: gate scene root is not a StaminaGate")
			continue
		gate.course_id = course_id
		gate.gate_index = index
		gate.ribbon_width = float(gate_data[index]["width"])
		gate.ribbon_height = float(gate_data[index]["height"])
		root.add_child(gate)
		gate.global_transform = Transform3D(
			Basis.looking_at(_gate_direction(positions, index), Vector3.UP),
			positions[index]
		)
		gate.gate_cleared.connect(_on_gate_cleared)
		gates.append(gate)

	_course_gates[course_id] = gates
	_course_indices[course_id] = 0

func _gate_direction(positions: Array[Vector3], index: int) -> Vector3:
	if index <= 0:
		if positions.size() > 1:
			return (positions[1] - positions[0]).normalized()
		return Vector3(0.0, 0.0, -1.0)
	return (positions[index] - positions[index - 1]).normalized()

func _refresh_active_gates() -> void:
	for course_id in _course_gates.keys():
		var gates: Array = _course_gates[course_id]
		var next_index: int = int(_course_indices.get(course_id, 0))
		for i in gates.size():
			var gate: StaminaGate = gates[i]
			gate.active = i == next_index

func _on_gate_cleared(course_id: String, gate_index: int) -> void:
	if not _course_gates.has(course_id):
		return
	var gates: Array = _course_gates[course_id]
	if gate_index != int(_course_indices.get(course_id, 0)):
		return
	_course_indices[course_id] = mini(int(_course_indices[course_id]) + 1, gates.size())
	_refresh_active_gates()
	if int(_course_indices[course_id]) >= gates.size():
		_complete_course(course_id)

func _complete_course(course_id: String) -> void:
	var course: Dictionary = _find_course(course_id)
	if course.is_empty():
		return
	var display_name: String = String(course["display_name"])
	var bonus: float = float(course["bonus"])
	var gs: Node = _game_state()
	if gs != null and not _award_course(gs, course_id, display_name, bonus):
		return
	course_completed.emit(course_id, display_name, bonus)
	_spawn_golden_burst(course_id)

func _award_course(gs: Node, course_id: String, display_name: String, bonus: float) -> bool:
	if gs.has_method("complete_stamina_course"):
		var result: Variant = gs.call("complete_stamina_course", course_id, display_name, bonus)
		return result == true
	if gs.has_method("register_stamina_course_completion"):
		var registered: Variant = gs.call("register_stamina_course_completion", course_id)
		if registered != true:
			return false
		if gs.has_method("increase_max_stamina"):
			gs.call("increase_max_stamina", bonus)
		return true
	return false

func _game_state() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("/root/GameState")

func _find_course(course_id: String) -> Dictionary:
	for course in course_definitions:
		if String(course["id"]) == course_id:
			return course
	return {}

func _spawn_golden_burst(course_id: String) -> void:
	if not _course_gates.has(course_id):
		return
	var gates: Array = _course_gates[course_id]
	if gates.is_empty():
		return
	var gate: StaminaGate = gates[gates.size() - 1]

	var burst := GPUParticles3D.new()
	burst.name = "GoldenMoteBurst"
	burst.amount = 64
	burst.lifetime = 1.4
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.local_coords = false
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, 1.0, 0.0)
	process.spread = 180.0
	process.initial_velocity_min = 3.0
	process.initial_velocity_max = 8.0
	process.gravity = Vector3(0.0, -2.5, 0.0)
	process.scale_min = 0.4
	process.scale_max = 1.2
	process.color = Color(1.0, 0.85, 0.42, 1.0)
	burst.process_material = process

	var mesh := SphereMesh.new()
	mesh.radius = 0.09
	mesh.height = 0.18
	mesh.radial_segments = 6
	mesh.rings = 4
	burst.draw_pass_1 = mesh

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(1.0, 0.88, 0.5, 0.9)
	burst.material_override = material

	add_child(burst)
	burst.global_position = gate.global_position + Vector3.UP * 2.0

	var cleanup := Timer.new()
	cleanup.name = "GoldenMoteBurstCleanup"
	cleanup.one_shot = true
	cleanup.wait_time = 2.0
	cleanup.timeout.connect(burst.queue_free)
	add_child(cleanup)
	cleanup.start()

## Returns the course definitions (ids, display names, bonuses and gate data).
func get_course_definitions() -> Array[Dictionary]:
	return course_definitions

## Number of gates in a course (0 when the id is unknown).
func get_gate_count(course_id: String) -> int:
	if not _course_gates.has(course_id):
		return 0
	var gates: Array = _course_gates[course_id]
	return gates.size()

## Index of the next uncleared gate (0-based).
func get_progress(course_id: String) -> int:
	return int(_course_indices.get(course_id, 0))

func is_course_complete(course_id: String) -> bool:
	return get_progress(course_id) >= get_gate_count(course_id)
