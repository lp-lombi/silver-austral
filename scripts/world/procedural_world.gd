extends Node3D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")
const TerrainBlendShader = preload("res://shaders/terrain_material_blend.gdshader")
const TreeMesh = preload("res://assets/models/arbol.obj")

@export var world_seed: int = 20261127
@export var randomize_world_seed := true
@export var tree_scene: PackedScene

const TILE_SIZE := WorldDimensions.TILE_SIZE
const WORLD_TILES := WorldDimensions.WORLD_TILES
const TERRAIN_TILE_SIZE := TILE_SIZE * 0.5
const TERRAIN_TILE_HEIGHT := 0.04
const TERRAIN_TILES_PER_AXIS := WORLD_TILES * 2
const GROUND_THICKNESS := 1.0
const TREE_GRID_SIZE := 5
const TREE_SPAWN_CHANCE := 0.38
const TREE_MODEL_HEIGHT := 520.748901
const TREE_TARGET_HEIGHT := 9.0
const TREE_ROOT_SCALE := 3.6
const TREE_VISUAL_SCALE := (
	TREE_TARGET_HEIGHT / (TREE_MODEL_HEIGHT * TREE_ROOT_SCALE)
)
const TREE_MATERIAL_COLOR := Color(0.34, 0.22, 0.12)
const TREE_CLEARANCE_RADIUS := 8.0
const HOUSE_CLEARANCE_CENTER := Vector2(0.0, -18.0)
const HOUSE_CLEARANCE_RADIUS := 14.0
const TERRAIN_NOISE_FREQUENCY := 0.025
const TERRAIN_NOISE_STRENGTH := 4.0
const WATER_THRESHOLD := -1.5
const LAND_THRESHOLD := 1.5
const TERRAIN_TRANSITION_HALF_WIDTH := 0.8
const MATERIAL_EDIT_AMOUNT := 0.15
const MATERIAL_EDIT_NEIGHBORS: Array[Vector2i] = [
	Vector2i.ZERO,
	Vector2i.LEFT,
	Vector2i.RIGHT,
	Vector2i.UP,
	Vector2i.DOWN,
]

var _terrain_multimesh: MultiMesh
var _terrain_compositions_image: Image
var _terrain_compositions_texture: ImageTexture
var _generated_content: Node3D


func _ready() -> void:
	_randomize_world_seed_if_enabled()
	_create_generated_content()


func regenerate_world() -> void:
	_randomize_world_seed()
	if _generated_content != null:
		_generated_content.name = (
			"RetiredGeneratedWorld_%d" % _generated_content.get_instance_id()
		)
		_generated_content.queue_free()
	_generated_content = null
	_terrain_multimesh = null
	_terrain_compositions_image = null
	_terrain_compositions_texture = null
	_create_generated_content()


func _randomize_world_seed_if_enabled() -> void:
	if randomize_world_seed:
		_randomize_world_seed()


func _randomize_world_seed() -> void:
	var previous_seed := world_seed
	var seed_generator := RandomNumberGenerator.new()
	seed_generator.randomize()
	world_seed = seed_generator.randi()
	if world_seed == previous_seed:
		world_seed += 1


func _create_generated_content() -> void:
	_generated_content = Node3D.new()
	_generated_content.name = "GeneratedContent"
	add_child(_generated_content)
	_create_ground()
	_create_terrain_tiles()
	_create_trees()


func _create_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	_generated_content.add_child(ground)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "GroundMesh"
	var ground_mesh := BoxMesh.new()
	ground_mesh.size = Vector3(
		WORLD_TILES * TILE_SIZE,
		GROUND_THICKNESS,
		WORLD_TILES * TILE_SIZE
	)
	mesh_instance.mesh = ground_mesh
	mesh_instance.position.y = -GROUND_THICKNESS * 0.5
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.31, 0.43, 0.26)
	ground_mesh.material = material
	ground.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = ground_mesh.size
	collision.shape = ground_shape
	collision.position.y = -GROUND_THICKNESS * 0.5
	ground.add_child(collision)


