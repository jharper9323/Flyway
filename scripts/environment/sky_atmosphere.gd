class_name SkyAtmosphere
extends Node3D

## Reusable procedural sky and atmospheric cloud layer.
##
## Builds a WorldEnvironment + ProceduralSkyMaterial + DirectionalLight3D
## setup entirely in code, plus a cloud dome driven by cloud_density.
##
## Instance this node (or scenes/environment/sky_atmosphere.tscn) anywhere in
## the tree. It self-installs as a child of itself, so nothing else in the
## project needs to change.

## Sun elevation, normalized 0.0 (horizon) to 1.0 (zenith).
@export var sun_elevation: float = 0.3:
	set(value):
		sun_elevation = clampf(value, 0.0, 1.0)
		_update_lighting()

## Cloud layer density, 0.0 (clear) to 1.0 (overcast).
@export var cloud_density: float = 0.5:
	set(value):
		cloud_density = clampf(value, 0.0, 1.0)
		if cloud_material != null:
			cloud_material.set_shader_parameter("cloud_density", cloud_density)

## Fog color applied to the environment.
@export var fog_color: Color = Color(0.6, 0.75, 1.0, 1.0):
	set(value):
		fog_color = value
		if env_resource != null:
			env_resource.fog_color = fog_color

## Day-time sky colors.
const DAY_SKY: Color = Color(0.35, 0.65, 1.0, 1.0)
const DAY_HORIZON: Color = Color(0.85, 0.92, 1.0, 1.0)
const DAY_GROUND: Color = Color(0.4, 0.55, 0.35, 1.0)
## Night-time sky colors.
const NIGHT_SKY: Color = Color(0.04, 0.04, 0.12, 1.0)
const NIGHT_HORIZON: Color = Color(0.15, 0.15, 0.25, 1.0)
const NIGHT_GROUND: Color = Color(0.05, 0.06, 0.08, 1.0)
## Sun color.
const SUN_COLOR: Color = Color(1.0, 0.94, 0.8, 1.0)

## Cloud shader, built inline so no external shader file is needed.
const CLOUD_SHADER: String = """
shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;

uniform vec3 cloud_color : hint_color = vec3(1.0, 1.0, 1.0);
uniform float cloud_density = 0.5;
uniform float cloud_scale = 0.06;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	vec2 shift = vec2(100.0, 133.0);
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.02 + shift;
		a *= 0.53;
	}
	return v;
}

void fragment() {
	vec2 uv = UV * cloud_scale;
	float c = fbm(uv);
	float dens = smoothstep(0.30, 0.75, c) * cloud_density;
	ALBEDO = cloud_color;
	ALPHA = dens;
}
"""

var sun: DirectionalLight3D
var environment_node: WorldEnvironment
var env_resource: Environment
var sky_material: ProceduralSkyMaterial
var cloud_dome: MeshInstance3D
var cloud_material: ShaderMaterial
var _initialized: bool = false

func _ready() -> void:
	if _initialized:
		return
	_initialized = true

	_add_sun()
	_add_environment()
	_add_cloud_dome()

	_update_lighting()
	_update_fog()

func _add_sun() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	add_child(sun)

func _add_environment() -> void:
	environment_node = WorldEnvironment.new()
	environment_node.name = "WorldEnvironment"
	add_child(environment_node)

	env_resource = Environment.new()
	env_resource.background_mode = Environment.BG_SKY
	env_resource.fog_enabled = true
	env_resource.fog_color = fog_color
	env_resource.fog_light_color = Color(1.0, 0.72, 0.45, 1.0)
	env_resource.fog_light_energy = 1.0
	env_resource.fog_density = 0.0022
	env_resource.fog_aerial_perspective = 0.42
	env_resource.fog_sky_affect = 0.2
	env_resource.fog_depth = 250.0
	env_resource.fog_depth_begin = 20.0

	sky_material = ProceduralSkyMaterial.new()
	sky_material.use_sun_direction = true
	var sky_resource := Sky.new()
	sky_resource.sky_material = sky_material
	env_resource.sky = sky_resource

	environment_node.environment = env_resource

func _add_cloud_dome() -> void:
	cloud_dome = MeshInstance3D.new()
	cloud_dome.name = "CloudDome"
	cloud_dome.render_priority = -1
	var mesh = SphereMesh.new()
	mesh.radius = 1200.0
	mesh.height = 1200.0
	mesh.radial_segments = 64
	mesh.rings = 32
	cloud_dome.mesh = mesh

	cloud_material = ShaderMaterial.new()
	cloud_material.shader = _make_shader()
	cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_material.set_shader_parameter("cloud_density", cloud_density)
	cloud_material.set_shader_parameter("cloud_color", fog_color.clamp() * 0.9 + Color(0.1, 0.1, 0.1))
	cloud_dome.material_override = cloud_material

	add_child(cloud_dome)

func _make_shader() -> Shader:
	var shader = Shader.new()
	shader.code = CLOUD_SHADER
	return shader

func _update_lighting() -> void:
	if sun == null or sky_material == null:
		return

	# Aim the light from the sun position toward the scene center.
	var angle: float = sun_elevation * PI * 0.5
	var sun_dir: Vector3 = Vector3(0.0, sin(angle), -cos(angle)).normalized()
	sun.position = sun_dir * 2000.0
	sun.look_at(Vector3.ZERO, Vector3.UP)

	# Blend sky colors between night and day by elevation.
	sky_material.sky_color = NIGHT_SKY.lerp(DAY_SKY, sun_elevation)
	sky_material.horizon_color = NIGHT_HORIZON.lerp(DAY_HORIZON, sun_elevation)
	sky_material.ground_color = NIGHT_GROUND.lerp(DAY_GROUND, sun_elevation)
	sky_material.sun_color = SUN_COLOR
	sky_material.sun_scale = 0.5
	sky_material.sky_glow = 0.5
	sky_material.horizon_glow = 0.4

func _update_fog() -> void:
	if env_resource != null:
		env_resource.fog_color = fog_color
		env_resource.fog_light_color = Color(1.0, 0.72, 0.45, 1.0)
