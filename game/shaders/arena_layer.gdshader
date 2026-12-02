shader_type canvas_item;
// Run 16 lane C: one arena layer (game/world/arena/arena_stack.gd). Two jobs, both in whole pixels:
//   1. a dropped-in PNG's alpha is snapped to 0 or 255 (zero-mixel rule 3), so a soft-edged mock-up still draws as pixel art;
//   2. the stage change: an ordered-dither dissolve. `k` is the share of pixels shown (4x4 Bayer on the layer's own pixels, so the pattern
//      travels with the layer and never crawls); `inverse` shows the other pixels (the old stage leaves through the holes the new one fills).
uniform float k = 1.0;
uniform bool inverse = false;
// Run 16 C s3: nothing of this layer is drawn at or east of this WORLD x (the Hall's plates end where its east wall is broken open)
uniform float cut_x = 1000000.0;
// Run 17 C (critic B2: "a flat plain wall face" in the passage): with a cut texture the cut follows the hole: only the rows cut_y0..
// cut_y0 + rows are cut, each from its own left edge (R channel, world x) to the east; above and beside the hole the painting stays.
uniform sampler2D cut_tex : filter_nearest;
uniform bool cut_rows = false;
uniform float cut_y0 = 0.0;
uniform int cut_n = 0;

varying vec2 v_px;
varying float v_world_x;
varying float v_world_y;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	v_px = VERTEX;
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0);
	v_world_x = w.x;
	v_world_y = w.y;
}

void fragment() {
	ivec2 p = ivec2(int(mod(floor(v_px.x), 4.0)), int(mod(floor(v_px.y), 4.0)));
	float t = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	bool show = t < k;
	if (inverse) {
		show = !show;
	}
	if (cut_rows) {
		int r = int(floor(v_world_y - cut_y0));
		if (r >= 0 && r < cut_n && v_world_x >= texelFetch(cut_tex, ivec2(r, 0), 0).r) {
			show = false;
		}
	} else if (v_world_x >= cut_x) {
		show = false;
	}
	if (!show || COLOR.a < 0.5) {
		discard;
	}
	COLOR.a = 1.0;
}
