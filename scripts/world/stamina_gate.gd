class_name StaminaGate
extends Area3D

## One gate in a stamina course: an invisible trigger plus a pair of flowing
## tapered wind ribbons. The pair is the entire visual; there are no rings,
## tori or cone meshes. The ribbons brighten smoothly while this gate is the
## active (next) gate and settle back once it has been cleared.

signal gate_cleared(course_id: String, gate_index: int)

## Course id and position in the course, owned by the manager.
@export var course_id: String = ""
@export var gate_index: int = 0
## Half-span of the ribbon pair in local X and the ribbon height in local Y.
@export var ribbon_width: float = 7.0
@export var ribbon_height: float = 9.0
## Brightness alpha while the gate is waiting and while it is the next gate.
@export var inactive_modulate: Color = Color(1.0, 1.0, 1.0, 0.42)
@export var active_modulate: Color = Color(1.0, 1.0, 1.0, 1.0)
## True when this is the next uncleared gate and its ribbons should glow.
@export var active: bool = false

var _left: GPUParticles3D
var _right: GPUParticles3D
var _trigger: CollisionShape3D
var _left_material: StandardMaterial3D
var _right_material: StandardMaterial3D
var _left_process: ParticleProcessMaterial
var _right_process: ParticleProcessMaterial
var _base_color: Color = Color(1.0, 0.9, 0.72, 0.22)
var _base_process_color: Color = Color(1.0, 0.92, 0.74, 0.55)
var _brightness: float = 0.42

func _ready() -> void:
	monitoring = true
	monitorable = true
	_left = get_node_or_null("RibbonLeft") as GPUParticles3D
	_right = get_node_or_null("RibbonRight") as GPUParticles3D
	_trigger = get_node_or_null("Trigger") as CollisionShape3D
	_build_trigger()
	_layout_ribbons()
	_prepare_materials()
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	var target: float = active_modulate.a if active else inactive_modulate.a
	_brightness = lerpf(_brightness, target, 1.0 - exp(-delta * 4.0))
	_apply_brightness()

func _prepare_materials() -> void:
	if _left != null:
		_left_material = _left.material_override.duplicate() as StandardMaterial3D
		_left_process = _left.process_material.duplicate() as ParticleProcessMaterial
		if _left_material != null:
			_left.material_override = _left_material
			_base_color = _left_material.albedo_color
		if _left_process != null:
			_left.process_material = _left_process
			_base_process_color = _left_process.color
	if _right != null:
		_right_material = _right.material_override.duplicate() as StandardMaterial3D
		_right_process = _right.process_material.duplicate() as ParticleProcessMaterial
		if _right_material != null:
			_right.material_override = _right_material
		if _right_process != null:
			_right.process_material = _right_process
	_brightness = inactive_modulate.a
	_apply_brightness()

func _apply_brightness() -> void:
	var color := Color(_base_color.r, _base_color.g, _base_color.b, _base_color.a * _brightness)
	if _left_material != null:
		_left_material.albedo_color = color
	if _right_material != null:
		_right_material.albedo_color = color
	var process_color := Color(
		_base_process_color.r,
		_base_process_color.g,
		_base_process_color.b,
		_base_process_color.a * _brightness
	)
	if _left_process != null:
		_left_process.color = process_color
	if _right_process != null:
		_right_process.color = process_color

func _build_trigger() -> void:
	if _trigger == null:
		_trigger = CollisionShape3D.new()
		_trigger.name = "Trigger"
		add_child(_trigger)
	var shape := BoxShape3D.new()
	shape.size = Vector3(ribbon_width, ribbon_height, 0.8)
	_trigger.shape = shape

func _layout_ribbons() -> void:
	var offset := ribbon_width * 0.42
	var scale := maxf(ribbon_height / 9.0, 0.05)
	if _left != null:
		_left.position = Vector3(-offset, 0.0, 0.0)
		_left.scale = Vector3(1.0, scale, 1.0)
	if _right != null:
		_right.position = Vector3(offset, 0.0, 0.0)
		_right.scale = Vector3(1.0, scale, 1.0)

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		gate_cleared.emit(course_id, gate_index)
