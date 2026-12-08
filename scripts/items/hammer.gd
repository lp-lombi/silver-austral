extends Node3D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")
const FireLightScript = preload("res://scripts/world/fire_light.gd")
const ProceduralWorld = preload("res://scripts/world/procedural_world.gd")
const LanternMesh = preload("res://assets/models/farol.obj")
const ShovelItem = preload("res://scripts/items/shovel.gd")

const WALL_SIZE := Vector3(
	WorldDimensions.TILE_SIZE,
	WorldDimensions.WALL_HEIGHT,
	WorldDimensions.WALL_THICKNESS
)
const TOOL_HAMMER := 0
const TOOL_SHOVEL := 1
const HAMMER_OBJECT_WALL := 0
const HAMMER_OBJECT_FIRE := 1
const HAMMER_OBJECT_LANTERN := 2
const HAMMER_OBJECT_ROOF := 3
const HAMMER_OBJECT_FLOOR := 4
const TERRAIN_SURFACE_Y := 0.04
const ROOF_INSIDE_ALPHA := 0.22
const HAMMER_OBJECT_NAMES := ["Pared", "Fogata", "Farol", "Techo", "Suelo"]
const LANTERN_MODEL_HEIGHT := 15.5
const LANTERN_TARGET_HEIGHT := 0.6
const LANTERN_SCALE := LANTERN_TARGET_HEIGHT / LANTERN_MODEL_HEIGHT
const LANTERN_LIGHT_POSITION := Vector3(5.5, 10.0, 0.0)
const LANTERN_LIGHT_COLOR := Color(1.0, 0.43, 0.16)
const SNAP_DISTANCE := 1.0
const SURFACE_SNAP_DISTANCE := 1.5
const OBJECT_SELECT_DISTANCE := 1.5
const POSITION_KEY_SCALE := 1000.0
const ROOF_TILE_KEY_STEP := roundi(WorldDimensions.TILE_SIZE * POSITION_KEY_SCALE)
const FLOOR_SIZE := Vector3(
	WorldDimensions.TILE_SIZE,
	0.08,
	WorldDimensions.TILE_SIZE
)
const ROOF_SIZE := Vector3(
	WorldDimensions.TILE_SIZE,
	0.2,
	WorldDimensions.TILE_SIZE
)
const FLOOR_Y := 0.03
const ROOF_Y := WorldDimensions.WALL_HEIGHT + 0.05

var _camera: Camera3D
var _terrain_world: ProceduralWorld
var _shovel: ShovelItem
var _preview: MeshInstance3D
var _preview_material: StandardMaterial3D
var _fire_preview: Node3D
var _fire_preview_material: StandardMaterial3D
var _lantern_preview: MeshInstance3D
var _lantern_preview_material: StandardMaterial3D
var _lantern_material: StandardMaterial3D
var _surface_preview: MeshInstance3D
var _surface_preview_mesh: BoxMesh
var _surface_preview_material: StandardMaterial3D
var _hint: Label
var _hammer_button: Button
var _shovel_button: Button
var _placed_objects: Dictionary = {}
var _lanterns: Dictionary = {}
var _floors: Dictionary = {}
var _roofs: Dictionary = {}
var _roof_materials: Dictionary = {}
var _roof_player_overlaps: Dictionary = {}
var _active_tool := TOOL_HAMMER
var _selected_hammer_object := HAMMER_OBJECT_WALL
var _vertical := false
var _hovered_object_key := Vector2i.ZERO
var _hovered_position := Vector3.ZERO
var _placement_position := Vector3.ZERO
var _has_hovered_position := false
var _can_place := false


func _ready() -> void:
	_camera = get_viewport().get_camera_3d()
	if _camera == null:
		push_error("Hammer requires an active Camera3D.")
		set_process(false)
		set_process_unhandled_input(false)
		return
	_terrain_world = get_node_or_null("../ProceduralWorld") as ProceduralWorld
	if _terrain_world == null:
		push_error("Hammer requires the main scene's ProceduralWorld.")
		set_process(false)
		set_process_unhandled_input(false)
		return

	_shovel = ShovelItem.new(_terrain_world)
	_create_preview()
	_create_hint()
	_create_item_belt()
	_update_item_belt()
	_update_preview()


func clear_constructed_objects() -> void:
	for object in _placed_objects.values():
		var placed_node := object as Node
		if placed_node != null:
			placed_node.queue_free()
	for surface in _roofs.values():
		var roof := surface as Node
		if roof != null:
			roof.queue_free()
	for surface in _floors.values():
		var floor_tile := surface as Node
		if floor_tile != null:
			floor_tile.queue_free()

	_placed_objects.clear()
	_lanterns.clear()
	_floors.clear()
	_roofs.clear()
	_roof_materials.clear()
	_roof_player_overlaps.clear()
	_update_roof_transparency()
	_update_preview()


