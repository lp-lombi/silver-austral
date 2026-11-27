extends StaticBody2D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")
const TreeTexture = preload("res://assets/arbol1.png")

const TREE_HEIGHT_TILES := 12.0
const FIRE_LIGHT_SHADOW_MASK := 4
const TREE_SUN_SHADOW_GROUP := "tree_sun_shadow_casters"
const TREE_SHADOW_VERTICAL_CORRECTION := -3.0

@export var shadow_polygons: Array[PackedVector2Array] = []

var _shadow_pivot: Node2D
var _shadow_sprite: Sprite2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	light_mask = WorldDimensions.ALL_LIGHTS_MASK
	add_to_group(TREE_SUN_SHADOW_GROUP)
	set_meta("height_tiles", TREE_HEIGHT_TILES * scale.x)
	_add_sun_shadow_sprite()
	_add_tree_sprite()
	_add_trunk_collision()
	_add_light_occluder()


func update_sun_shadow(
	shadow_direction: Vector2,
	shadow_length: float,
	opacity: float,
	active: bool
) -> void:
	if not is_instance_valid(_shadow_pivot):
		return

	_shadow_pivot.visible = active
	if not active:
		return

	var local_direction := global_transform.basis_xform_inv(shadow_direction).normalized()
	_shadow_pivot.rotation = Vector2.UP.angle_to(local_direction)

	var tree_scale := maxf(absf(global_scale.x), 0.001)
	var projected_scale_y := (
		WorldDimensions.TREE_ASSET_SCALE
		+ shadow_length / (float(TreeTexture.get_height()) * tree_scale)
	)
	_shadow_sprite.scale = Vector2(WorldDimensions.TREE_ASSET_SCALE, projected_scale_y)
	_shadow_sprite.position = Vector2(
		-TreeTexture.get_width() * WorldDimensions.TREE_ASSET_SCALE * 0.5,
		-TreeTexture.get_height() * projected_scale_y
	)
	_shadow_sprite.self_modulate = Color(1.0, 1.0, 1.0, opacity)


func _add_sun_shadow_sprite() -> void:
	_shadow_pivot = Node2D.new()
	_shadow_pivot.name = "TreeSunShadow"
	_shadow_pivot.z_as_relative = false
	_shadow_pivot.z_index = 1
	_shadow_pivot.visible = false
	_shadow_pivot.position.y = TREE_SHADOW_VERTICAL_CORRECTION
	add_child(_shadow_pivot)

	_shadow_sprite = Sprite2D.new()
	_shadow_sprite.name = "ShadowSprite"
	_shadow_sprite.texture = TreeTexture
	_shadow_sprite.centered = false
	_shadow_sprite.modulate = Color(0.0, 0.0, 0.0, 1.0)
	_shadow_sprite.light_mask = 0
	_shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shadow_pivot.add_child(_shadow_sprite)


func _add_tree_sprite() -> void:
	var sprite := Sprite2D.new()
	sprite.name = "TreeSprite"
	sprite.texture = TreeTexture
	sprite.centered = false
	sprite.z_as_relative = false
	sprite.z_index = 1
	sprite.position = Vector2(
		-TreeTexture.get_width() * WorldDimensions.TREE_ASSET_SCALE * 0.5,
		-TreeTexture.get_height() * WorldDimensions.TREE_ASSET_SCALE
	)
	sprite.scale = Vector2.ONE * WorldDimensions.TREE_ASSET_SCALE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.light_mask = WorldDimensions.ALL_LIGHTS_MASK
	add_child(sprite)


func _add_trunk_collision() -> void:
	var collision_shape := CollisionShape2D.new()
	var trunk_shape := CircleShape2D.new()
	trunk_shape.radius = 5.0
	collision_shape.shape = trunk_shape
	add_child(collision_shape)


func _add_light_occluder() -> void:
	if shadow_polygons.is_empty():
		push_error("Tree requires alpha-derived shadow polygons.")
		return

	for shadow_polygon in shadow_polygons:
		if shadow_polygon.size() < 3:
			continue

		var occluder_polygon := OccluderPolygon2D.new()
		occluder_polygon.polygon = shadow_polygon

		var occluder := LightOccluder2D.new()
		occluder.occluder = occluder_polygon
		occluder.occluder_light_mask = (
			WorldDimensions.POINT_LIGHT_MASK | FIRE_LIGHT_SHADOW_MASK
		)
		add_child(occluder)
