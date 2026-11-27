extends Node2D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")

@export_range(1, 4, 1) var wall_height_tiles: int = WorldDimensions.STANDARD_BLOCK_HEIGHT_TILES

const ROOM_SIZE := Vector2(10.0, 8.0) * WorldDimensions.TILE_SIZE
const WALL_THICKNESS := WorldDimensions.TILE_SIZE * 0.5
const DOORWAY_WIDTH := WorldDimensions.TILE_SIZE * 2.0
const ROOF_COLOR := Color(0.43, 0.28, 0.20)
const FLOOR_COLOR := Color(0.48, 0.38, 0.25)
const WALL_COLOR := Color(0.25, 0.22, 0.18)
const BACK_WALL_COLOR := Color(0.34, 0.29, 0.23)
const WALL_TOP_COLOR := Color(0.58, 0.47, 0.34)
const FRONT_WALL_Z_INDEX := 1
const ROOF_Z_INDEX := 2
const FIRE_LIGHT_SHADOW_MASK := 4
const WALL_LIGHT_SHADOW_MASK := (
	WorldDimensions.POINT_LIGHT_MASK
	| FIRE_LIGHT_SHADOW_MASK
	| WorldDimensions.PERSPECTIVE_SHADOW_MASK
)

var roof: Polygon2D


func _ready() -> void:
	light_mask = WorldDimensions.ALL_LIGHTS_MASK
	queue_redraw()
	_build_walls()
	_build_roof()
	_build_interior_area()
	_build_interior_light()


func _draw() -> void:
	var half_size := ROOM_SIZE / 2.0
	var projected_height := _projected_wall_height()

	draw_rect(
		Rect2(
			-half_size.x,
			-half_size.y - projected_height,
			ROOM_SIZE.x,
			projected_height
		),
		BACK_WALL_COLOR
	)
	draw_rect(
		Rect2(-half_size.x, -half_size.y - projected_height, WALL_THICKNESS, ROOM_SIZE.y),
		WALL_COLOR
	)
	draw_rect(
		Rect2(half_size.x - WALL_THICKNESS, -half_size.y - projected_height,
			WALL_THICKNESS, ROOM_SIZE.y),
		WALL_COLOR
	)
	draw_rect(
		Rect2(-half_size.x, -half_size.y - projected_height, ROOM_SIZE.x, WALL_THICKNESS),
		WALL_TOP_COLOR
	)
	draw_rect(
		Rect2(-half_size.x, -half_size.y, ROOM_SIZE.x, WALL_THICKNESS),
		WALL_TOP_COLOR
	)
	draw_rect(
		Rect2(-half_size.x, -half_size.y, WALL_THICKNESS, ROOM_SIZE.y),
		WALL_TOP_COLOR
	)
	draw_rect(
		Rect2(half_size.x - WALL_THICKNESS, -half_size.y,
			WALL_THICKNESS, ROOM_SIZE.y),
		WALL_TOP_COLOR
	)
	draw_rect(
		Rect2(-half_size.x + WALL_THICKNESS, -half_size.y + WALL_THICKNESS,
			ROOM_SIZE.x - WALL_THICKNESS * 2.0, ROOM_SIZE.y - WALL_THICKNESS * 2.0),
		FLOOR_COLOR
	)


func _build_walls() -> void:
	var half_size := ROOM_SIZE / 2.0
	var projected_height := _projected_wall_height()

	_add_wall(
		Vector2(0.0, -half_size.y + WALL_THICKNESS / 2.0),
		Vector2(ROOM_SIZE.x, WALL_THICKNESS)
	)
	_add_wall(
		Vector2(-half_size.x + WALL_THICKNESS / 2.0, 0.0),
		Vector2(WALL_THICKNESS, ROOM_SIZE.y)
	)
	_add_wall(
		Vector2(half_size.x - WALL_THICKNESS / 2.0, 0.0),
		Vector2(WALL_THICKNESS, ROOM_SIZE.y)
	)
	_add_light_occluder(PackedVector2Array([
		Vector2(-half_size.x, -half_size.y - projected_height),
		Vector2(half_size.x, -half_size.y - projected_height),
		Vector2(half_size.x, -half_size.y),
		Vector2(-half_size.x, -half_size.y),
	]))
	_add_light_occluder(PackedVector2Array([
		Vector2(-half_size.x, -half_size.y - projected_height),
		Vector2(-half_size.x + WALL_THICKNESS, -half_size.y - projected_height),
		Vector2(-half_size.x + WALL_THICKNESS, half_size.y - projected_height),
		Vector2(-half_size.x, half_size.y - projected_height),
	]))
	_add_light_occluder(PackedVector2Array([
		Vector2(half_size.x - WALL_THICKNESS, -half_size.y - projected_height),
		Vector2(half_size.x, -half_size.y - projected_height),
		Vector2(half_size.x, half_size.y - projected_height),
		Vector2(half_size.x - WALL_THICKNESS, half_size.y - projected_height),
	]))

	var segment_width := (ROOM_SIZE.x - DOORWAY_WIDTH) / 2.0
	var segment_offset := DOORWAY_WIDTH / 2.0 + segment_width / 2.0
	var bottom_y := half_size.y - WALL_THICKNESS / 2.0
	_add_wall(
		Vector2(-segment_offset, bottom_y),
		Vector2(segment_width, WALL_THICKNESS),
		true
	)
	_add_wall(
		Vector2(segment_offset, bottom_y),
		Vector2(segment_width, WALL_THICKNESS),
		true
	)