func _process(_delta: float) -> void:
	_update_preview()


func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
	):
		if event.keycode == KEY_1:
			_select_tool(TOOL_HAMMER)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_2:
			_select_tool(TOOL_SHOVEL)
			get_viewport().set_input_as_handled()
			return
		if (
			event.keycode == KEY_R
			and _active_tool == TOOL_HAMMER
			and _selected_hammer_object == HAMMER_OBJECT_WALL
		):
			_vertical = not _vertical
			_update_preview()
			get_viewport().set_input_as_handled()
			return

	if event is not InputEventMouseButton or not event.pressed:
		return

	_update_preview()
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if _active_tool == TOOL_HAMMER and _can_place:
				if _selected_hammer_object == HAMMER_OBJECT_WALL:
					_place_wall(_hovered_object_key)
				elif _selected_hammer_object == HAMMER_OBJECT_FIRE:
					_place_fire(_hovered_object_key)
				elif _selected_hammer_object == HAMMER_OBJECT_LANTERN:
					_place_lantern()
				elif _selected_hammer_object == HAMMER_OBJECT_ROOF:
					_place_surface(_hovered_object_key, true)
				elif _selected_hammer_object == HAMMER_OBJECT_FLOOR:
					_place_surface(_hovered_object_key, false)
			elif _active_tool == TOOL_SHOVEL and _has_hovered_position:
				_shovel.apply_at(_hovered_position)
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_RIGHT:
			if _active_tool == TOOL_HAMMER:
				_selected_hammer_object = (
					_selected_hammer_object + 1
				) % HAMMER_OBJECT_NAMES.size()
				_update_item_belt()
				_update_preview()
			elif _active_tool == TOOL_SHOVEL:
				_shovel.cycle_material()
				_update_item_belt()
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_MIDDLE:
			if (
				_active_tool == TOOL_HAMMER
				and _has_hovered_position
				and _is_inside_world(_hovered_position)
			):
				_remove_at_cursor()
			get_viewport().set_input_as_handled()


func _create_preview() -> void:
	_preview_material = StandardMaterial3D.new()
	_configure_placement_preview_material(_preview_material)
	_preview_material.albedo_color = Color(0.3, 0.85, 0.45, 0.55)

	_preview = MeshInstance3D.new()
	_preview.name = "WallPlacementPreview"
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh := BoxMesh.new()
	mesh.size = WALL_SIZE
	mesh.material = _preview_material
	_preview.mesh = mesh
	add_child(_preview)

	_fire_preview_material = StandardMaterial3D.new()
	_configure_placement_preview_material(_fire_preview_material)
	_fire_preview_material.albedo_color = Color(1.0, 0.48, 0.08, 0.7)

	_fire_preview = Node3D.new()
	_fire_preview.name = "FirePlacementPreview"
	_fire_preview.visible = false
	for index in range(2):
		var log := MeshInstance3D.new()
		var log_mesh := BoxMesh.new()
		log_mesh.size = Vector3(0.9, 0.16, 0.2)
		log_mesh.material = _fire_preview_material
		log.mesh = log_mesh
		log.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		log.position = Vector3(0.0, 0.1, 0.0)
		log.rotation.y = -0.5 if index == 0 else 0.5
		_fire_preview.add_child(log)

	var flame := MeshInstance3D.new()
	var flame_mesh := SphereMesh.new()
	flame_mesh.material = _fire_preview_material
	flame.mesh = flame_mesh
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.scale = Vector3(0.34, 0.62, 0.34)
	flame.position.y = 0.54
	_fire_preview.add_child(flame)
	add_child(_fire_preview)

	_lantern_preview_material = StandardMaterial3D.new()
	_configure_placement_preview_material(_lantern_preview_material)
	_lantern_preview_material.albedo_color = Color(0.3, 0.85, 0.45, 0.65)

	_lantern_preview = MeshInstance3D.new()
	_lantern_preview.name = "LanternPlacementPreview"
	_lantern_preview.mesh = LanternMesh
	_lantern_preview.scale = Vector3.ONE * LANTERN_SCALE
	_lantern_preview.material_override = _lantern_preview_material
	_lantern_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern_preview.visible = false
	add_child(_lantern_preview)

	_lantern_material = StandardMaterial3D.new()
	_lantern_material.albedo_color = Color(0.38, 0.22, 0.12)
	_lantern_material.roughness = 0.85

	_surface_preview_material = StandardMaterial3D.new()
	_configure_placement_preview_material(_surface_preview_material)
	_surface_preview_material.albedo_color = Color(0.3, 0.85, 0.45, 0.55)

	_surface_preview_mesh = BoxMesh.new()
	_surface_preview_mesh.size = FLOOR_SIZE
	_surface_preview_mesh.material = _surface_preview_material
	_surface_preview = MeshInstance3D.new()
	_surface_preview.name = "SurfacePlacementPreview"
	_surface_preview.mesh = _surface_preview_mesh
	_surface_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface_preview.visible = false
	add_child(_surface_preview)


