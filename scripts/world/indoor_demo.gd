extends Node3D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")

const ROOM_SIZE := Vector2(14.0, 12.0)
const DOORWAY_WIDTH := 2.8
const HOUSE_POSITION := Vector3(0.0, 0.0, -18.0)

var _roof_material: StandardMaterial3D


func _ready() -> void:
	position = HOUSE_POSITION
	_build_floor()
	_build_walls()
	_build_roof()
	_build_interior_area()
	_build_interior_light()


func _build_floor() -> void:
	var floor_mesh_instance := MeshInstance3D.new()
	floor_mesh_instance.name = "Floor"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(ROOM_SIZE.x - 0.3, 0.08, ROOM_SIZE.y - 0.3)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.47, 0.36, 0.23)
	mesh.material = material
	floor_mesh_instance.mesh = mesh
	floor_mesh_instance.position.y = 0.03
	add_child(floor_mesh_instance)


func _build_walls() -> void:
	var half_size := ROOM_SIZE * 0.5
	var thickness := WorldDimensions.WALL_THICKNESS
	var wall_height := WorldDimensions.WALL_HEIGHT

	_add_wall(
		"BackWall",
		Vector3(0.0, wall_height * 0.5, -half_size.y + thickness * 0.5),
		Vector3(ROOM_SIZE.x, wall_height, thickness)
	)
	_add_wall(
		"LeftWall",
		Vector3(-half_size.x + thickness * 0.5, wall_height * 0.5, 0.0),
		Vector3(thickness, wall_height, ROOM_SIZE.y)
	)
	_add_wall(
		"RightWall",
		Vector3(half_size.x - thickness * 0.5, wall_height * 0.5, 0.0),
		Vector3(thickness, wall_height, ROOM_SIZE.y)
	)

	var segment_width := (ROOM_SIZE.x - DOORWAY_WIDTH) * 0.5
	var segment_offset := DOORWAY_WIDTH * 0.5 + segment_width * 0.5
	var front_z := half_size.y - thickness * 0.5
	_add_wall(
		"FrontWallLeft",
		Vector3(-segment_offset, wall_height * 0.5, front_z),
		Vector3(segment_width, wall_height, thickness)
	)
	_add_wall(
		"FrontWallRight",
		Vector3(segment_offset, wall_height * 0.5, front_z),
		Vector3(segment_width, wall_height, thickness)
	)


func _add_wall(wall_name: String, wall_position: Vector3, wall_size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = wall_name
	body.collision_layer = 1
	body.position = wall_position

	var shape := BoxShape3D.new()
	shape.size = wall_size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)

	var mesh := BoxMesh.new()
	mesh.size = wall_size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.34, 0.27, 0.2)
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	body.add_child(visual)
	add_child(body)


func _build_roof() -> void:
	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(ROOM_SIZE.x + 0.5, 0.2, ROOM_SIZE.y + 0.5)
	_roof_material = StandardMaterial3D.new()
	_roof_material.albedo_color = Color(0.38, 0.23, 0.16, 1.0)
	_roof_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mesh.material = _roof_material
	roof.mesh = mesh
	roof.position.y = WorldDimensions.WALL_HEIGHT + 0.05
	add_child(roof)


func _build_interior_area() -> void:
	var area := Area3D.new()
	area.name = "InteriorArea"
	area.collision_layer = 0
	area.collision_mask = 1
	area.position.y = WorldDimensions.WALL_HEIGHT * 0.5

	var shape := BoxShape3D.new()
	shape.size = Vector3(
		ROOM_SIZE.x - WorldDimensions.WALL_THICKNESS * 2.0,
		WorldDimensions.WALL_HEIGHT,
		ROOM_SIZE.y - WorldDimensions.WALL_THICKNESS * 2.0
	)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)


func _build_interior_light() -> void:
	var light := OmniLight3D.new()
	light.name = "InteriorPointLight"
	light.position = Vector3(0.0, 2.0, 0.0)
	light.light_color = Color(1.0, 0.72, 0.44)
	light.light_energy = 1.4
	light.omni_range = 12.0
	light.shadow_enabled = true
	add_child(light)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_set_roof_alpha(0.22)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_set_roof_alpha(1.0)


func _set_roof_alpha(alpha: float) -> void:
	var roof_color := _roof_material.albedo_color
	roof_color.a = alpha
	_roof_material.albedo_color = roof_color
