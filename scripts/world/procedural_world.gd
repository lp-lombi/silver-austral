extends Node2D

@export var world_seed: int = 1337
@export_range(0, 4, 1) var chunk_radius: int = 1

const CHUNK_SIZE := 2560
const SAMPLE_STRIDE := 10
const SAMPLES_PER_CHUNK := CHUNK_SIZE / SAMPLE_STRIDE
const GENERATOR_VERSION := 1


func _ready() -> void:
	var continent_noise := FastNoiseLite.new()
	continent_noise.seed = world_seed
	continent_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	continent_noise.frequency = 0.00036
	continent_noise.fractal_octaves = 4

	var detail_noise := FastNoiseLite.new()
	detail_noise.seed = world_seed + 1
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail_noise.frequency = 0.0012
	detail_noise.fractal_octaves = 3

	var moisture_noise := FastNoiseLite.new()
	moisture_noise.seed = world_seed + 2
	moisture_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	moisture_noise.frequency = 0.0005

	for chunk_y in range(-chunk_radius, chunk_radius + 1):
		for chunk_x in range(-chunk_radius, chunk_radius + 1):
			_build_chunk(
				Vector2i(chunk_x, chunk_y),
				continent_noise,
				detail_noise,
				moisture_noise
			)


func _build_chunk(
	chunk_coords: Vector2i,
	continent_noise: FastNoiseLite,
	detail_noise: FastNoiseLite,
	moisture_noise: FastNoiseLite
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
				continent_noise.get_noise_2d(world_x, world_y) * 0.78
				+ detail_noise.get_noise_2d(world_x, world_y) * 0.22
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
	chunk.add_child(surface)
	add_child(chunk)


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