func _add_wall(wall_position: Vector2, wall_size: Vector2, draw_in_front: bool = false) -> void:
	var wall := StaticBody2D.new()
	wall.position = wall_position
	wall.collision_layer = 1

	var shape := RectangleShape2D.new()
	shape.size = wall_size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	wall.add_child(collision)
	add_child(wall)

	if draw_in_front:
		var front_wall := Polygon2D.new()
		front_wall.position = wall_position
		var half_wall := wall_size / 2.0
		var projected_height := _projected_wall_height()
		front_wall.polygon = PackedVector2Array([
			Vector2(-half_wall.x, half_wall.y),
			Vector2(half_wall.x, half_wall.y),
			Vector2(half_wall.x, half_wall.y - projected_height),
			Vector2(-half_wall.x, half_wall.y - projected_height),
		])
		front_wall.color = WALL_COLOR
		front_wall.z_index = FRONT_WALL_Z_INDEX
		front_wall.light_mask = WorldDimensions.ALL_LIGHTS_MASK
		add_child(front_wall)
		_add_light_occluder(front_wall.polygon, wall_position)

		var front_wall_top := Polygon2D.new()
		front_wall_top.position = wall_position + Vector2(0.0, -projected_height)
		front_wall_top.polygon = _rectangle_polygon(wall_size)
		front_wall_top.color = WALL_TOP_COLOR
		front_wall_top.z_index = FRONT_WALL_Z_INDEX
		front_wall_top.light_mask = WorldDimensions.ALL_LIGHTS_MASK
		add_child(front_wall_top)


func _add_light_occluder(
	points: PackedVector2Array,
	occluder_position: Vector2 = Vector2.ZERO,
	light_mask: int = WALL_LIGHT_SHADOW_MASK
) -> void:
	var polygon := OccluderPolygon2D.new()
	polygon.polygon = points

	var occluder := LightOccluder2D.new()
	occluder.position = occluder_position
	occluder.occluder = polygon
	occluder.set_meta("height_tiles", wall_height_tiles)
	occluder.set_meta("shadow_group_id", get_instance_id())
	occluder.occluder_light_mask = light_mask
	occluder.add_to_group("directional_shadow_casters")
	add_child(occluder)


func _build_roof() -> void:
	roof = Polygon2D.new()
	var half_size := ROOM_SIZE / 2.0 + Vector2(5.0, 5.0)
	roof.polygon = PackedVector2Array([
		Vector2(-half_size.x, -half_size.y),
		Vector2(half_size.x, -half_size.y),
		Vector2(half_size.x, half_size.y),
		Vector2(-half_size.x, half_size.y),
	])
	roof.color = ROOF_COLOR
	roof.z_index = ROOF_Z_INDEX
	roof.light_mask = WorldDimensions.SUN_LIGHT_MASK
	roof.position = Vector2(0.0, -_projected_wall_height())
	add_child(roof)
	_add_light_occluder(
		roof.polygon,
		roof.position,
		FIRE_LIGHT_SHADOW_MASK | WorldDimensions.PERSPECTIVE_SHADOW_MASK
	)


func _build_interior_light() -> void:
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

	var light := PointLight2D.new()
	light.name = "InteriorPointLight"
	light.position = Vector2.ZERO
	light.texture = light_texture
	light.texture_scale = 2.0
	light.color = Color(1.0, 0.72, 0.44)
	light.energy = 1.5
	light.height = 0.7
	light.range_item_cull_mask = WorldDimensions.POINT_LIGHT_MASK
	light.shadow_enabled = true
	light.shadow_color = Color(0.02, 0.03, 0.06, 0.65)
	light.shadow_item_cull_mask = WorldDimensions.POINT_LIGHT_MASK
	add_child(light)

	var perspective_light := light.duplicate() as PointLight2D
	perspective_light.name = "PerspectiveInteriorPointLight"
	perspective_light.range_item_cull_mask = (
		WorldDimensions.PERSPECTIVE_POINT_LIGHT_MASK
	)
	perspective_light.shadow_item_cull_mask = (
		WorldDimensions.PERSPECTIVE_SHADOW_MASK
	)
	add_child(perspective_light)


func _build_interior_area() -> void:
	var interior_area := Area2D.new()
	interior_area.collision_layer = 0
	interior_area.collision_mask = 1

	var shape := RectangleShape2D.new()
	shape.size = ROOM_SIZE - Vector2(32.0, 32.0)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	interior_area.add_child(collision)
	interior_area.body_entered.connect(_on_body_entered)
	interior_area.body_exited.connect(_on_body_exited)
	add_child(interior_area)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_set_roof_alpha(0.24)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_set_roof_alpha(1.0)


func _set_roof_alpha(alpha: float) -> void:
	roof.modulate = Color(1.0, 1.0, 1.0, alpha)


func _rectangle_polygon(size: Vector2) -> PackedVector2Array:
	var half_size := size / 2.0
	return PackedVector2Array([
		Vector2(-half_size.x, -half_size.y),
		Vector2(half_size.x, -half_size.y),
		Vector2(half_size.x, half_size.y),
		Vector2(-half_size.x, half_size.y),
	])


func _projected_wall_height() -> float:
	return (
		float(wall_height_tiles)
		* WorldDimensions.TILE_SIZE
		* WorldDimensions.ELEVATION_PROJECTION_SCALE
	)
