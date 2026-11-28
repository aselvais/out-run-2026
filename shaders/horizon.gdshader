shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;

uniform sampler2D tex_a : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_b : source_color, filter_nearest, repeat_enable;
uniform float blend = 0.0;
uniform float scroll = 0.0;
uniform float repeat_x = 1.0;

void fragment() {
	vec2 uv = vec2(UV.x * repeat_x + scroll, UV.y);
	ALBEDO = mix(texture(tex_a, uv).rgb, texture(tex_b, uv).rgb, blend);
}