func _configure_placement_preview_material(material: StandardMaterial3D) -> void:
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.disable_receive_shadows = true


func _create_hint() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "ItemControls"
	ui_layer.layer = 9
	add_child(ui_layer)

	_hint = Label.new()
	_hint.text = (
		"1 Martillo | 2 Pala\n"
		+ "Martillo: izq. poner, der. objeto, medio borrar\n"
		+ "R: girar pared | farol: pared, lado del mouse\n"
		+ "Techo: pared de soporte | Suelo: terreno\n"
		+ "Paredes: extremos, esquinas y T; inicio libre lejos\n"
		+ "Pala: izq. +15% vecinos, der. material"
	)
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 12.0
	_hint.offset_top = -218.0
	_hint.offset_right = 620.0
	_hint.offset_bottom = -92.0
	_hint.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	_hint.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_hint.add_theme_constant_override("shadow_offset_x", 1)
	_hint.add_theme_constant_override("shadow_offset_y", 1)
	ui_layer.add_child(_hint)


func _create_item_belt() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "ItemBelt"
	ui_layer.layer = 8
	add_child(ui_layer)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -170.0
	panel.offset_top = -86.0
	panel.offset_right = 170.0
	panel.offset_bottom = -12.0
	ui_layer.add_child(panel)

	var slots := HBoxContainer.new()
	panel.add_child(slots)

	_hammer_button = Button.new()
	_hammer_button.text = "1  Martillo\nParedes"
	_hammer_button.custom_minimum_size = Vector2(150.0, 60.0)
	_hammer_button.toggle_mode = true
	_hammer_button.pressed.connect(_select_tool.bind(TOOL_HAMMER))
	slots.add_child(_hammer_button)

	_shovel_button = Button.new()
	_shovel_button.custom_minimum_size = Vector2(150.0, 60.0)
	_shovel_button.toggle_mode = true
	_shovel_button.pressed.connect(_select_tool.bind(TOOL_SHOVEL))
	slots.add_child(_shovel_button)


func _select_tool(tool: int) -> void:
	_active_tool = tool
	_update_item_belt()
	_update_preview()


func _update_item_belt() -> void:
	if _hammer_button == null or _shovel_button == null:
		return
	_hammer_button.button_pressed = _active_tool == TOOL_HAMMER
	_shovel_button.button_pressed = _active_tool == TOOL_SHOVEL
	_hammer_button.text = "1  Martillo\nObjeto: %s" % HAMMER_OBJECT_NAMES[
		_selected_hammer_object
	]
	_shovel_button.text = "2  Pala\nMaterial: %s" % _shovel.material_name()


