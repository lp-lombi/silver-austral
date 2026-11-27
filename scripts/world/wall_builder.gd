extends Node2D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")
const FireLightScript = preload("res://scripts/world/fire_light.gd")

const WALL_THICKNESS := WorldDimensions.TILE_SIZE * 0.5
const WALL_COLOR := Color(0.25, 0.22, 0.18)
const WALL_TOP_COLOR := Color(0.58, 0.47, 0.34)
const SHADOW_GROUP_ID_META := "shadow_group_id"
const HEIGHT_TILES_META := "height_tiles"
const POINT_LIGHT_SHADOW_MASK := 2
const FIRE_LIGHT_SHADOW_MASK := 4
const WALL_Z_INDEX := 2

var _walls: Dictionary = {}
var _preview: Node2D
var _preview_side: Polygon2D
var _preview_top: Polygon2D
var _hint: Label
var _vertical := false
var _hovered_cell := Vector2i.ZERO
var _can_place := false


func _ready() -> void:
	_create_preview()
	_create_hint()
	_update_preview()


func _process(_delta: float) -> void:
	_update_preview()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_vertical = not _vertical
		_update_preview()
		get_viewport().set_input_as_handled()
		return

	if event is not InputEventMouseButton or not event.pressed:
		return

	_update_preview()
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if _can_place:
				_place_wall(_hovered_cell)
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_RIGHT when event.shift_pressed:
			_remove_wall(_hovered_cell)
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_RIGHT:
			_place_fire(get_global_mouse_position())
			get_viewport().set_input_as_handled()


func _create_preview() -> void:
	_preview = Node2D.new()
	_preview.name = "WallPlacementPreview"
	_preview.z_index = WALL_Z_INDEX + 1
	add_child(_preview)

	_preview_side = Polygon2D.new()
	_preview_side.polygon = _wall_side_polygon()
	_preview_side.light_mask = WorldDimensions.ALL_LIGHTS_MASK
	_preview.add_child(_preview_side)

	_preview_top = Polygon2D.new()
	_preview_top.position = Vector2(
		0.0,
		-_projected_wall_height()
	)
	_preview_top.polygon = _rectangle_polygon(Vector2(
		WorldDimensions.TILE_SIZE,
		WALL_THICKNESS
	))
	_preview_top.light_mask = WorldDimensions.ALL_LIGHTS_MASK
	_preview.add_child(_preview_top)


func _create_hint() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "WallBuildingControls"
	ui_layer.layer = 90
	add_child(ui_layer)

	_hint = Label.new()
	_hint.text = "Pared: clic izq. | R girar\nFuego: clic der. | Quitar pared: Shift + clic der."
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 12.0
	_hint.offset_top = -34.0
	_hint.offset_right = 540.0
	_hint.offset_bottom = -10.0
	_hint.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	_hint.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_hint.add_theme_constant_override("shadow_offset_x", 1)
	_hint.add_theme_constant_override("shadow_offset_y", 1)
	ui_layer.add_child(_hint)


func _update_preview() -> void:
	var mouse_position := get_global_mouse_position()
	_hovered_cell = Vector2i(
		roundi(mouse_position.x / WorldDimensions.TILE_SIZE),
		roundi(mouse_position.y / WorldDimensions.TILE_SIZE)
	)
	var snapped_position := Vector2(_hovered_cell) * WorldDimensions.TILE_SIZE
	var rotation_angle := PI / 2.0 if _vertical else 0.0
	_preview.position = snapped_position
	_preview.rotation = rotation_angle
	_can_place = not _walls.has(_hovered_cell) and not _overlaps_player(
		snapped_position,
		rotation_angle
	)

	var preview_color := Color(0.3, 0.85, 0.45, 0.55)
	if not _can_place:
		preview_color = Color(0.9, 0.2, 0.18, 0.6)
	_preview_side.color = preview_color
	_preview_top.color = Color(0.78, 0.66, 0.46, 0.65) if _can_place else preview_color


func _overlaps_player(wall_position: Vector2, rotation_angle: float) -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return false

	var player_offset := (player.global_position - wall_position).rotated(-rotation_angle)
	var half_width := WorldDimensions.TILE_SIZE * 0.5
	var half_thickness := WALL_THICKNESS * 0.5
	return (
		absf(player_offset.x) < half_width + 10.0
		and absf(player_offset.y) < half_thickness + 10.0
	)


