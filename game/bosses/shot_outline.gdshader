shader_type canvas_item;
// Run 19 A: a 1 px dark outline round a shot's sprite (brief: "Every shot has a 1-px dark outline so it reads on any background").
// Alpha stays 0 or 255: a transparent texel next to an opaque one becomes the ink colour.
uniform vec4 ink : source_color = vec4(0.07, 0.03, 0.10, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		float n = texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a
			+ texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a
			+ texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		COLOR = n > 0.5 ? ink : vec4(0.0);
	} else {
		COLOR = vec4(c.rgb, 1.0) * COLOR;
		COLOR.a = 1.0;
	}
}
