shader_type canvas_item;
// G3.4: fake depth-of-field for the 3-D layer. This Godot build's Environment
// has NO dof_blur_* properties (verified via property list, like vignette_*),
// so the defocus lives here as a radial blur on the bg3d_rect display surface:
// razor sharp in a central focus zone, softer toward the edges. Pause eases
// `amount` to 1 (the world leans out of focus behind the pause menu); a boss
// death pulses it briefly. The 2-D world + HUD draw outside this surface, so
// they stay crisp (Max Payne rule).
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float max_radius = 3.4;          // px of blur at full amount (1080p-ish)
uniform vec2 focus = vec2(0.5, 0.5);
uniform float aspect = 1.777;

const int TAPS = 12;

// NOTE: Godot's shader language forbids `return` inside processor functions
// (compile error: "Using 'return' in the 'fragment' processor function is
// incorrect"), so the cheap path is a branch around the tap loop, not an
// early out. When amount ~ 0 the branch skips all taps: normal play pays
// one texture fetch + a few ALU ops.
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	// aspect-corrected distance from the focus point: 0 in the middle, 1 far out
	vec2 dv = (UV - focus) * vec2(aspect, 1.0);
	float mask = smoothstep(0.10, 0.62, length(dv));
	float rad = amount * max_radius * mask;
	vec3 acc = base.rgb;
	if (rad >= 0.05) {
		// 12-tap golden-angle spiral: even disc coverage, no directional banding
		vec2 px = TEXTURE_PIXEL_SIZE * rad;
		for (int i = 0; i < TAPS; i++) {
			float fi = float(i) + 0.5;
			float ang = fi * 2.39996323;
			float rr = sqrt(fi / float(TAPS));
			acc += texture(TEXTURE, UV + vec2(cos(ang), sin(ang)) * rr * px).rgb;
		}
		acc /= float(TAPS + 1);
	}
	COLOR = vec4(acc, base.a);
}
