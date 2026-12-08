extends Node3D

var _light: OmniLight3D
var _outer_flame: MeshInstance3D
var _inner_flame: MeshInstance3D
var _elapsed := 0.0
var _phase := 0.0


func _ready() -> void:
	_phase = float(get_instance_id() % 997) / 997.0 * TAU
	_create_logs()
	_create_flames()
	_create_light()


func _process(delta: float) -> void:
	_elapsed += delta
	var flicker := (
		0.82
		+ 0.12 * sin(_elapsed * 13.0 + _phase)
		+ 0.06 * sin(_elapsed * 21.0 + _phase * 1.7)
	)
	_light.light_energy = 2.2 * flicker
	_outer_flame.scale = Vector3(
		0.34 + 0.03 * sin(_elapsed * 9.0 + _phase),
		0.62 + 0.12 * sin(_elapsed * 12.0 + _phase),
		0.34 + 0.03 * sin(_elapsed * 9.0 + _phase)
	)
	_inner_flame.position.x = sin(_elapsed * 11.0 + _phase) * 0.04


func _create_logs() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.24, 0.14, 0.08)

	for index in range(2):
		var log := MeshInstance3D.new()
		log.name = "Log_%d" % index
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.9, 0.16, 0.2)
		mesh.material = material
		log.mesh = mesh
		log.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		log.position = Vector3(0.0, 0.1, 0.0)
		log.rotation.y = -0.5 if index == 0 else 0.5
		add_child(log)


func _create_flames() -> void:
	var outer_material := StandardMaterial3D.new()
	outer_material.albedo_color = Color(0.96, 0.22, 0.025)
	outer_material.emission_enabled = true
	outer_material.emission = Color(0.95, 0.12, 0.01)
	outer_material.emission_energy_multiplier = 1.4
	_outer_flame = _create_flame_mesh("OuterFlame", outer_material)
	_outer_flame.position.y = 0.54

	var inner_material := StandardMaterial3D.new()
	inner_material.albedo_color = Color(1.0, 0.66, 0.12)
	inner_material.emission_enabled = true
	inner_material.emission = Color(1.0, 0.42, 0.05)
	inner_material.emission_energy_multiplier = 1.8
	_inner_flame = _create_flame_mesh("InnerFlame", inner_material)
	_inner_flame.scale = Vector3(0.22, 0.4, 0.22)
	_inner_flame.position = Vector3(0.0, 0.42, 0.0)


func _create_flame_mesh(
	flame_name: String,
	material: StandardMaterial3D
) -> MeshInstance3D:
	var flame := MeshInstance3D.new()
	flame.name = flame_name
	var mesh := SphereMesh.new()
	mesh.material = material
	flame.mesh = mesh
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	return flame


func _create_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "FirePointLight"
	_light.position = Vector3(0.0, 1.55, 0.0)
	_light.light_color = Color(1.0, 0.43, 0.16)
	_light.light_energy = 2.2
	_light.omni_range = 9.0
	_light.shadow_enabled = true
	add_child(_light)