func _create_terrain_tiles() -> void:
	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(
		TERRAIN_TILE_SIZE,
		TERRAIN_TILE_HEIGHT,
		TERRAIN_TILE_SIZE
	)

	_terrain_multimesh = MultiMesh.new()
	_terrain_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_terrain_multimesh.use_custom_data = true
	_terrain_multimesh.mesh = tile_mesh
	_terrain_multimesh.instance_count = TERRAIN_TILES_PER_AXIS * TERRAIN_TILES_PER_AXIS

	_terrain_compositions_image = Image.create(
		TERRAIN_TILES_PER_AXIS,
		TERRAIN_TILES_PER_AXIS,
		false,
		Image.FORMAT_RGBA8
	)

	var terrain_noise := _create_terrain_noise()

	var index := 0
	var first_tile := -int(TERRAIN_TILES_PER_AXIS / 2.0)
	for z in range(TERRAIN_TILES_PER_AXIS):
		for x in range(TERRAIN_TILES_PER_AXIS):
			var tile_x := first_tile + x
			var tile_z := first_tile + z
			var tile_position := Vector3(
				(float(tile_x) + 0.5) * TERRAIN_TILE_SIZE,
				TERRAIN_TILE_HEIGHT * 0.5,
				(float(tile_z) + 0.5) * TERRAIN_TILE_SIZE
			)
			var terrain_coordinate_x := tile_position.x / TILE_SIZE
			var terrain_coordinate_z := tile_position.z / TILE_SIZE
			_terrain_multimesh.set_instance_transform(
				index,
				Transform3D(Basis.IDENTITY, tile_position)
			)
			var proportions := _material_proportions(
				_terrain_value(
					terrain_coordinate_x,
					terrain_coordinate_z,
					terrain_noise
				)
			)
			_terrain_compositions_image.set_pixel(x, z, proportions)
			_terrain_multimesh.set_instance_custom_data(
				index,
				_terrain_compositions_image.get_pixel(x, z)
			)
			index += 1

	var material := ShaderMaterial.new()
	material.shader = TerrainBlendShader
	var world_size := float(WORLD_TILES) * TILE_SIZE
	_terrain_compositions_texture = ImageTexture.create_from_image(
		_terrain_compositions_image
	)
	material.set_shader_parameter("terrain_proportions_texture", _terrain_compositions_texture)
	material.set_shader_parameter(
		"terrain_world_origin",
		Vector2(-world_size * 0.5, -world_size * 0.5)
	)
	material.set_shader_parameter(
		"terrain_world_size",
		Vector2(world_size, world_size)
	)
	tile_mesh.material = material

	var terrain := MultiMeshInstance3D.new()
	terrain.name = "TerrainTiles"
	terrain.multimesh = _terrain_multimesh
	_generated_content.add_child(terrain)


func _create_trees() -> void:
	if tree_scene == null:
		push_error("ProceduralWorld requires a tree scene.")
		return

	var tree_material := StandardMaterial3D.new()
	tree_material.albedo_color = TREE_MATERIAL_COLOR
	tree_material.roughness = 0.85

	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var terrain_noise := _create_terrain_noise()
	var first_cell := -floori(float(WORLD_TILES) / (2.0 * float(TREE_GRID_SIZE)))
	var cell_count := floori(float(WORLD_TILES) / float(TREE_GRID_SIZE))

	for z in range(cell_count):
		for x in range(cell_count):
			if rng.randf() > TREE_SPAWN_CHANCE:
				continue

			var cell_x := first_cell + x
			var cell_z := first_cell + z
			var tree_position := Vector3(
				(float(cell_x) + 0.5 + rng.randf_range(-0.25, 0.25))
					* TREE_GRID_SIZE
					* TILE_SIZE,
				0.0,
				(float(cell_z) + 0.5 + rng.randf_range(-0.25, 0.25))
					* TREE_GRID_SIZE
					* TILE_SIZE
			)
			var terrain_tile_x := tree_position.x / TILE_SIZE
			var terrain_tile_z := tree_position.z / TILE_SIZE
			if (
				_terrain_value(terrain_tile_x, terrain_tile_z, terrain_noise)
				< LAND_THRESHOLD + TERRAIN_TRANSITION_HALF_WIDTH
			):
				continue
			if (
				tree_position.length_squared()
				< TREE_CLEARANCE_RADIUS * TREE_CLEARANCE_RADIUS
			):
				continue
			var house_offset := (
				Vector2(tree_position.x, tree_position.z) - HOUSE_CLEARANCE_CENTER
			)
			if (
				house_offset.length_squared()
				< HOUSE_CLEARANCE_RADIUS * HOUSE_CLEARANCE_RADIUS
			):
				continue

			var tree := tree_scene.instantiate() as StaticBody3D
			if tree == null:
				push_error("Tree scene root must be a StaticBody3D.")
				return
			var tree_visual := tree.get_node_or_null("TreeVisual") as MeshInstance3D
			if tree_visual == null:
				push_error("Tree scene requires a TreeVisual MeshInstance3D.")
				return
			tree_visual.mesh = TreeMesh
			tree_visual.material_override = tree_material
			tree_visual.scale = Vector3.ONE * TREE_VISUAL_SCALE
			tree.name = "Tree_%d_%d" % [
				roundi(tree_position.x),
				roundi(tree_position.z),
			]
			tree.position = tree_position
			tree.scale = Vector3.ONE * TREE_ROOT_SCALE
			_generated_content.add_child(tree)


func _create_terrain_noise() -> FastNoiseLite:
	var terrain_noise := FastNoiseLite.new()
	terrain_noise.seed = world_seed
	terrain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	terrain_noise.frequency = TERRAIN_NOISE_FREQUENCY
	terrain_noise.fractal_octaves = 1
	return terrain_noise


func _terrain_value(
	tile_x: float,
	tile_z: float,
	terrain_noise: FastNoiseLite
) -> float:
	var broad_noise := terrain_noise.get_noise_2d(tile_x, tile_z)
	return broad_noise * TERRAIN_NOISE_STRENGTH


