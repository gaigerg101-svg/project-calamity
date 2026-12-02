shader_type canvas_item;
render_mode blend_add;
// Run 16 lane C: the arena's `light` layer (game/world/arena/arena_stack.gd): added over the play layer (light is the one place the pixel rules
// allow translucency). The stage change uses the same ordered-dither dissolve as the other layers (arena_layer.gdshader).
uniform float k = 1.0;
uniform bool inverse = false;
// Run 16 C s3: nothing of this layer is drawn at or east of this WORLD x (the Hall's plates end where its east wall is broken open)
uniform float cut_x = 1000000.0;

varying vec2 v_px;
varying float v_world_x;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	v_px = VERTEX;
	v_world_x = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
}

void fragment() {
	ivec2 p = ivec2(int(mod(floor(v_px.x), 4.0)), int(mod(floor(v_px.y), 4.0)));
	float t = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	bool show = t < k;
	if (inverse) {
		show = !show;
	}
	if (v_world_x >= cut_x) {
		show = false;
	}
	if (!show) {
		discard;
	}
}
