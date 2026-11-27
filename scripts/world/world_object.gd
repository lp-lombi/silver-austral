@tool
class_name WorldObject
extends StaticBody2D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")
const PerspectiveLightingShader = preload("res://shaders/perspective_point_light.gdshader")
const MANUAL_OCCLUDER_CIRCLE_SEGMENTS := 64

static var _auto_occluder_pixel_cache: Dictionary = {}

@export_node_path("Sprite2D") var occluder_source_sprite_path: NodePath = ^"Sprite2D"
@export_node_path("LightOccluder2D") var light_occluder_path: NodePath
@export var ground_contact_uv: Vector2 = Vector2(0.5, 1.0):
	set(value):
		ground_contact_uv = value
		if is_node_ready():
			_apply_ground_contact()
			_configure_light_occluder()
@export_group("Sombras de luces puntuales")
@export var generate_occluder_from_alpha := true
@export_range(0.0, 1.0, 0.01) var occluder_alpha_threshold := 0.1
@export_range(0.0, 64.0, 1.0) var occluder_simplify_epsilon := 24.0
@export_range(0.0, 2048.0, 1.0) var local_shadow_radius_px := 20.0:
	set(value):
		local_shadow_radius_px = value
		if is_node_ready():
			_configure_light_occluder()
@export_flags_2d_render var auto_occluder_light_mask: int = (
	WorldDimensions.POINT_LIGHT_MASK | 4
)

var _generated_occluder: OccluderPolygon2D
var _manual_occluder_source: OccluderPolygon2D
var _clipped_manual_occluder: OccluderPolygon2D
var _perspective_lighting_material: ShaderMaterial


func _ready() -> void:
	set_notify_transform(true)
	z_as_relative = false
	_update_depth_sort()
	_apply_ground_contact()
	_configure_light_occluder()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_update_depth_sort()


func _on_ground_contact_changed() -> void:
	pass


func _apply_ground_contact() -> void:
	var source_sprite := _get_source_sprite()
	if source_sprite == null:
		return

	var source_texture := _get_diffuse_texture(source_sprite.texture)
	if source_texture == null:
		return

	var texture_size := Vector2(source_texture.get_size())
	var sprite_origin := source_sprite.offset
	if source_sprite.centered:
		sprite_origin -= texture_size * 0.5

	var contact_in_sprite := sprite_origin + ground_contact_uv * texture_size
	var source_parent := source_sprite.get_parent() as Node2D
	if source_parent == null:
		push_error("WorldObject source Sprite2D must have a Node2D parent.")
		return

	var root_origin_in_parent := source_parent.to_local(to_global(Vector2.ZERO))
	source_sprite.position = (
		root_origin_in_parent - source_sprite.transform.basis_xform(contact_in_sprite)
	)
	_update_perspective_lighting(source_sprite, contact_in_sprite)
	_on_ground_contact_changed()


func _update_perspective_lighting(source_sprite: Sprite2D, contact_in_sprite: Vector2) -> void:
	if _perspective_lighting_material == null:
		var existing_material := source_sprite.material as ShaderMaterial
		if existing_material != null and existing_material.shader == PerspectiveLightingShader:
			_perspective_lighting_material = existing_material.duplicate() as ShaderMaterial
		else:
			_perspective_lighting_material = ShaderMaterial.new()
			_perspective_lighting_material.shader = PerspectiveLightingShader
		source_sprite.material = _perspective_lighting_material

	_perspective_lighting_material.set_shader_parameter(
		"ground_contact_local",
		contact_in_sprite
	)
	source_sprite.light_mask = (
		(source_sprite.light_mask & ~WorldDimensions.POINT_LIGHT_MASK)
		| WorldDimensions.PERSPECTIVE_POINT_LIGHT_MASK
	)


func _update_depth_sort() -> void:
	z_index = WorldDimensions.depth_sort_z_index(global_position.y)


