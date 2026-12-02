shader_type canvas_item;
render_mode unshaded;
// Run 14 lane B: the cloud bank a cut hides in (FINALE.md 15.3, T4: no black screen, no flash). A pale bank whose top edge rises through the frame, covers
// it, and whose bottom edge then rises away. Pass 2 (lead: "a zigzag chevron pattern, not cloud"): the edge and the banks inside are rows of round
// scallops (|sin| humps of mixed widths), each row a flat tone, like banked cumulus. Flat colours, alpha 0 or 1, a 1 px dithered rim only.

// mid values (critic: the pale bank lifted the screen from 28 to 153, a slow flash): lane A's storm cloud tones
uniform vec3 pale = vec3(0.463, 0.498, 0.620);
uniform vec3 mid = vec3(0.369, 0.416, 0.565);
uniform vec3 shade = vec3(0.290, 0.341, 0.498);
uniform float top = 400.0;     // the top edge of the bank (screen y); rises from 400 to -70
uniform float bottom = 470.0;  // the bottom edge; rises from 470 to -70 when it tears open

float humps(float x, float seed) {
	// round tops: three widths of |sin| added, 0..1
	return (abs(sin(x * 0.026 + seed)) * 0.55 + abs(sin(x * 0.061 + seed * 2.3)) * 0.3 + abs(sin(x * 0.137 + seed * 4.1)) * 0.15);
}

void fragment() {
	float x = floor(FRAGCOORD.x);
	float y = floor(FRAGCOORD.y);
	float edge_top = top + 30.0 - humps(x, 0.7) * 34.0;
	float edge_bot = bottom - 30.0 + humps(x, 2.9) * 30.0;
	bool inside = y > edge_top && y < edge_bot;
	// banks inside: every 46 px a new row of humps, alternating tones, each row a little offset
	float d = y - edge_top;
	float row = floor((d + humps(x + 90.0, 1.9) * 26.0) / 46.0);
	float m = mod(row, 3.0);
	vec3 c = m < 0.5 ? pale : (m < 1.5 ? mid : shade);
	if (d < 3.0) {
		c = vec3(0.561, 0.596, 0.706);  // a bright rim on the leading edge
	}
	COLOR = vec4(pow(c, vec3(2.2)), inside ? 1.0 : 0.0);
}
