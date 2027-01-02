class_name ForageSpot
extends Area3D

enum Habitat { WETLAND_SHALLOWS, DAM_MUDFLATS, BOREAL_BERRIES }

@export var spot_id: String = "forage_spot"
@export var habitat: Habitat = Habitat.WETLAND_SHALLOWS
@export var pickup_radius: float = 2.2

var _visual: Node3D = null
var _elapsed: float = 0.0
var _collected: bool = false

const MODELS := {
	Habitat.WETLAND_SHALLOWS: "res://assets/wb_forage_wetland_lily.glb",
	Habitat.DAM_MUDFLATS: "res://assets/wb_forage_mudflat_clams.glb",
	Habitat.BOREAL_BERRIES: "res://assets/wb_forage_cranberry_patch.glb",
}

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var sphere := SphereShape3D.new()
	sphere.radius = pickup_radius
	var shape := CollisionShape3D.new()
	shape.name = "SpotShape"
	shape.shape = sphere
	add_child(shape)
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var model_path: String = MODELS[habitat]
	if ResourceLoader.exists(model_path):
		var scene := load(model_path) as PackedScene
		if scene != null:
			var inst := scene.instantiate() as Node3D
			if inst != null:
				inst.name = "Model"
				_visual.add_child(inst)
	body_entered.connect(_on_body_entered)
	if GameState.has_forage(spot_id):
		_hide()

func _process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta
	_visual.position.y = sin(_elapsed * 1.9) * 0.05

func _on_body_entered(body: Node3D) -> void:
	collect()

func collect() -> void:
	if _collected:
		return
	_collected = true
	set_deferred("monitoring", false)
	if GameState.collect_forage(spot_id, "Forage"):
		GameState.increase_max_stamina(5.0)
		_celebrate()
	else:
		_hide()

func _celebrate() -> void:
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3.ONE * 1.5, 0.12)
	tween.chain().tween_property(_visual, "scale", Vector3.ZERO, 0.20)
	tween.chain().tween_callback(_hide)

func _hide() -> void:
	visible = false
	set_process(false)