func _configure_light_occluder() -> void:
	var light_occluder := _get_light_occluder()
	if light_occluder == null:
		if generate_occluder_from_alpha:
			push_error("WorldObject requires a LightOccluder2D for automatic occlusion.")
		return

	if (
		light_occluder.occluder != null
		and light_occluder.occluder != _generated_occluder
		and light_occluder.occluder != _clipped_manual_occluder
		and light_occluder.occluder.polygon.size() >= 3
	):
		_manual_occluder_source = light_occluder.occluder

	if _manual_occluder_source != null:
		_apply_manual_occluder_radius(light_occluder)
		return

	if not generate_occluder_from_alpha:
		if light_occluder.occluder == _generated_occluder:
			light_occluder.occluder = null
			_generated_occluder = null
		return

	var source_sprite := _get_source_sprite()
	if source_sprite == null or source_sprite.texture == null:
		push_error("WorldObject needs a Sprite2D texture to generate its occluder.")
		return

	var source_texture := _get_diffuse_texture(source_sprite.texture)
	if source_texture == null:
		push_error("WorldObject source texture has no diffuse image.")
		return

	var pixel_polygon := _get_cached_alpha_polygon(source_texture)
	if pixel_polygon.size() < 3:
		push_error("WorldObject could not generate an occluder from the texture alpha.")
		return

	light_occluder.position = Vector2.ZERO
	var polygon := PackedVector2Array()
	var texture_size := Vector2(source_texture.get_size())
	var sprite_origin := source_sprite.offset
	if source_sprite.centered:
		sprite_origin -= texture_size * 0.5

	for pixel_point in pixel_polygon:
		var point_in_sprite := sprite_origin + pixel_point
		if source_sprite.flip_h:
			point_in_sprite.x = sprite_origin.x + texture_size.x - pixel_point.x
		if source_sprite.flip_v:
			point_in_sprite.y = sprite_origin.y + texture_size.y - pixel_point.y
		polygon.append(light_occluder.to_local(source_sprite.to_global(point_in_sprite)))

	var occluder_polygon := OccluderPolygon2D.new()
	occluder_polygon.polygon = polygon
	light_occluder.occluder = occluder_polygon
	light_occluder.occluder_light_mask = auto_occluder_light_mask
	_generated_occluder = occluder_polygon


func _apply_manual_occluder_radius(light_occluder: LightOccluder2D) -> void:
	if local_shadow_radius_px <= 0.0:
		light_occluder.occluder = _manual_occluder_source
		_clipped_manual_occluder = null
		return

	var source_sprite := _get_source_sprite()
	if source_sprite == null:
		return
	var source_texture := _get_diffuse_texture(source_sprite.texture)
	if source_texture == null:
		push_error("WorldObject source Sprite2D has no diffuse texture.")
		return

	var contact_in_sprite := _get_ground_contact_in_sprite(source_sprite, source_texture)
	var polygon_in_sprite := PackedVector2Array()
	for point in _manual_occluder_source.polygon:
		polygon_in_sprite.append(
			source_sprite.to_local(light_occluder.to_global(point))
		)

	var clipped_polygon := _clip_polygon_to_circle(
		polygon_in_sprite,
		contact_in_sprite,
		local_shadow_radius_px
	)
	var clipped_occluder := _manual_occluder_source.duplicate() as OccluderPolygon2D
	if clipped_occluder == null:
		push_error("WorldObject could not duplicate its manual occluder.")
		return

	var clipped_points := PackedVector2Array()
	for point in clipped_polygon:
		clipped_points.append(
			light_occluder.to_local(source_sprite.to_global(point))
		)
	clipped_occluder.polygon = clipped_points
	light_occluder.occluder = clipped_occluder
	_clipped_manual_occluder = clipped_occluder


func _get_ground_contact_in_sprite(
	source_sprite: Sprite2D,
	source_texture: Texture2D
) -> Vector2:
	var texture_size := Vector2(source_texture.get_size())
	var sprite_origin := source_sprite.offset
	if source_sprite.centered:
		sprite_origin -= texture_size * 0.5
	return sprite_origin + ground_contact_uv * texture_size


func _clip_polygon_to_circle(
	polygon: PackedVector2Array,
	center: Vector2,
	radius: float
) -> PackedVector2Array:
	var clipped := polygon
	for edge_index in range(MANUAL_OCCLUDER_CIRCLE_SEGMENTS):
		if clipped.is_empty():
			return clipped

		var start_angle := TAU * float(edge_index) / MANUAL_OCCLUDER_CIRCLE_SEGMENTS
		var end_angle := TAU * float(edge_index + 1) / MANUAL_OCCLUDER_CIRCLE_SEGMENTS
		var edge_start := center + Vector2(cos(start_angle), sin(start_angle)) * radius
		var edge_end := center + Vector2(cos(end_angle), sin(end_angle)) * radius
		var edge := edge_end - edge_start
		var input := clipped
		clipped = PackedVector2Array()
		var previous := input[input.size() - 1]
		var previous_inside := _cross(edge, previous - edge_start) >= -0.0001

		for current in input:
			var current_inside := _cross(edge, current - edge_start) >= -0.0001
			if current_inside != previous_inside:
				var direction := current - previous
				var denominator := _cross(direction, edge)
				if not is_zero_approx(denominator):
					var fraction := _cross(edge_start - previous, edge) / denominator
					clipped.append(previous + direction * fraction)
			if current_inside:
				clipped.append(current)
			previous = current
			previous_inside = current_inside

	return clipped


