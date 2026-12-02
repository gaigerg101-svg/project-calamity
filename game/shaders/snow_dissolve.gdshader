shader_type canvas_item;
// Run 37 lane A (SNOW_LOOK_RULES S5, S7): the cool sky takes over from the warm one TOP DOWN: a front line sweeps down the picture as `level` rises (the dusk's glow stays at the
// horizon longest); only the front's `edge` rows are dithered (a 4x4 Bayer fixed to the SCREEN's pixels), above it the cool sky is solid, below it the warm one shows.
// Whole pixels, no alpha. `level` 0..1 is quantised to 16 steps by SnowLook.
uniform float level : hint_range(0.0, 1.0) = 0.0;
uniform float edge = 20.0;

float bayer(ivec2 p) {
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[(p.y & 3) * 4 + (p.x & 3)]) + 0.5) / 16.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float rows = 1.0 / TEXTURE_PIXEL_SIZE.y;
	float row = UV.y * rows;
	float cover = level * (rows + edge) - row;  // rows of the front's depth below this row (> edge: solid cool)
	float k = clamp(cover / edge, 0.0, 1.0);
	if (bayer(ivec2(FRAGCOORD.xy)) >= k) {
		discard;
	}
	COLOR = c;
}
