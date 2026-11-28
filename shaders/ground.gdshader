shader_type spatial;
render_mode unshaded, cull_disabled;

// UV.x = lateral offset in metres (negative = left side), UV.y = distance along track.
// UV2.x = scenery zone: 0 coast, 1 rock canyon, 2 flower meadow (blends in between).
uniform float band_len = 40.0;
uniform float shore = -70.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float x = UV.x;
	float s = UV.y;
	float zone = UV2.x;
	float band = mod(floor(s / band_len), 2.0);

	// --- coast: beach + sea on the left, sand then grass on the right
	vec3 sand = mix(vec3(0.96, 0.80, 0.55), vec3(0.92, 0.74, 0.50), band);
	vec3 coast = sand;
	if (x < 0.0) {
		float wave = sin(s * 0.02 + TIME * 1.5) * 3.0;
		if (x < shore + wave + 2.5) coast = vec3(0.98, 0.95, 0.90);
		if (x < shore + wave) coast = mix(vec3(0.16, 0.52, 0.78), vec3(0.12, 0.44, 0.70), mod(floor(s / 60.0 + x / 25.0), 2.0));
	} else if (x > 22.0) {
		coast = mix(vec3(0.42, 0.70, 0.30), vec3(0.36, 0.63, 0.27), band);
	}

	// --- canyon: dusty gravel with scattered stones
	vec3 canyon = mix(vec3(0.80, 0.68, 0.50), vec3(0.74, 0.62, 0.46), band);
	float stone = hash(floor(vec2(x, s) / 2.5));
	if (stone > 0.94) canyon = vec3(0.52, 0.50, 0.50);
	else if (stone < 0.05) canyon *= 0.88;

	// --- meadow: grass sprinkled with flowers
	vec3 meadow = mix(vec3(0.38, 0.72, 0.30), vec3(0.33, 0.65, 0.27), band);
	vec2 cell = floor(vec2(x, s) / 1.6);
	float f = hash(cell);
	if (f > 0.90) {
		float k = hash(cell + 7.0);
		meadow = k < 0.34 ? vec3(0.98, 0.45, 0.70) : (k < 0.67 ? vec3(0.99, 0.88, 0.30) : vec3(0.97, 0.96, 0.92));
	}

	vec3 col = mix(coast, canyon, clamp(zone, 0.0, 1.0));
	col = mix(col, meadow, clamp(zone - 1.0, 0.0, 1.0));
	ALBEDO = col;
}
