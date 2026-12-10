// G3.5 (revised): the arena edge as LIGHT, not lines. One additive quad the
// size of arena + reach; alpha peaks exactly on the boundary and fades over
// `reach` pixels BOTH ways, so it reads as a glowing hangar field edge, never
// as a drawn line (standing "no lines" order, G2.0 / a75a5e8).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec2 quad_size = vec2(1340.0, 828.0);   // set from code: arena + 2*reach
uniform vec2 arena_size = vec2(1280.0, 768.0);  // set from code: real arena
uniform float reach : hint_range(1.0, 120.0) = 30.0;
uniform float pulse = 0.0;                      // 0..1 breathing, set per frame
uniform vec4 col : source_color = vec4(0.25, 0.75, 1.0, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * quad_size;
	// signed distance to the arena rectangle (positive inside the boundary)
	vec2 d = arena_size * 0.5 - abs(p);
	float s = max(d.x, d.y);
	// glow peaks exactly at the boundary, falls off over `reach` both ways
	float g = 1.0 - smoothstep(0.0, reach, abs(s));
	g *= g;
	// premultiplied additive output (ALPHA stays 1.0; brightness is in RGB)
	float a = g * (0.42 + 0.16 * pulse);
	ALBEDO = col.rgb * a;
	ALPHA = 1.0;
}
