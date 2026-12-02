shader_type canvas_item;
render_mode unshaded;
// Run 10 lane E: the room-change iris (fx_picks row 32, pixelfx transitions/iris, MIT, ported as a shader at the game's own 640x360).
// A round hole on the hero; outside it the palette's night ink; the hole's edge is a lit rim in 3 flat 1-2 px bands (steel, lavender,
// dusk) with a gold glint ring while it breathes. Every pixel is one palette colour at alpha 0 or 1: no blend, no gradient.

uniform vec2 center = vec2(320.0, 180.0);  // screen pixels
uniform float radius = 400.0;              // whole pixels
uniform bool glint = false;
uniform vec3 ink : source_color = vec3(0.043, 0.035, 0.071);     // #0b0912 (near-black ink, E-4)
uniform vec3 rim_in : source_color = vec3(0.710, 0.706, 0.816);  // #b5b4d0
uniform vec3 rim_mid : source_color = vec3(0.463, 0.424, 0.596); // #766c98
uniform vec3 rim_out : source_color = vec3(0.180, 0.153, 0.259); // #2e2742
uniform vec3 gold : source_color = vec3(1.0, 0.788, 0.204);      // #ffc934

void fragment() {
	vec2 px = floor(UV * vec2(640.0, 360.0)) + 0.5;
	float d = length(px - center);
	float r = floor(radius);
	if (d < r) {
		COLOR = vec4(0.0);
	} else if (d < r + 1.0) {
		COLOR = vec4(glint ? gold : rim_in, 1.0);
	} else if (d < r + 3.0) {
		COLOR = vec4(rim_mid, 1.0);
	} else if (d < r + 5.0) {
		COLOR = vec4(rim_out, 1.0);
	} else {
		COLOR = vec4(ink, 1.0);
	}
}