func _place_wall(cell: Vector2i) -> void:
	var wall := Node2D.new()
	wall.name = "Wall_%d_%d" % [cell.x, cell.y]
	wall.position = Vector2(cell) * WorldDimensions.TILE_SIZE
	wall.rotation = PI / 2.0 if _vertical else 0.0

	var body := StaticBody2D.new()
	body.collision_layer = 1
	var collision_shape := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(WorldDimensions.TILE_SIZE, WALL_THICKNESS)
	collision_shape.shape = shape
	body.add_child(collision_shape)
	wall.add_child(body)

	var side := Polygon2D.new()
	side.polygon = _wall_side_polygon()
	side.color = WALL_COLOR
	side.z_index = WALL_Z_INDEX
	side.light_mask = WorldDimensions.ALL_LIGHTS_MASK
	wall.add_child(side)

	var top := Polygon2D.new()
	top.position = Vector2(0.0, -_projected_wall_height())
	top.polygon = _rectangle_polygon(Vector2(
		WorldDimensions.TILE_SIZE,
		WALL_THICKNESS
	))
	top.color = WALL_TOP_COLOR
	top.z_index = WALL_Z_INDEX
	top.light_mask = WorldDimensions.ALL_LIGHTS_MASK
	wall.add_child(top)

	var occluder_polygon := OccluderPolygon2D.new()
	occluder_polygon.polygon = _wall_side_polygon()
	var occluder := LightOccluder2D.new()
	occluder.occluder = occluder_polygon
	occluder.occluder_light_mask = (
		POINT_LIGHT_SHADOW_MASK
		| FIRE_LIGHT_SHADOW_MASK
		| WorldDimensions.PERSPECTIVE_SHADOW_MASK
	)
	occluder.set_meta(HEIGHT_TILES_META, WorldDimensions.STANDARD_BLOCK_HEIGHT_TILES)
	occluder.add_to_group("directional_shadow_casters")
	wall.add_child(occluder)

	add_child(wall)
	_walls[cell] = wall
	_reassign_shadow_groups()
	_refresh_sun_shadows()


func _remove_wall(cell: Vector2i) -> void:
	var wall := _walls.get(cell) as Node2D
	if wall == null:
		return

	_walls.erase(cell)
	wall.queue_free()
	_reassign_shadow_groups()
	_refresh_sun_shadows()


func _place_fire(fire_position: Vector2) -> void:
	var fire := Node2D.new()
	fire.name = "FireLight"
	fire.set_script(FireLightScript)
	fire.position = fire_position
	add_child(fire)


func _reassign_shadow_groups() -> void:
	var visited: Dictionary = {}
	for cell_variant in _walls.keys():
		var start_cell: Vector2i = cell_variant
		if visited.has(start_cell):
			continue

		var cluster_id: int = (_walls[start_cell] as Node).get_instance_id()
		var pending: Array[Vector2i] = [start_cell]
		while not pending.is_empty():
			var cell: Vector2i = pending.pop_back()
			if visited.has(cell):
				continue
			visited[cell] = true
			var wall := _walls[cell] as Node2D
			for child in wall.get_children():
				if child is LightOccluder2D:
					child.set_meta(SHADOW_GROUP_ID_META, cluster_id)

			pending.append_array([
				cell + Vector2i.LEFT,
				cell + Vector2i.RIGHT,
				cell + Vector2i.UP,
				cell + Vector2i.DOWN,
			])
			for index in range(pending.size() - 1, -1, -1):
				if visited.has(pending[index]) or not _walls.has(pending[index]):
					pending.remove_at(index)


func _refresh_sun_shadows() -> void:
	var sun := get_tree().get_first_node_in_group("directional_sun")
	if sun != null:
		sun.call_deferred("refresh_shadows")


func _wall_side_polygon() -> PackedVector2Array:
	var half_width := WorldDimensions.TILE_SIZE * 0.5
	var half_thickness := WALL_THICKNESS * 0.5
	var projected_height := _projected_wall_height()
	return PackedVector2Array([
		Vector2(-half_width, half_thickness),
		Vector2(half_width, half_thickness),
		Vector2(half_width, half_thickness - projected_height),
		Vector2(-half_width, half_thickness - projected_height),
	])


func _rectangle_polygon(size: Vector2) -> PackedVector2Array:
	var half_size := size * 0.5
	return PackedVector2Array([
		Vector2(-half_size.x, -half_size.y),
		Vector2(half_size.x, -half_size.y),
		Vector2(half_size.x, half_size.y),
		Vector2(-half_size.x, half_size.y),
	])


func _projected_wall_height() -> float:
	return (
		WorldDimensions.STANDARD_BLOCK_HEIGHT
		* WorldDimensions.ELEVATION_PROJECTION_SCALE
	)
