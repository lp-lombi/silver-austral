shader_type canvas_item;

uniform vec2 ground_contact_local = vec2(0.0);
varying float ground_contact_canvas_y;


void vertex() {
	vec2 contact_world = (MODEL_MATRIX * vec4(ground_contact_local, 0.0, 1.0)).xy;
	ground_contact_canvas_y = (CANVAS_MATRIX * vec4(contact_world, 0.0, 1.0)).y;
}


void light() {
	bool light_from_below = LIGHT_POSITION.y > ground_contact_canvas_y;
	if (LIGHT_IS_DIRECTIONAL || light_from_below) {
		float diffuse = max(0.0, dot(NORMAL, LIGHT_DIRECTION));
		LIGHT = vec4(LIGHT_COLOR.rgb * COLOR.rgb * LIGHT_ENERGY * diffuse, LIGHT_COLOR.a);
	} else {
		LIGHT = vec4(0.0);
	}
}
