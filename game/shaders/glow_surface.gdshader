shader_type canvas_item;
// Run 36 lane L (docs/goal36/LIGHT_RULES.md L3, L4; DarkGlow): how a glow lights a painted picture in a dark place.
// The picture is dimmed by its self_modulate (the area's ambient, so the world is dark). Godot's stock 2D light then multiplies the light by that
// DIMMED colour, and a dark picture stays dark however bright the light (the first Run 36 stills: no visible light). lit_surface.gdshader
// (Run 10) gets round it with a flat `wash`, which paints a disc over empty stone (they read as orbs). Here the light adds
//   light colour x energy x (the picture's OWN, undimmed texel) x gain
// so inside the glow the painting returns, in the light's colour, with every bark ridge and leaf of the drawing intact: the same as
// "CanvasModulate dark + stock light", but per picture, so the hero, the enemies and the danger marks (which carry no darkness) are untouched.
// The light's flat bands (BandedLight / the shaped light textures) give the steps. No light near: COLOR is untouched.

uniform float gain : hint_range(0.0, 4.0) = 1.0;

void light() {
	vec4 t = texture(TEXTURE, UV);
	vec3 add = LIGHT_COLOR.rgb * LIGHT_ENERGY * t.rgb * gain;
	LIGHT = vec4(add, LIGHT_COLOR.a);
}