func _update_preview() -> void:
	_has_hovered_position = false
	_camera = get_viewport().get_camera_3d()
	if _camera == null:
		_preview.visible = false
		_fire_preview.visible = false
		_lantern_preview.visible = false
		_surface_preview.visible = false
		_can_place = false
		return

	var mouse_position := get_viewport().get_mouse_position()
	var ray_origin := _camera.project_ray_origin(mouse_position)
	var ray_direction := _camera.project_ray_normal(mouse_position)
	if absf(ray_direction.y) < 0.0001:
		_preview.visible = false
		_fire_preview.visible = false
		_lantern_preview.visible = false
		_surface_preview.visible = false
		_can_place = false
		return

	var distance := (TERRAIN_SURFACE_Y - ray_origin.y) / ray_direction.y
	if distance < 0.0:
		_preview.visible = false
		_fire_preview.visible = false
		_lantern_preview.visible = false
		_surface_preview.visible = false
		_can_place = false
		return

	_hovered_position = ray_origin + ray_direction * distance
	_has_hovered_position = true
	var placing_wall := _selected_hammer_object == HAMMER_OBJECT_WALL
	var placing_fire := _selected_hammer_object == HAMMER_OBJECT_FIRE
	var placing_roof := _selected_hammer_object == HAMMER_OBJECT_ROOF
	var placing_floor := _selected_hammer_object == HAMMER_OBJECT_FLOOR
	var placing_surface := placing_roof or placing_floor
	if placing_wall:
		_placement_position = _find_wall_snap_position(
			_hovered_position,
			_vertical
		)
	elif placing_surface:
		_placement_position = _find_surface_snap_position(_hovered_position)
	else:
		_placement_position = Vector3(
			_hovered_position.x,
			0.0,
			_hovered_position.z
		)
	_hovered_object_key = _position_key(_placement_position)

	var rotation_angle := PI / 2.0 if _vertical else 0.0
	_preview.position = (
		_placement_position + Vector3(0.0, WALL_SIZE.y * 0.5, 0.0)
	)
	_preview.rotation.y = rotation_angle
	_fire_preview.position = _placement_position
	_preview.visible = _active_tool == TOOL_HAMMER and placing_wall
	_fire_preview.visible = _active_tool == TOOL_HAMMER and placing_fire
	_surface_preview.visible = _active_tool == TOOL_HAMMER and placing_surface
	_surface_preview_mesh.size = ROOF_SIZE if placing_roof else FLOOR_SIZE
	_surface_preview.position = Vector3(
		_placement_position.x,
		ROOF_Y if placing_roof else FLOOR_Y,
		_placement_position.z
	)
	_lantern_preview.visible = false
	var cell_is_free := (
		_is_inside_world(_placement_position)
		and not _placed_objects.has(_hovered_object_key)
	)
	_can_place = false
	if _active_tool == TOOL_HAMMER:
		if placing_wall:
			_can_place = cell_is_free and not _overlaps_obstacle(
				_placement_position,
				rotation_angle
			) and not _overlaps_existing_wall(
				_placement_position,
				_vertical
			)
		elif placing_fire:
			_can_place = cell_is_free
		elif placing_roof:
			_can_place = (
				_is_inside_world(_placement_position)
				and not _roofs.has(_hovered_object_key)
				and not _overlaps_surface(_roofs, _placement_position)
				and _has_roof_support(_placement_position)
			)
		elif placing_floor:
			_can_place = (
				_is_inside_world(_placement_position)
				and not _floors.has(_hovered_object_key)
				and not _overlaps_surface(_floors, _placement_position)
			)
		else:
			var wall := _find_wall_at_cursor()
			if wall != null:
				var side := _get_wall_side(wall)
				_position_lantern_preview(wall, side)
				_lantern_preview.visible = true
				_can_place = not _lanterns.has(
					_lantern_key(_position_key(wall.global_position), side)
				)

	_preview_material.albedo_color = (
		Color(0.3, 0.85, 0.45, 0.55)
		if _can_place
		else Color(0.9, 0.2, 0.18, 0.6)
	)
	_fire_preview_material.albedo_color = (
		Color(1.0, 0.48, 0.08, 0.7)
		if _can_place
		else Color(0.9, 0.2, 0.18, 0.7)
	)
	_lantern_preview_material.albedo_color = (
		Color(0.3, 0.85, 0.45, 0.65)
		if _can_place
		else Color(0.9, 0.2, 0.18, 0.65)
	)
	_surface_preview_material.albedo_color = (
		Color(0.3, 0.85, 0.45, 0.55)
		if _can_place
		else Color(0.9, 0.2, 0.18, 0.6)
	)


func _find_wall_snap_position(
	mouse_position: Vector3,
	new_vertical: bool
) -> Vector3:
	var best_position := Vector3(mouse_position.x, 0.0, mouse_position.z)
	var best_distance_squared := SNAP_DISTANCE * SNAP_DISTANCE

	for placed_object in _placed_objects.values():
		var wall := placed_object as StaticBody3D
		if wall == null:
			continue

		for candidate in _wall_snap_positions(wall, new_vertical):
			if not _is_inside_world(candidate):
				continue
			var offset := Vector2(
				mouse_position.x - candidate.x,
				mouse_position.z - candidate.z
			)
			var distance_squared := offset.length_squared()
			if distance_squared <= best_distance_squared:
				best_distance_squared = distance_squared
				best_position = candidate

	return best_position


func _find_surface_snap_position(mouse_position: Vector3) -> Vector3:
	var best_position := Vector3(mouse_position.x, 0.0, mouse_position.z)
	var best_distance_squared := (
		SURFACE_SNAP_DISTANCE * SURFACE_SNAP_DISTANCE
	)
	var snap_positions: Array[Vector3] = []
	var tile_size: float = WorldDimensions.TILE_SIZE
	var half_tile_size := tile_size * 0.5
	var along_offsets: Array[float] = [-tile_size, 0.0, tile_size]
	var side_offsets: Array[float] = [
		-tile_size,
		-half_tile_size,
		0.0,
		half_tile_size,
		tile_size,
	]
	var tile_offsets: Array[float] = [-tile_size, 0.0, tile_size]

	for placed_object in _placed_objects.values():
		var wall := placed_object as StaticBody3D
		if wall == null:
			continue
		var wall_long_axis := wall.global_transform.basis.x.normalized()
		var wall_normal := wall.global_transform.basis.z.normalized()
		for along_offset in along_offsets:
			for side_offset in side_offsets:
				var candidate: Vector3 = (
					wall.global_position
					+ wall_long_axis * along_offset
					+ wall_normal * side_offset
				)
				snap_positions.append(Vector3(candidate.x, 0.0, candidate.z))

	var surface_anchors: Array = _floors.values()
	surface_anchors.append_array(_roofs.values())
	for surface in surface_anchors:
		var anchor := surface as Node3D
		if anchor == null:
			continue
		for x_offset in tile_offsets:
			for z_offset in tile_offsets:
				snap_positions.append(
					Vector3(
						anchor.global_position.x + x_offset,
						0.0,
						anchor.global_position.z + z_offset
					)
				)

	for candidate in snap_positions:
		if not _is_inside_world(candidate):
			continue
		var offset := Vector2(
			mouse_position.x - candidate.x,
			mouse_position.z - candidate.z
		)
		var distance_squared := offset.length_squared()
		if distance_squared <= best_distance_squared:
			best_distance_squared = distance_squared
			best_position = candidate

	return best_position


