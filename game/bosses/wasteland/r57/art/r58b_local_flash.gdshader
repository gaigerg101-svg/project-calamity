shader_type canvas_item;
render_mode unshaded;  // the flash is the brightest thing on screen for its 2 ticks: no room light tints it
// Run 58 lane B (item 1c): the Iron Procession's hit flash ONLY WHERE THE BLOW LANDED. The kept outline-keeping flash (game/feedback/hit_flash.gdshader) filled
// the whole machine's drawing white for 2 ticks on every hull blow and on the kill (it read as a cut-out). This one fills only the opaque pixels within
// radius_px of the blow's contact (center_px, in the TEXTURE's pixels: the sprite's region already applied), its last 3 px a checker (whole pixels,
// alpha untouched: zero-mixel rule 3), and keeps every edge pixel's own colour so the outline still reads.

uniform vec4 flash_color : source_color = vec4(0.973, 0.949, 0.878, 1.0);
uniform vec2 center_px = vec2(-9999.0, -9999.0);
uniform float radius_px = 18.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV / p);
	float n = min(min(texture(TEXTURE, UV + vec2(p.x, 0.0)).a, texture(TEXTURE, UV - vec2(p.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, p.y)).a, texture(TEXTURE, UV - vec2(0.0, p.y)).a));
	bool edge = n < 0.5;
	float d = distance(px, center_px);
	bool inside = d <= radius_px - 3.0 || (d <= radius_px && mod(px.x + px.y, 2.0) < 1.0);
	COLOR = vec4((inside && !edge) ? flash_color.rgb : c.rgb, c.a);
}
