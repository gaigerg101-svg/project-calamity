shader_type canvas_item;
// Run 45 lane B: the boss's dither dissolve (zero-mixel: every pixel is kept as drawn, turned to an opaque ember colour for a moment, or removed; alpha stays 0 or 255).
// A binary threshold per 2x2 world-pixel block (a hash, so no regular lattice of dots shows), biased bottom-up by `rise` so the body burns away from the feet to the crown.
// `progress` 0..1 is driven by BossDeath.dissolve(). The pattern is in WORLD pixels: it stays put while the boss moves.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float feet_y = 0.0;      // world y of the boss's feet
uniform float height_px = 96.0;  // how tall the body is (the rise runs over this)
uniform float rise : hint_range(0.0, 1.0) = 0.5;
uniform float edge : hint_range(0.0, 0.5) = 0.14;
uniform vec4 ember_hot : source_color = vec4(1.0, 0.71, 0.19, 1.0);
uniform vec4 ember_dark : source_color = vec4(0.54, 0.27, 0.06, 1.0);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 c = COLOR;  // Godot already multiplied the vertex colour (the item's tint) by the texture
	if (progress > 0.0 && c.a > 0.0) {
		float n = hash2(floor(wpos / 2.0));
		float h = clamp((feet_y - wpos.y) / max(height_px, 1.0), 0.0, 1.0);
		float th = mix(n, h, rise);
		float p = progress * (1.0 + edge * 2.0) - edge;
		if (th < p - edge) {
			c.a = 0.0;
		} else if (th < p - edge * 0.3) {
			c = vec4(ember_dark.rgb, 1.0);  // the block burns to a dark coal first ...
		} else if (th < p) {
			c = vec4(ember_hot.rgb, 1.0);   // ... and flares for a moment as it goes (a thin band: sparks, not a screen of dots)
		}
	}
	COLOR = c;
}
