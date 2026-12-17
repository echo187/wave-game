shader_type canvas_item;
// Bullet-time grade (Matrix / Max Payne): hard desaturation, cold silver push,
// blue-shifted shadows, radial smear, chromatic aberration and a highlight bloom.
// Applied to the graded world layer only, so the HUD stays crisp.
uniform float intensity : hint_range(0.0, 1.0) = 0.0;   // 0 = normal, 1 = full bullet-time
uniform float radial    : hint_range(0.0, 0.2)  = 0.0;  // radial blur strength (from screen center)
uniform float samples   : hint_range(3.0, 14.0) = 7.0;  // radial blur tap count
uniform float desat     : hint_range(0.0, 1.0)  = 0.82; // how hard the colour is pulled out
uniform vec2  center    = vec2(0.5, 0.5);
uniform float ca        : hint_range(0.0, 0.03) = 0.0;    // chromatic aberration: radial R/B channel split (UV units)
uniform float chroma    : hint_range(0.0, 0.03) = 0.0;    // #29: boss-phase chromatic kick (outside bullet-time)

void fragment() {
	float I = clamp(intensity, 0.0, 1.0);
	vec3 col = vec3(0.0);

	// --- radial blur + chromatic aberration: sample along the center->pixel axis,
	//     stronger at the edges. CA pulls the R channel outward and B inward along
	//     the same radial (G stays put), folded into the blur taps so smear and
	//     fringe share one pass; both scale with intensity so they fade together. ---
	if (I > 0.002 && radial > 0.0) {
		vec2 dir = SCREEN_UV - center;
		float amt = radial * I * length(dir);
		vec2 offR = dir * (ca * I);   // red outward, blue inward, zero at center
		vec2 offB = -offR;
		float n = max(3.0, floor(samples));
		float wsum = 0.0;
		vec3 acc = vec3(0.0);
		for (int i = 0; i < 14; i++) {
			if (float(i) >= n) { break; }
			float s = (float(i) / (n - 1.0)) - 0.5;   // -0.5 .. +0.5
			float w = 1.0 - abs(s) * 1.2;             // center taps count for more
			if (w <= 0.0) { continue; }
			vec2 uv = SCREEN_UV + dir * (s * amt);
			acc.r += texture(TEXTURE, uv + offR).r * w;
			acc.g += texture(TEXTURE, uv).g * w;
			acc.b += texture(TEXTURE, uv + offB).b * w;
			wsum += w;
		}
		col = (wsum > 0.0) ? acc / wsum : texture(TEXTURE, SCREEN_UV).rgb;
	} else {
		col = texture(TEXTURE, SCREEN_UV).rgb;
	}

	// #29: boss-phase chromatic kick - RGB split at the screen edges even when
	// bullet-time is off (R outward, B inward, G fixed).
	if (chroma > 0.0001 && !(I > 0.002 && radial > 0.0)) {
		vec2 cdir = SCREEN_UV - vec2(0.5);
		col.r = texture(TEXTURE, SCREEN_UV + cdir * chroma).r;
		col.g = texture(TEXTURE, SCREEN_UV).g;
		col.b = texture(TEXTURE, SCREEN_UV - cdir * chroma).b;
	}

	// --- luminance ---
	float lum = dot(col, vec3(0.299, 0.587, 0.114));

	// --- desaturate hard: the grey we lerp toward is the ACTUAL pixel luminance ---
	float amt = clamp(desat * I, 0.0, 1.0);
	vec3 grey = vec3(lum);

	// --- cold silver cast on the greys (blue-leaning, very slightly magenta in the highs) ---
	vec3 cold = grey * vec3(0.90, 0.98, 1.10);

	vec3 graded = mix(col, cold, amt);

	// --- blue lift in the shadows, cool highlight tint (the Matrix wash) ---
	float shadow = 1.0 - smoothstep(0.0, 0.45, lum);
	float high   = smoothstep(0.55, 1.0, lum);
	graded += vec3(0.00, 0.030, 0.075) * shadow * I;   // deep blue in the blacks
	graded += vec3(0.055, 0.075, 0.105) * high * I;    // cool bloom on the hot cores

	// --- contrast: bullet-time is punchy, not washed ---
	graded = (graded - 0.5) * (1.0 + 0.22 * I) + 0.5;

	// --- keep a whisper of the original colour so enemies stay readable ---
	graded = mix(graded, col, 0.10 * I);

	COLOR = vec4(clamp(graded, 0.0, 1.0), COLOR.a);
}