func _has_roof_support(position: Vector3) -> bool:
	var roof_half_size := WorldDimensions.TILE_SIZE * 0.5
	for placed_object in _placed_objects.values():
		var wall := placed_object as StaticBody3D
		if wall == null:
			continue

		var wall_is_vertical := absf(wall.global_transform.basis.x.z) > 0.5
		var wall_half_x := (
			WALL_SIZE.z * 0.5
			if wall_is_vertical
			else WALL_SIZE.x * 0.5
		)
		var wall_half_z := (
			WALL_SIZE.x * 0.5
			if wall_is_vertical
			else WALL_SIZE.z * 0.5
		)
		if (
			absf(position.x - wall.global_position.x)
			<= roof_half_size + wall_half_x
			and absf(position.z - wall.global_position.z)
			<= roof_half_size + wall_half_z
		):
			return true
	return false


func _overlaps_surface(surfaces: Dictionary, position: Vector3) -> bool:
	var minimum_center_distance := WorldDimensions.TILE_SIZE - 0.001
	for surface in surfaces.values():
		var surface_node := surface as Node3D
		if surface_node == null:
			continue
		if (
			absf(position.x - surface_node.global_position.x)
			< minimum_center_distance
			and absf(position.z - surface_node.global_position.z)
			< minimum_center_distance
		):
			return true
	return false


func _wall_snap_positions(
	wall: StaticBody3D,
	new_vertical: bool
) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var wall_long_axis := wall.global_transform.basis.x.normalized()
	var wall_normal := wall.global_transform.basis.z.normalized()
	var wall_is_vertical := absf(wall_long_axis.z) > 0.5
	var half_length := WorldDimensions.TILE_SIZE * 0.5

	if wall_is_vertical == new_vertical:
		for direction in [-1.0, 1.0]:
			positions.append(
				wall.global_position
				+ wall_long_axis * direction * WorldDimensions.TILE_SIZE
			)
			positions.append(
				wall.global_position
				+ wall_normal * direction * WorldDimensions.TILE_SIZE
			)
		return positions

	var new_long_axis := Vector3(0.0, 0.0, 1.0)
	if not new_vertical:
		new_long_axis = Vector3(1.0, 0.0, 0.0)

	for wall_direction in [-1.0, 1.0]:
		for new_direction in [-1.0, 1.0]:
			positions.append(
				wall.global_position
				+ wall_long_axis * wall_direction * half_length
				+ new_long_axis * new_direction * half_length
			)

	for side in [-1.0, 1.0]:
		positions.append(
			wall.global_position
			+ wall_normal * side * half_length
		)

	return positions


func _overlaps_existing_wall(
	wall_position: Vector3,
	new_vertical: bool
) -> bool:
	var new_half_x := WALL_SIZE.z * 0.5 if new_vertical else WALL_SIZE.x * 0.5
	var new_half_z := WALL_SIZE.x * 0.5 if new_vertical else WALL_SIZE.z * 0.5
	var half_thickness := WALL_SIZE.z * 0.5 + 0.001
	var full_thickness := WALL_SIZE.z + 0.001

	for placed_object in _placed_objects.values():
		var wall := placed_object as StaticBody3D
		if wall == null:
			continue

		var wall_is_vertical := absf(wall.global_transform.basis.x.z) > 0.5
		var existing_half_x := (
			WALL_SIZE.z * 0.5
			if wall_is_vertical
			else WALL_SIZE.x * 0.5
		)
		var existing_half_z := (
			WALL_SIZE.x * 0.5
			if wall_is_vertical
			else WALL_SIZE.z * 0.5
		)
		var overlap_x := (
			minf(
				wall_position.x + new_half_x,
				wall.global_position.x + existing_half_x
			)
			- maxf(
				wall_position.x - new_half_x,
				wall.global_position.x - existing_half_x
			)
		)
		var overlap_z := (
			minf(
				wall_position.z + new_half_z,
				wall.global_position.z + existing_half_z
			)
			- maxf(
				wall_position.z - new_half_z,
				wall.global_position.z - existing_half_z
			)
		)
		if overlap_x > 0.0 and overlap_z > 0.0:
			var is_corner_or_t_joint := (
				(overlap_x <= half_thickness and overlap_z <= full_thickness)
				or (overlap_z <= half_thickness and overlap_x <= full_thickness)
			)
			if not is_corner_or_t_joint:
				return true
	return false


