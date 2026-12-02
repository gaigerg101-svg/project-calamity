shader_type canvas_item;
// Night 02 B4: rain that stops at the first floor. Every rain tile (far and near) carries this material. A one-row map, one texel per
// world column of the room, holds the y of the first solid tile or plank under the ceiling in that column (the room script
// casts one physics ray per column when it loads); a pixel of rain that is level with or below that y is discarded, so a streak
// ends on the platform or the floor where its splash is, nothing falls through stone, and the space under a plank is dry.
// Colour is never touched (the tile's own pixels, alpha 0 or 255): this only cuts. Whole pixels: FRAGCOORD of the 640 x 360 viewport.

uniform sampler2D clip_map : filter_nearest, repeat_disable;
uniform int map_w = 640;               // texels in the map
uniform float x0 = 0.0;                // world x of texel 0
uniform float top_y = 16.0;            // rain starts under the ceiling
uniform vec2 cam_origin = vec2(0.0);   // world position of the screen's top-left pixel
uniform float clip_on = 1.0;           // 0 = the old look (rain over everything), F2 RAIN STOPS AT FLOORS
// Run 11 E-2 (GG's rain room shot: he was dark on dark with streaks over him): no rain in an ellipse round his body, its edge an
// ordered 4 x 4 dither (a pixel of rain is there or it is not), so he reads first. F2 WEATHER > RAIN CLEARS ROUND HIM.
uniform vec2 hero_c = vec2(-9999.0);   // world centre of his body
uniform vec2 clear_r = vec2(20.0, 32.0);
uniform float clear_on = 1.0;
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	if (clear_on > 0.5) {
		vec2 hw = cam_origin + floor(FRAGCOORD.xy);
		float e = length((hw - hero_c) / clear_r);
		if (e < 1.0) {
			discard;
		}
		if (e < 1.45) {
			ivec2 q = ivec2(mod(floor(FRAGCOORD.xy), 4.0));
			float b = (BAYER[q.y * 4 + q.x] + 0.5) / 16.0;
			if (b > (e - 1.0) / 0.45) {
				discard;
			}
		}
	}
	if (clip_on > 0.5) {
		vec2 w = cam_origin + floor(FRAGCOORD.xy);
		if (w.y < top_y) {
			discard;
		}
		int ix = clamp(int(floor(w.x - x0)), 0, map_w - 1);
		vec4 c = texelFetch(clip_map, ivec2(ix, 0), 0);
		float cy = floor(c.r * 255.0 + 0.5) * 256.0 + floor(c.g * 255.0 + 0.5);
		if (w.y >= cy) {
			discard;
		}
	}
}
