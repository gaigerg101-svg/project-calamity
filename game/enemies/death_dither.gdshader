shader_type canvas_item;
// Run 31 F (R31 ENEMY DEATHS): a dying enemy's body dissolves by a 4x4 Bayer threshold on its own art pixels.
// Every pixel is either drawn as it is or discarded: alpha stays 0 / 255 (zero-mixel rule 3), never a fade of alpha.
uniform float cut : hint_range(0.0, 1.0) = 0.0;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	ivec2 p = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	int i = (p.x & 3) + (p.y & 3) * 4;
	float t = (BAYER[i] + 0.5) / 16.0;
	if (t < cut) {
		discard;
	}
	COLOR = c;
}