func _material_proportions(terrain_value: float) -> Color:
	var water_to_sand := _smooth_transition(
		WATER_THRESHOLD - TERRAIN_TRANSITION_HALF_WIDTH,
		WATER_THRESHOLD + TERRAIN_TRANSITION_HALF_WIDTH,
		terrain_value
	)
	var sand_to_land := _smooth_transition(
		LAND_THRESHOLD - TERRAIN_TRANSITION_HALF_WIDTH,
		LAND_THRESHOLD + TERRAIN_TRANSITION_HALF_WIDTH,
		terrain_value
	)
	var water_weight := 1.0 - water_to_sand
	var land_weight := sand_to_land
	var sand_weight := 1.0 - water_weight - land_weight
	return Color(water_weight, sand_weight, land_weight, 1.0)


func get_material_proportions_at(world_position: Vector3) -> Color:
	var half_world_size := float(WORLD_TILES) * TILE_SIZE * 0.5
	if (
		world_position.x < -half_world_size
		or world_position.x >= half_world_size
		or world_position.z < -half_world_size
		or world_position.z >= half_world_size
	):
		return Color.TRANSPARENT

	var sample_x := clampf(
		(world_position.x + half_world_size) / TERRAIN_TILE_SIZE - 0.5,
		0.0,
		float(TERRAIN_TILES_PER_AXIS - 1)
	)
	var sample_z := clampf(
		(world_position.z + half_world_size) / TERRAIN_TILE_SIZE - 0.5,
		0.0,
		float(TERRAIN_TILES_PER_AXIS - 1)
	)
	var tile_x := floori(sample_x)
	var tile_z := floori(sample_z)
	var next_tile_x := mini(tile_x + 1, TERRAIN_TILES_PER_AXIS - 1)
	var next_tile_z := mini(tile_z + 1, TERRAIN_TILES_PER_AXIS - 1)
	var horizontal_weight := sample_x - float(tile_x)
	var vertical_weight := sample_z - float(tile_z)
	var top := _terrain_compositions_image.get_pixel(tile_x, tile_z).lerp(
		_terrain_compositions_image.get_pixel(next_tile_x, tile_z),
		horizontal_weight
	)
	var bottom := _terrain_compositions_image.get_pixel(tile_x, next_tile_z).lerp(
		_terrain_compositions_image.get_pixel(next_tile_x, next_tile_z),
		horizontal_weight
	)
	var proportions := top.lerp(bottom, vertical_weight)
	var total := proportions.r + proportions.g + proportions.b
	return Color(
		proportions.r / total,
		proportions.g / total,
		proportions.b / total,
		1.0
	)


func increase_material_proportion_at(
	world_position: Vector3,
	material_index: int
) -> bool:
	if material_index < 0 or material_index > 2:
		push_error("Material index must be between 0 and 2.")
		return false

	var half_world_size := float(WORLD_TILES) * TILE_SIZE * 0.5
	if (
		world_position.x < -half_world_size
		or world_position.x >= half_world_size
		or world_position.z < -half_world_size
		or world_position.z >= half_world_size
	):
		return false

	var center_x := floori(
		(world_position.x + half_world_size) / TERRAIN_TILE_SIZE
	)
	var center_z := floori(
		(world_position.z + half_world_size) / TERRAIN_TILE_SIZE
	)
	for offset in MATERIAL_EDIT_NEIGHBORS:
		var tile_x: int = center_x + offset.x
		var tile_z: int = center_z + offset.y
		if (
			tile_x < 0
			or tile_x >= TERRAIN_TILES_PER_AXIS
			or tile_z < 0
			or tile_z >= TERRAIN_TILES_PER_AXIS
		):
			continue

		var proportions := _increase_material_proportion(
			_terrain_compositions_image.get_pixel(tile_x, tile_z),
			material_index
		)
		_terrain_compositions_image.set_pixel(tile_x, tile_z, proportions)
		var instance_index := tile_z * TERRAIN_TILES_PER_AXIS + tile_x
		_terrain_multimesh.set_instance_custom_data(
			instance_index,
			_terrain_compositions_image.get_pixel(tile_x, tile_z)
		)

	_terrain_compositions_texture.update(_terrain_compositions_image)
	return true


func _increase_material_proportion(
	proportions: Color,
	material_index: int
) -> Color:
	var weights := Vector3(proportions.r, proportions.g, proportions.b)
	weights /= weights.x + weights.y + weights.z
	var available_proportion := 1.0 - weights[material_index]
	var increase := minf(MATERIAL_EDIT_AMOUNT, available_proportion)
	if increase <= 0.0:
		return Color(weights.x, weights.y, weights.z, 1.0)

	for index in range(3):
		if index == material_index:
			continue
		weights[index] = maxf(
			0.0,
			weights[index]
				- increase * weights[index] / available_proportion
		)
	weights[material_index] += increase
	return Color(weights.x, weights.y, weights.z, 1.0)


func _smooth_transition(start: float, end: float, value: float) -> float:
	var t := clampf((value - start) / (end - start), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