func _find_wall_at_cursor() -> StaticBody3D:
	var nearest_wall: StaticBody3D
	var nearest_distance_squared := (
		OBJECT_SELECT_DISTANCE * OBJECT_SELECT_DISTANCE
	)
	for placed_object in _placed_objects.values():
		var wall := placed_object as StaticBody3D
		if wall == null:
			continue

		var offset := Vector2(
			_hovered_position.x - wall.global_position.x,
			_hovered_position.z - wall.global_position.z
		)
		var distance_squared := offset.length_squared()
		if distance_squared <= nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_wall = wall
	return nearest_wall


func _find_nearest_object() -> Node3D:
	var nearest_object: Node3D
	var nearest_distance_squared := (
		OBJECT_SELECT_DISTANCE * OBJECT_SELECT_DISTANCE
	)
	for placed_object in _placed_objects.values():
		var object := placed_object as Node3D
		if object == null:
			continue

		var offset := Vector2(
			_hovered_position.x - object.global_position.x,
			_hovered_position.z - object.global_position.z
		)
		var distance_squared := offset.length_squared()
		if distance_squared <= nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_object = object
	return nearest_object


func _position_key(position: Vector3) -> Vector2i:
	return Vector2i(
		roundi(position.x * POSITION_KEY_SCALE),
		roundi(position.z * POSITION_KEY_SCALE)
	)


func _overlaps_obstacle(cell_center: Vector3, rotation_angle: float) -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and player.is_visible_in_tree() and _overlaps_footprint(
		player.global_position,
		cell_center,
		rotation_angle,
		0.45
	):
		return true

	for node in get_tree().get_nodes_in_group("world_trees"):
		var tree := node as Node3D
		if tree == null:
			continue
		var tree_global_scale := tree.global_transform.basis.get_scale()
		var tree_radius := maxf(
			absf(tree_global_scale.x),
			absf(tree_global_scale.z)
		)
		if _overlaps_footprint(
			tree.global_position,
			cell_center,
			rotation_angle,
			tree_radius
		):
			return true
	return false


func _overlaps_footprint(
	obstacle_position: Vector3,
	wall_position: Vector3,
	rotation_angle: float,
	padding: float
) -> bool:
	var offset := Vector2(
		obstacle_position.x - wall_position.x,
		obstacle_position.z - wall_position.z
	).rotated(-rotation_angle)
	return (
		absf(offset.x) < WALL_SIZE.x * 0.5 + padding
		and absf(offset.y) < WALL_SIZE.z * 0.5 + padding
	)


func _place_wall(object_key: Vector2i) -> void:
	var wall := StaticBody3D.new()
	wall.name = "Wall_%d_%d" % [object_key.x, object_key.y]
	wall.position = _placement_position
	wall.rotation.y = PI / 2.0 if _vertical else 0.0
	wall.collision_layer = 1

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = WALL_SIZE
	collision.shape = shape
	collision.position.y = WALL_SIZE.y * 0.5
	wall.add_child(collision)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.29, 0.24, 0.18)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = WALL_SIZE
	mesh.material = material
	mesh_instance.mesh = mesh
	mesh_instance.position.y = WALL_SIZE.y * 0.5
	wall.add_child(mesh_instance)

	add_child(wall)
	_placed_objects[object_key] = wall
	_update_preview()


func _place_surface(object_key: Vector2i, is_roof: bool) -> void:
	var surfaces := _roofs if is_roof else _floors
	if (
		surfaces.has(object_key)
		or _overlaps_surface(surfaces, _placement_position)
		or (is_roof and not _has_roof_support(_placement_position))
	):
		return

	var surface_size := ROOF_SIZE if is_roof else FLOOR_SIZE
	var surface := StaticBody3D.new()
	surface.name = (
		"RoofTile_%d_%d" % [object_key.x, object_key.y]
		if is_roof
		else "FloorTile_%d_%d" % [object_key.x, object_key.y]
	)
	surface.position = Vector3(
		_placement_position.x,
		ROOF_Y if is_roof else FLOOR_Y,
		_placement_position.z
	)
	surface.collision_layer = 1

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = surface_size
	collision.shape = shape
	surface.add_child(collision)

	var material := StandardMaterial3D.new()
	var mesh := BoxMesh.new()
	mesh.size = surface_size
	if is_roof:
		material.albedo_color = Color(0.38, 0.23, 0.16, 1.0)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	else:
		material.albedo_color = Color(0.47, 0.36, 0.23)
	mesh.material = material

	var visual := MeshInstance3D.new()
	visual.name = "Visual"
	visual.mesh = mesh
	surface.add_child(visual)
	add_child(surface)

	if is_roof:
		_roofs[object_key] = surface
		_roof_materials[object_key] = material
		_roof_player_overlaps[object_key] = false
		_create_roof_interior_area(surface, object_key)
	else:
		_floors[object_key] = surface
	_update_roof_transparency()
	_update_preview()


