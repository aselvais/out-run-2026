shader_type spatial;
render_mode unshaded, cull_disabled;

// UV.x = lateral offset in metres from the centre line, UV.y = distance along the track.
uniform float half_width = 10.0;
uniform float band_len = 20.0;
uniform vec3 asphalt_a : source_color = vec3(0.36, 0.35, 0.42);
uniform vec3 asphalt_b : source_color = vec3(0.40, 0.39, 0.46);
uniform vec3 rumble_a : source_color = vec3(0.90, 0.20, 0.26);
uniform vec3 rumble_b : source_color = vec3(0.97, 0.95, 0.92);
uniform vec3 line_col : source_color = vec3(0.98, 0.96, 0.90);
uniform vec3 finish_a : source_color = vec3(0.05, 0.05, 0.08);
uniform float start_s = 40.0;
uniform float goal_s = 6000.0;

void fragment() {
	float x = UV.x;
	float s = UV.y;
	float band = mod(floor(s / band_len), 2.0);
	vec3 col = mix(asphalt_a, asphalt_b, band);

	float ax = abs(x);
	if (ax > half_width) {
		col = band > 0.5 ? rumble_a : rumble_b;
	} else {
		// solid edge lines
		if (ax > half_width - 0.7 && ax < half_width - 0.35) col = line_col;
		// dashed lane lines at -5, 0, +5
		float lane = abs(x - round(x / 5.0) * 5.0);
		if (ax < half_width - 2.0 && lane < 0.18 && mod(s, 48.0) < 24.0) col = line_col;
	}

	// chequered start / goal lines
	float d_start = abs(s - start_s);
	float d_goal = abs(s - goal_s);
	if ((d_start < 2.0 || d_goal < 2.0) && ax < half_width) {
		float c = mod(floor(x / 1.0) + floor(s / 1.0), 2.0);
		col = c > 0.5 ? finish_a : rumble_b;
	}
	ALBEDO = col;
}
