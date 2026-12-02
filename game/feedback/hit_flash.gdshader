shader_type canvas_item;
render_mode unshaded;  // the flash is the brightest thing on screen for its 2-3 ticks: no room light tints it
// Run 11 lane C (FEEL_SPECS C11): the hit flash that KEEPS THE OUTLINE. Every opaque pixel whose four neighbours are opaque turns
// flash_color; a pixel on the silhouette's edge (a neighbour is transparent) keeps its own colour, so the 1 px outline still reads.
// Alpha is untouched (0 or 255: zero-mixel rule 3). Works on region sprites (the neighbours are read in the atlas).

uniform vec4 flash_color : source_color = vec4(0.973, 0.949, 0.878, 1.0);
uniform bool keep_outline = true;
uniform bool rim_only = false;  // the rest of the freeze: only the 1 px edge is lit, the drawing shows (critic b1: a full fill hides too much)

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = TEXTURE_PIXEL_SIZE;
	float n = min(min(texture(TEXTURE, UV + vec2(p.x, 0.0)).a, texture(TEXTURE, UV - vec2(p.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, p.y)).a, texture(TEXTURE, UV - vec2(0.0, p.y)).a));
	bool edge = n < 0.5;
	vec3 rgb = rim_only ? (edge ? flash_color.rgb : c.rgb) : ((keep_outline && edge) ? c.rgb : flash_color.rgb);
	COLOR = vec4(rgb, c.a);
}
