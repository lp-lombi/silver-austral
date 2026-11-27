extends Node2D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")
const FIRE_LIGHT_SHADOW_MASK := 4

var _point_light: PointLight2D
var _perspective_point_light: PointLight2D
var _outer_flame: Polygon2D
var _inner_flame: Polygon2D
var _elapsed := 0.0
var _phase := 0.0


func _ready() -> void:
	set_notify_transform(true)
	z_as_relative = false
	_update_depth_sort()
	_phase = float(get_instance_id() % 997) / 997.0 * TAU
	_create_flame()
	_create_light()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_update_depth_sort()


func _process(delta: float) -> void:
	_elapsed += delta
	var flicker := (
		0.78
		+ 0.14 * sin(_elapsed * 13.0 + _phase)
		+ 0.08 * sin(_elapsed * 21.0 + _phase * 1.7)
	)
	_point_light.energy = 1.35 * flicker
	_point_light.position = Vector2(
		sin(_elapsed * 6.0 + _phase) * 2.0,
		-2.0 + cos(_elapsed * 8.0 + _phase) * 1.5
	)
	_perspective_point_light.energy = _point_light.energy
	_perspective_point_light.position = _point_light.position
	_outer_flame.scale = Vector2(
		0.9 + 0.08 * sin(_elapsed * 9.0 + _phase),
		0.9 + 0.2 * sin(_elapsed * 12.0 + _phase)
	)
	_inner_flame.position.x = sin(_elapsed * 11.0 + _phase) * 1.2


func _create_flame() -> void:
	_outer_flame = Polygon2D.new()
	_outer_flame.polygon = PackedVector2Array([
		Vector2(0.0, -13.0),
		Vector2(-2.0, -8.0),
		Vector2(-6.0, -4.0),
		Vector2(-5.0, 1.0),
		Vector2(-2.0, 4.0),
		Vector2(4.0, 3.0),
		Vector2(6.0, -2.0),
		Vector2(3.0, -6.0),
	])
	_outer_flame.color = Color(0.95, 0.24, 0.035, 0.95)
	_outer_flame.z_index = 1
	_outer_flame.light_mask = WorldDimensions.ALL_LIGHTS_MASK
	add_child(_outer_flame)

	_inner_flame = Polygon2D.new()
	_inner_flame.polygon = PackedVector2Array([
		Vector2(0.0, -8.0),
		Vector2(-2.0, -3.0),
		Vector2(-2.5, 1.0),
		Vector2(2.5, 1.0),
		Vector2(2.0, -3.0),
	])
	_inner_flame.color = Color(1.0, 0.72, 0.2, 0.95)
	_inner_flame.z_index = 2
	_inner_flame.light_mask = WorldDimensions.ALL_LIGHTS_MASK
	add_child(_inner_flame)


func _create_light() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))

	var light_texture := GradientTexture2D.new()
	light_texture.gradient = gradient
	light_texture.fill = GradientTexture2D.FILL_RADIAL
	light_texture.fill_from = Vector2(0.5, 0.5)
	light_texture.fill_to = Vector2(1.0, 0.5)
	light_texture.width = 128
	light_texture.height = 128

	_point_light = PointLight2D.new()
	_point_light.name = "FirePointLight"
	_point_light.position = Vector2(0.0, -2.0)
	_point_light.texture = light_texture
	_point_light.texture_scale = 1.65
	_point_light.color = Color(1.0, 0.52, 0.2)
	_point_light.energy = 1.35
	_point_light.height = 0.7
	_point_light.range_item_cull_mask = WorldDimensions.POINT_LIGHT_MASK
	_point_light.shadow_enabled = true
	_point_light.shadow_color = Color(0.02, 0.025, 0.035, 0.7)
	_point_light.shadow_item_cull_mask = FIRE_LIGHT_SHADOW_MASK
	add_child(_point_light)

	_perspective_point_light = _point_light.duplicate() as PointLight2D
	_perspective_point_light.name = "PerspectivePointLight"
	_perspective_point_light.range_item_cull_mask = (
		WorldDimensions.PERSPECTIVE_POINT_LIGHT_MASK
	)
	_perspective_point_light.shadow_item_cull_mask = (
		WorldDimensions.PERSPECTIVE_SHADOW_MASK
	)
	add_child(_perspective_point_light)


func _update_depth_sort() -> void:
	z_index = WorldDimensions.depth_sort_z_index(global_position.y)
