shader_type canvas_item;
// Run 53 lane V (F2 WORLD > R53 LOOK; VISUAL.md 1 + Dead Cells' contrast ladder: "collisions contrast strongly with the background"): the SKY's light on a
// play picture. The source is the painted sky (the low sun on the trail, the aurora on the ridge, the cavern's cold light in the mountain). A texel takes
// `rim` by how near it is under an EMPTY texel above it (a ledge's top, a rock's crown): the top row by `k_top`, then a lit face fading in flat steps
// joined by a 2x2 / 4x4 ordered dither down to `depth` px (0 = the top row only). The side that faces the key (`key_x` -1 = light from the left) takes
// `k_side`. A per-pixel fixed map in sRGB on whole texels; alpha stays 0/255; no colour comes from a neighbour.
// light() = game/shaders/glow_surface.gdshader exactly (the room's pools on the play picture read as they did).

uniform vec3 rim = vec3(0.85, 0.75, 0.68);  // sRGB
uniform float k_top : hint_range(0.0, 1.0) = 0.35;
uniform float k_side : hint_range(0.0, 1.0) = 0.0;
uniform float key_x = -1.0;
uniform float depth = 0.0;  // px of lit face under the top row (0..16)
uniform float step_depth = 0.0;  // the broad VALUE STEP: down to this many px under an empty texel (<= 48) the mass is one ramp step lighter, half-dithered
uniform float k_step : hint_range(0.0, 1.0) = 0.0;
uniform float gain : hint_range(0.0, 4.0) = 1.6;
uniform vec3 deep_col = vec3(0.07, 0.08, 0.16);  // sRGB: the mass's own shadow deep inside it (the trail's flat slab recedes)
uniform float k_deep : hint_range(0.0, 1.0) = 0.0;
uniform float k_below : hint_range(0.0, 1.0) = 0.0;  // > 0: the screen's lower part (below `below_from` of the view) recedes toward deep_col: looking down a shaft
uniform float below_from : hint_range(0.0, 1.0) = 0.62;  // > 0: texels with no empty texel within 48 px above go toward deep_col, half-dithered

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
const float PROBE[12] = float[12](1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0, 32.0, 40.0, 48.0);

void fragment() {
	vec4 c = COLOR;
	if (c.a > 0.5) {
		vec2 px = 1.0 / vec2(textureSize(TEXTURE, 0));
		vec2 t = floor(UV / px);
		float th = (BAYER[int(mod(t.y, 4.0)) * 4 + int(mod(t.x, 4.0))] + 0.5) / 16.0;
		float k = 0.0;
		// the nearest empty texel above, within `depth` (+1 for the top row)
		float d = 99.0;
		float reach = max(depth + 1.0, step_depth);
		for (int i = 0; i < 12; i++) {
			if (PROBE[i] > reach) {
				break;
			}
			if (texture(TEXTURE, UV - vec2(0.0, PROBE[i] * px.y)).a < 0.5) {
				d = PROBE[i];
				break;
			}
		}
		if (d <= 1.0) {
			k = k_top;
		} else if (d <= depth + 1.0) {
			float f = 1.0 - (d - 1.0) / max(depth, 1.0);  // 1 just under the top row -> 0 at `depth`
			k = (f * 0.6 > th) ? k_top * 0.55 : 0.0;
		}
		if (k == 0.0 && d < 99.0 && d <= step_depth && k_step > 0.0) {
			// the value step, fading down the band in 3 ordered-dither densities (never a hard edge at its foot): a third of the way full / half,
			// two thirds half, the last third a quarter of the texels at half
			float u = d / max(step_depth, 1.0);
			if (u <= 0.34) {
				k = (th < 0.5) ? k_step : k_step * 0.5;
			} else if (u <= 0.67) {
				k = (th < 0.5) ? k_step * 0.5 : 0.0;
			} else {
				k = (th < 0.25) ? k_step * 0.5 : 0.0;
			}
		}
		if (k_side > 0.0 && texture(TEXTURE, UV + vec2(key_x * px.x, 0.0)).a < 0.5) {
			k = max(k, k_side);
		}
		if (k > 0.0) {
			vec3 s = pow(max(c.rgb, vec3(0.0)), vec3(1.0 / 2.2));  // HDR 2D draws the canvas in linear light
			c.rgb = pow(mix(s, rim, k), vec3(2.2));
		} else if (k_below > 0.0 && SCREEN_UV.y > below_from) {
			// a value falloff down the screen in 3 dither densities (never a hard edge): the wall under him darker and deeper than the wall at his height
			float u = (SCREEN_UV.y - below_from) / max(1.0 - below_from, 0.001);
			float kb = 0.0;
			if (u > 0.66) {
				kb = (th < 0.5) ? k_below : k_below * 0.5;
			} else if (u > 0.33) {
				kb = (th < 0.5) ? k_below * 0.5 : 0.0;
			} else {
				kb = (th < 0.25) ? k_below * 0.5 : 0.0;
			}
			vec3 s3 = pow(max(c.rgb, vec3(0.0)), vec3(1.0 / 2.2));
			c.rgb = pow(mix(s3, deep_col, kb), vec3(2.2));
		} else if (k_deep > 0.0 && reach >= 48.0 && d >= 32.0) {
			// deep in the mass: into its shadow in three densities (32-40 px a quarter of the texels at half, 48 px half, beyond: half / full)
			float kd = 0.0;
			if (d > 98.0) {
				kd = (th < 0.5) ? k_deep : k_deep * 0.5;
			} else if (d >= 48.0) {
				kd = (th < 0.5) ? k_deep * 0.5 : 0.0;
			} else {
				kd = (th < 0.25) ? k_deep * 0.5 : 0.0;
			}
			vec3 s2 = pow(max(c.rgb, vec3(0.0)), vec3(1.0 / 2.2));
			c.rgb = pow(mix(s2, deep_col, kd), vec3(2.2));
		}
	}
	COLOR = c;
}

void light() {
	vec4 t = texture(TEXTURE, UV);
	vec3 add = LIGHT_COLOR.rgb * LIGHT_ENERGY * t.rgb * gain;
	LIGHT = vec4(add, LIGHT_COLOR.a);
}