func _create_roof_interior_area(roof: StaticBody3D, roof_key: Vector2i) -> void:
	var area := Area3D.new()
	area.name = "RoofInteriorArea"
	area.collision_layer = 0
	area.collision_mask = 1
	area.position.y = WALL_SIZE.y * 0.5 - ROOF_Y

	var shape := BoxShape3D.new()
	shape.size = Vector3(
		WorldDimensions.TILE_SIZE,
		WALL_SIZE.y,
		WorldDimensions.TILE_SIZE
	)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	area.body_entered.connect(_on_roof_body_entered.bind(roof_key))
	area.body_exited.connect(_on_roof_body_exited.bind(roof_key))
	roof.add_child(area)


func _on_roof_body_entered(body: Node3D, roof_key: Vector2i) -> void:
	if body.is_in_group("player") and _roofs.has(roof_key):
		_roof_player_overlaps[roof_key] = true
		_update_roof_transparency()


func _on_roof_body_exited(body: Node3D, roof_key: Vector2i) -> void:
	if body.is_in_group("player") and _roofs.has(roof_key):
		_roof_player_overlaps[roof_key] = false
		_update_roof_transparency()


func _get_connected_roof_keys(start_key: Vector2i) -> Array[Vector2i]:
	var connected_keys: Array[Vector2i] = []
	var visited: Dictionary = {}
	var pending_keys: Array[Vector2i] = [start_key]
	var key_step := roundi(WorldDimensions.TILE_SIZE * POSITION_KEY_SCALE)
	var neighbor_offsets: Array[Vector2i] = [
		Vector2i(key_step, 0),
		Vector2i(-key_step, 0),
		Vector2i(0, key_step),
		Vector2i(0, -key_step),
	]
	var pending_index := 0

	while pending_index < pending_keys.size():
		var roof_key := pending_keys[pending_index]
		pending_index += 1
		if visited.has(roof_key) or not _roofs.has(roof_key):
			continue

		visited[roof_key] = true
		connected_keys.append(roof_key)
		for offset in neighbor_offsets:
			var neighbor_key := roof_key + offset
			if _roofs.has(neighbor_key) and not visited.has(neighbor_key):
				pending_keys.append(neighbor_key)

	return connected_keys


func _update_roof_transparency() -> void:
	var remaining_keys: Dictionary = {}
	for roof_key in _roofs.keys():
		remaining_keys[roof_key] = true

	while not remaining_keys.is_empty():
		var start_key := Vector2i(remaining_keys.keys()[0])
		var connected_keys := _get_connected_roof_keys(start_key)
		var player_is_inside := false
		for roof_key in connected_keys:
			remaining_keys.erase(roof_key)
			if _roof_player_overlaps.get(roof_key, false):
				player_is_inside = true

		var alpha := ROOF_INSIDE_ALPHA if player_is_inside else 1.0
		for roof_key in connected_keys:
			var material := _roof_materials.get(roof_key) as StandardMaterial3D
			if material == null:
				continue
			var roof_color := material.albedo_color
			roof_color.a = alpha
			material.albedo_color = roof_color


func _place_lantern() -> void:
	var wall := _find_wall_at_cursor()
	if wall == null:
		return

	var wall_key := _position_key(wall.global_position)
	var side := _get_wall_side(wall)
	var lantern_key := _lantern_key(wall_key, side)
	if _lanterns.has(lantern_key):
		return

	var lantern := Node3D.new()
	lantern.name = "Lantern_%d_%d_%d" % [wall_key.x, wall_key.y, side]
	lantern.position = Vector3(
		0.0,
		WALL_SIZE.y * 0.5,
		side * WALL_SIZE.z * 0.5
	)
	lantern.rotation.y = -float(side) * PI * 0.5

	var visual := MeshInstance3D.new()
	visual.name = "LanternMesh"
	visual.mesh = LanternMesh
	visual.material_override = _lantern_material
	visual.scale = Vector3.ONE * LANTERN_SCALE
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern.add_child(visual)

	var light := OmniLight3D.new()
	light.name = "LanternPointLight"
	light.position = LANTERN_LIGHT_POSITION * LANTERN_SCALE
	light.light_color = LANTERN_LIGHT_COLOR
	light.light_energy = 2.2
	light.omni_range = 9.0
	light.shadow_enabled = true
	lantern.add_child(light)

	wall.add_child(lantern)
	_lanterns[lantern_key] = lantern
	_update_preview()


