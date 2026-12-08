shader_type spatial;

uniform sampler2D terrain_proportions_texture : filter_linear, repeat_disable;
uniform vec2 terrain_world_origin;
uniform vec2 terrain_world_size;
uniform vec3 water_color = vec3(0.10, 0.32, 0.68);
uniform vec3 sand_color = vec3(0.73, 0.64, 0.43);
uniform vec3 land_color = vec3(0.31, 0.46, 0.28);
uniform float water_roughness = 0.98;
uniform float sand_roughness = 0.82;
uniform float land_roughness = 0.86;

varying vec2 world_position_xz;


void vertex() {
	world_position_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}


void fragment() {
	vec2 terrain_uv = (world_position_xz - terrain_world_origin) / terrain_world_size;
	vec3 proportions = max(
		texture(terrain_proportions_texture, terrain_uv).rgb,
		vec3(0.0)
	);
	float total = max(proportions.r + proportions.g + proportions.b, 0.0001);
	proportions /= total;

	float substrate_weight = proportions.g + proportions.b;
	vec3 substrate_color = (
		sand_color * proportions.g
		+ land_color * proportions.b
	) / max(substrate_weight, 0.0001);
	vec3 darkened_terrain = substrate_color * (1.0 - 0.4 * proportions.r);
	float blue_transition = smoothstep(0.7, 1.0, proportions.r);
	ALBEDO = mix(darkened_terrain, water_color, blue_transition);
	ROUGHNESS = (
		water_roughness * proportions.r
		+ sand_roughness * proportions.g
		+ land_roughness * proportions.b
	);
}
