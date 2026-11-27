extends Node2D

const WorldDimensions = preload("res://scripts/world/world_dimensions.gd")
const TreeScript = preload("res://scripts/world/tree.gd")
const TreeTexture = preload("res://assets/arbol1.png")

@export var world_seed: int = 20261127
@export_range(0, 4, 1) var chunk_radius: int = 3

const CHUNK_SIZE := 2560
const SAMPLE_STRIDE := 8
const SAMPLES_PER_CHUNK := CHUNK_SIZE / SAMPLE_STRIDE
const GENERATOR_VERSION := 5
const TREE_GRID_SIZE := 160.0
const TREE_SPAWN_CHANCE := 0.12
const TREE_MIN_HEIGHT := -0.12
const TREE_CLEARANCE_RADIUS := 220.0
const TREE_ALPHA_THRESHOLD := 0.1
const TREE_ALPHA_SIMPLIFY_EPSILON := 24.0


func _ready() -> void:
	var tree_shadow_polygons := _build_tree_shadow_polygons()
	if tree_shadow_polygons.is_empty():
		push_error("Could not generate shadow silhouettes from assets/arbol1.png.")
		return

	var continent_noise := FastNoiseLite.new()
	continent_noise.seed = world_seed
	continent_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	continent_noise.frequency = 0.00036
	continent_noise.fractal_octaves = 4

	var detail_noise := FastNoiseLite.new()
	detail_noise.seed = world_seed + 1
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail_noise.frequency = 0.0028
	detail_noise.fractal_octaves = 4

	var moisture_noise := FastNoiseLite.new()
	moisture_noise.seed = world_seed + 2
	moisture_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	moisture_noise.frequency = 0.0007

	for chunk_y in range(-chunk_radius, chunk_radius + 1):
		for chunk_x in range(-chunk_radius, chunk_radius + 1):
			_build_chunk(
				Vector2i(chunk_x, chunk_y),
				continent_noise,
				detail_noise,
				moisture_noise,
				tree_shadow_polygons
			)

func _build_chunk(
	chunk_coords: Vector2i,
	continent_noise: FastNoiseLite,
	detail_noise: FastNoiseLite,
	moisture_noise: FastNoiseLite,
	tree_shadow_polygons: Array[PackedVector2Array]
) -> void:
	var image := Image.create(
		SAMPLES_PER_CHUNK,
		SAMPLES_PER_CHUNK,
		false,
		Image.FORMAT_RGBA8
	)
	var chunk_origin := (
		Vector2(chunk_coords) * CHUNK_SIZE
		- Vector2.ONE * (CHUNK_SIZE / 2.0)
	)

	for y in range(SAMPLES_PER_CHUNK):
		var world_y := int(chunk_origin.y) + y * SAMPLE_STRIDE
		for x in range(SAMPLES_PER_CHUNK):
			var world_x := int(chunk_origin.x) + x * SAMPLE_STRIDE
			var height := (
				continent_noise.get_noise_2d(world_x, world_y) * 0.7
				+ detail_noise.get_noise_2d(world_x, world_y) * 0.3
			)
			var moisture := moisture_noise.get_noise_2d(world_x, world_y)
			image.set_pixel(x, y, _terrain_color(height, moisture))

	var chunk := Node2D.new()
	chunk.name = "Chunk_%d_%d" % [chunk_coords.x, chunk_coords.y]
	chunk.set_meta("generator_version", GENERATOR_VERSION)
	chunk.position = chunk_origin

	var surface := Sprite2D.new()
	surface.texture = ImageTexture.create_from_image(image)
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	surface.centered = false
	surface.scale = Vector2.ONE * SAMPLE_STRIDE
	surface.light_mask = WorldDimensions.ALL_LIGHTS_MASK
	chunk.add_child(surface)
	_add_chunk_trees(
		chunk,
		chunk_coords,
		chunk_origin,
		continent_noise,
		detail_noise,
		tree_shadow_polygons
	)
	add_child(chunk)


