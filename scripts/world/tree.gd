@tool
extends "res://scripts/world/world_object.gd"

const TreeTexture = preload("res://assets/arbol1.png")

const TREE_HEIGHT_TILES := 12.0
const TREE_SUN_SHADOW_GROUP := "tree_sun_shadow_casters"

@onready var _shadow_pivot: Node2D = $TreeSunShadow
@onready var _shadow_sprite: Sprite2D = $TreeSunShadow/ShadowSprite
@onready var _tree_sprite: Sprite2D = $TreeSprite


func _ready() -> void:
	super._ready()
	_tree_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if Engine.is_editor_hint():
		return

	collision_layer = 1
	collision_mask = 1
	light_mask = WorldDimensions.ALL_LIGHTS_MASK
	add_to_group(TREE_SUN_SHADOW_GROUP)
	set_meta("height_tiles", TREE_HEIGHT_TILES * scale.x)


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
		_tree_sprite.z_as_relative = true
		_tree_sprite.z_index = 1
		return

	var local_direction := global_transform.basis_xform_inv(shadow_direction).normalized()
	_shadow_pivot.rotation = Vector2.UP.angle_to(local_direction)

	var tree_scale := maxf(absf(global_scale.x), 0.001)
	var projected_scale_y := (
		WorldDimensions.TREE_ASSET_SCALE
		+ shadow_length / (float(TreeTexture.get_height()) * tree_scale)
	)
	_shadow_sprite.scale = Vector2(WorldDimensions.TREE_ASSET_SCALE, projected_scale_y)
	var shadow_extent := (
		shadow_length
		+ float(TreeTexture.get_height())
			* WorldDimensions.TREE_ASSET_SCALE
			* tree_scale
	)
	var shadow_end_y := global_position.y + shadow_direction.y * shadow_extent
	_shadow_pivot.z_index = (
		WorldDimensions.depth_sort_z_index(maxf(global_position.y, shadow_end_y)) + 1
	)
	_tree_sprite.z_as_relative = false
	_tree_sprite.z_index = _shadow_pivot.z_index + 1
	_position_shadow_sprite()
	_shadow_sprite.self_modulate = Color(1.0, 1.0, 1.0, opacity)


func _on_ground_contact_changed() -> void:
	_position_shadow_sprite()


func _position_shadow_sprite() -> void:
	var shadow_sprite := get_node_or_null("TreeSunShadow/ShadowSprite") as Sprite2D
	if shadow_sprite == null:
		return

	var contact_px := ground_contact_uv * Vector2(TreeTexture.get_size())
	shadow_sprite.position = Vector2(
		-contact_px.x * WorldDimensions.TREE_ASSET_SCALE,
		-contact_px.y * shadow_sprite.scale.y
	)