static func _cross(first: Vector2, second: Vector2) -> float:
	return first.x * second.y - first.y * second.x


func _get_source_sprite() -> Sprite2D:
	if not occluder_source_sprite_path.is_empty():
		var node := get_node_or_null(occluder_source_sprite_path)
		if node == null:
			push_error("WorldObject source Sprite2D path does not resolve.")
			return null
		var source_sprite := node as Sprite2D
		if source_sprite == null:
			push_error("WorldObject source node must be a Sprite2D.")
		return source_sprite

	for child in get_children():
		if child is Sprite2D:
			return child as Sprite2D
	return null


func _get_light_occluder() -> LightOccluder2D:
	if not light_occluder_path.is_empty():
		var node := get_node_or_null(light_occluder_path)
		if node == null:
			push_error("WorldObject LightOccluder2D path does not resolve.")
			return null
		var light_occluder := node as LightOccluder2D
		if light_occluder == null:
			push_error("WorldObject occluder node must be a LightOccluder2D.")
		return light_occluder

	for child in get_children():
		if child is LightOccluder2D:
			return child as LightOccluder2D

	if not generate_occluder_from_alpha:
		return null

	var generated_occluder := LightOccluder2D.new()
	generated_occluder.name = "AutoLightOccluder"
	add_child(generated_occluder)
	if Engine.is_editor_hint():
		generated_occluder.owner = get_tree().edited_scene_root
	return generated_occluder


func _get_cached_alpha_polygon(source_texture: Texture2D) -> PackedVector2Array:
	var texture_size := source_texture.get_size()
	var cache_key := "%d:%d:%d:%.3f:%.1f:%.1f:%.4f:%.4f" % [
		source_texture.get_instance_id(),
		texture_size.x,
		texture_size.y,
		occluder_alpha_threshold,
		occluder_simplify_epsilon,
		local_shadow_radius_px,
		ground_contact_uv.x,
		ground_contact_uv.y,
	]
	if WorldObject._auto_occluder_pixel_cache.has(cache_key):
		return WorldObject._auto_occluder_pixel_cache[cache_key]

	var image := source_texture.get_image()
	if image.is_empty():
		push_error("WorldObject source texture has no readable image data.")
		return PackedVector2Array()

	var alpha_bitmap := BitMap.new()
	alpha_bitmap.create_from_image_alpha(image, occluder_alpha_threshold)
	var contact_px := Vector2(texture_size) * ground_contact_uv
	if local_shadow_radius_px > 0.0:
		var radius_squared := local_shadow_radius_px * local_shadow_radius_px
		for y in range(texture_size.y):
			for x in range(texture_size.x):
				var dx := float(x) - contact_px.x
				var dy := float(y) - contact_px.y
				if (
					alpha_bitmap.get_bit(x, y)
					and dx * dx + dy * dy > radius_squared
				):
					alpha_bitmap.set_bit(x, y, false)

	var outlines := alpha_bitmap.opaque_to_polygons(
		Rect2i(0, 0, texture_size.x, texture_size.y),
		occluder_simplify_epsilon
	)
	var largest_polygon := PackedVector2Array()
	var largest_area := 0.0
	for outline in outlines:
		if outline.size() < 3:
			continue
		var area := _polygon_area(outline)
		if area > largest_area:
			largest_polygon = outline
			largest_area = area

	WorldObject._auto_occluder_pixel_cache[cache_key] = largest_polygon
	return largest_polygon


func _get_diffuse_texture(texture: Texture2D) -> Texture2D:
	if texture is CanvasTexture:
		return (texture as CanvasTexture).diffuse_texture
	return texture


static func _polygon_area(points: PackedVector2Array) -> float:
	var doubled_area := 0.0
	for index in range(points.size()):
		var current := points[index]
		var next := points[(index + 1) % points.size()]
		doubled_area += current.x * next.y - next.x * current.y
	return absf(doubled_area) * 0.5