func _add_chunk_trees(
	chunk: Node2D,
	chunk_coords: Vector2i,
	chunk_origin: Vector2,
	continent_noise: FastNoiseLite,
	detail_noise: FastNoiseLite,
	tree_shadow_polygons: Array[PackedVector2Array]
) -> void:
	var tree_rng := RandomNumberGenerator.new()
	tree_rng.seed = absi(
		world_seed
		+ chunk_coords.x * 73856093
		+ chunk_coords.y * 19349663
	)
	var cells_per_chunk := int(float(CHUNK_SIZE) / TREE_GRID_SIZE)
	var jitter_limit := TREE_GRID_SIZE * 0.3

	for cell_y in range(cells_per_chunk):
		for cell_x in range(cells_per_chunk):
			if tree_rng.randf() > TREE_SPAWN_CHANCE:
				continue

			var local_position := Vector2(
				(float(cell_x) + 0.5) * TREE_GRID_SIZE
					+ tree_rng.randf_range(-jitter_limit, jitter_limit),
				(float(cell_y) + 0.5) * TREE_GRID_SIZE
					+ tree_rng.randf_range(-jitter_limit, jitter_limit)
			)
			var tree_position := chunk_origin + local_position
			if (
				absf(tree_position.x) < TREE_CLEARANCE_RADIUS
				and absf(tree_position.y) < TREE_CLEARANCE_RADIUS
			):
				continue

			var terrain_height := (
				continent_noise.get_noise_2d(tree_position.x, tree_position.y) * 0.7
				+ detail_noise.get_noise_2d(tree_position.x, tree_position.y) * 0.3
			)
			if terrain_height < TREE_MIN_HEIGHT:
				continue

			var tree := StaticBody2D.new()
			tree.set_script(TreeScript)
			tree.name = "Tree_%d_%d" % [
				roundi(tree_position.x),
				roundi(tree_position.y),
			]
			tree.position = local_position
			tree.scale = Vector2.ONE * tree_rng.randf_range(0.8, 1.2)
			tree.set("shadow_polygons", tree_shadow_polygons)
			chunk.add_child(tree)


func _build_tree_shadow_polygons() -> Array[PackedVector2Array]:
	var tree_image := TreeTexture.get_image()
	if tree_image.is_empty():
		push_error("Tree texture has no readable image data.")
		return []

	var alpha_bitmap := BitMap.new()
	alpha_bitmap.create_from_image_alpha(tree_image, TREE_ALPHA_THRESHOLD)
	var opaque_polygons := alpha_bitmap.opaque_to_polygons(
		Rect2i(0, 0, tree_image.get_width(), tree_image.get_height()),
		TREE_ALPHA_SIMPLIFY_EPSILON
	)

	var shadow_polygons: Array[PackedVector2Array] = []
	var image_size := Vector2(tree_image.get_size())
	var largest_shadow_polygon := PackedVector2Array()
	var largest_polygon_area := 0.0
	for alpha_polygon in opaque_polygons:
		if alpha_polygon.size() < 3:
			continue

		var shadow_polygon := PackedVector2Array()
		for pixel_point in alpha_polygon:
			shadow_polygon.append(Vector2(
				(pixel_point.x - image_size.x * 0.5) * WorldDimensions.TREE_ASSET_SCALE,
				(pixel_point.y - image_size.y) * WorldDimensions.TREE_ASSET_SCALE
			))

		var polygon_area := _polygon_area(shadow_polygon)
		if polygon_area > largest_polygon_area:
			largest_shadow_polygon = shadow_polygon
			largest_polygon_area = polygon_area

	if largest_shadow_polygon.size() >= 3:
		shadow_polygons.append(largest_shadow_polygon)

	return shadow_polygons


func _polygon_area(points: PackedVector2Array) -> float:
	var doubled_area := 0.0
	for index in range(points.size()):
		var current := points[index]
		var next := points[(index + 1) % points.size()]
		doubled_area += current.x * next.y - next.x * current.y
	return absf(doubled_area) * 0.5


func _terrain_color(height: float, moisture: float) -> Color:
	var grass := Color(0.30, 0.43, 0.27).lerp(
		Color(0.37, 0.50, 0.30),
		_smooth_transition(-0.4, 0.4, moisture)
	)
	var color := Color(0.08, 0.16, 0.25).lerp(
		Color(0.18, 0.36, 0.40),
		_smooth_transition(-0.48, -0.28, height)
	)
	color = color.lerp(Color(0.68, 0.62, 0.43), _smooth_transition(-0.24, -0.12, height))
	color = color.lerp(grass, _smooth_transition(-0.12, 0.02, height))
	color = color.lerp(Color(0.40, 0.43, 0.36), _smooth_transition(0.34, 0.58, height))
	return color


func _smooth_transition(start: float, end: float, value: float) -> float:
	var t := clampf((value - start) / (end - start), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