func _get_wall_side(wall: StaticBody3D) -> int:
	var wall_normal := wall.global_transform.basis.z.normalized()
	var mouse_offset := Vector3(
		_hovered_position.x - wall.global_position.x,
		0.0,
		_hovered_position.z - wall.global_position.z
	)
	return 1 if mouse_offset.dot(wall_normal) >= 0.0 else -1


func _position_lantern_preview(wall: StaticBody3D, side: int) -> void:
	_lantern_preview.global_position = wall.to_global(
		Vector3(
			0.0,
			WALL_SIZE.y * 0.5,
			side * WALL_SIZE.z * 0.5
		)
	)
	_lantern_preview.global_rotation.y = (
		wall.global_rotation.y - float(side) * PI * 0.5
	)


func _lantern_key(object_key: Vector2i, side: int) -> Vector3i:
	return Vector3i(object_key.x, object_key.y, side)


func _remove_at_cursor() -> void:
	var roof := _find_nearest_surface(_roofs)
	if roof != null:
		_remove_surface(roof, true)
		return

	var floor_tile := _find_nearest_surface(_floors)
	if floor_tile != null:
		_remove_surface(floor_tile, false)
		return

	var wall := _find_wall_at_cursor()
	if wall != null:
		var wall_key := _position_key(wall.global_position)
		var side := _get_wall_side(wall)
		var lantern_key := _lantern_key(wall_key, side)
		if _lanterns.has(lantern_key):
			_remove_lantern(lantern_key)
			return
		_remove_object(wall_key)
		return

	var nearest_object := _find_nearest_object()
	if nearest_object != null:
		_remove_object(_position_key(nearest_object.global_position))


func _remove_lantern(lantern_key: Vector3i) -> void:
	var lantern := _lanterns.get(lantern_key) as Node3D
	if lantern == null:
		return

	_lanterns.erase(lantern_key)
	lantern.queue_free()
	_update_preview()


func _remove_object(object_key: Vector2i) -> void:
	var placed_object := _placed_objects.get(object_key) as Node3D
	if placed_object == null:
		return

	if placed_object is StaticBody3D:
		_lanterns.erase(_lantern_key(object_key, -1))
		_lanterns.erase(_lantern_key(object_key, 1))
	_placed_objects.erase(object_key)
	placed_object.queue_free()
	if placed_object is StaticBody3D:
		_remove_unsupported_roofs()
	_update_preview()


func _find_nearest_surface(surfaces: Dictionary) -> Node3D:
	var nearest_surface: Node3D
	var nearest_distance_squared := (
		OBJECT_SELECT_DISTANCE * OBJECT_SELECT_DISTANCE
	)
	for surface in surfaces.values():
		var surface_node := surface as Node3D
		if surface_node == null:
			continue

		var offset := Vector2(
			_hovered_position.x - surface_node.global_position.x,
			_hovered_position.z - surface_node.global_position.z
		)
		var distance_squared := offset.length_squared()
		if distance_squared <= nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_surface = surface_node
	return nearest_surface


func _remove_surface(surface: Node3D, is_roof: bool) -> void:
	var surface_key := _position_key(surface.global_position)
	if is_roof:
		_roofs.erase(surface_key)
		_roof_materials.erase(surface_key)
		_roof_player_overlaps.erase(surface_key)
	else:
		_floors.erase(surface_key)
	surface.queue_free()
	_update_roof_transparency()
	_update_preview()


func _remove_unsupported_roofs() -> void:
	for roof_key in _roofs.keys():
		var roof := _roofs.get(roof_key) as Node3D
		if roof != null and not _has_roof_support(roof.global_position):
			_roofs.erase(roof_key)
			_roof_materials.erase(roof_key)
			_roof_player_overlaps.erase(roof_key)
			roof.queue_free()
	_update_roof_transparency()


func _place_fire(object_key: Vector2i) -> void:
	var fire := Node3D.new()
	fire.name = "FireLight"
	fire.set_script(FireLightScript)
	fire.position = _placement_position
	add_child(fire)
	_placed_objects[object_key] = fire
	_update_preview()


func _is_inside_world(position: Vector3) -> bool:
	var half_world_size := WorldDimensions.WORLD_SIZE * 0.5
	return (
		position.x >= -half_world_size
		and position.x < half_world_size
		and position.z >= -half_world_size
		and position.z < half_world_size
	)
