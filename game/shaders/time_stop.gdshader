shader_type canvas_item;
render_mode unshaded;
// Night 02 B4: the screen of Desire's time stop. A full-screen quad in the WORLD canvas, drawn just under the hero and Desire
// (game/world/lighting/time_stop_fx.gd puts it there), so everything below it (the room, the lights, the held hazards) is
// graded and the hero and Desire stay as they are. It only does colour maths on the screen's own pixels: no scale, no rotation,
// no resampling (nearest, SCREEN_UV of a 640 x 360 viewport). `unshaded` so the room's CanvasModulate and lights do not
// dim it a second time (the screen texture already holds them).
//   invert  : 1 = the negative (the 2-frame beat at the moment time stops)
//   desat   : 0..1 towards grey (the world drained while it is held)
//   tint_k  : 0..1 towards the tint colour (a flat gold cast)
//   flash   : 0..1 towards white (the release beat)
// The values are stepped by the script (a few flat levels), never eased.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform float invert : hint_range(0.0, 1.0) = 0.0;
uniform float desat : hint_range(0.0, 1.0) = 0.0;
uniform float tint_k : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint_color : source_color = vec3(0.69, 0.55, 0.34);   // desire_gold (Run 03 B2: gold, not purple)

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	c = mix(c, vec3(1.0) - clamp(c, 0.0, 1.0), invert);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), desat);
	c = mix(c, c * (tint_color * 2.0) + tint_color * 0.06, tint_k);
	c = mix(c, vec3(1.0), flash);
	COLOR = vec4(c, 1.0);
}
