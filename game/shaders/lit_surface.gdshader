shader_type canvas_item;
// Run 10 lane E: a surface that SHOWS light even when it is near black (the labs' back wall and stone). Godot's default 2D light
// multiplies the light by the surface colour, so on dark navy a laser lights almost nothing. Here every light adds
//   light colour x energy x (surface colour x albedo_k + wash)
// so the light's own colour washes the surface in the light's flat bands (BandedLight: stepped falloff + ordered-dither edges, never
// a smooth gradient). The surface's own colour (fragment) is untouched: with no light near, it looks exactly as before.

uniform float wash : hint_range(0.0, 2.0) = 0.3;
uniform float albedo_k : hint_range(0.0, 4.0) = 1.0;

// Run 25 L: `cap` (1 = off, the labs) holds what one light may add so the lit pixel stays under cap (a bright candle stick no longer
// blows to white beside its own flame; the room's danger, drawn at full, stays the brightest). Scaled as a whole: the light keeps its hue.
uniform float cap : hint_range(0.0, 1.0) = 1.0;
// Run 25 L (the lead, 11:45: "the dim kills painted light"): a room's ambient as a TONE, not a multiply: the picture's dark and middle
// colours are tinted (tone_dark, tone_mid: the cool shadow) and its light colours (a painted shaft, lit stone, a window) are left as painted.
// Three flat steps by the colour's brightness (sRGB luma under tone_t1, under tone_t2, above): a palette colour always lands in one step.
uniform bool tone_on = false;
uniform vec3 tone_dark = vec3(1.0);
uniform vec3 tone_mid = vec3(1.0);
uniform float tone_t1 = 0.22;
uniform float tone_t2 = 0.45;

// Run 25 L (the lead, the Yard: "moonlit must read at a glance"): moonlight from straight above lands only on the TOP rows of the picture's
// shapes (the stones' tops, the wall copings, a ledge): a pixel whose pixel 1 (or 2) rows above is empty takes top_rim (full on the first
// row, half on the second). No wash over the rest, no hard edge of its own: it follows the drawing. top_rim black = off (the labs).
uniform vec3 top_rim : source_color = vec3(0.0);

void fragment() {
	if (tone_on) {
		vec3 srgb = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2));
		float l = dot(srgb, vec3(0.3, 0.59, 0.11));
		COLOR.rgb *= l < tone_t1 ? tone_dark : (l < tone_t2 ? tone_mid : vec3(1.0));
	}
	if (top_rim != vec3(0.0) && COLOR.a > 0.5) {
		float a1 = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		float a2 = texture(TEXTURE, UV - vec2(0.0, 2.0 * TEXTURE_PIXEL_SIZE.y)).a;
		float k = a1 < 0.5 ? 1.0 : (a2 < 0.5 ? 0.5 : 0.0);
		COLOR.rgb += top_rim * k;
	}
}

void light() {
	vec3 add = LIGHT_COLOR.rgb * LIGHT_ENERGY * (COLOR.rgb * albedo_k + vec3(wash));
	float room = max(cap - max(COLOR.r, max(COLOR.g, COLOR.b)), 0.0);
	float top = max(add.r, max(add.g, add.b));
	if (cap < 1.0 && top > room) { add *= room / max(top, 0.0001); }
	LIGHT = vec4(add, LIGHT_COLOR.a);
}
