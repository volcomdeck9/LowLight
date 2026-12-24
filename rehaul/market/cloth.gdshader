shader_type spatial;
// Awning cloth and door curtains: the same look as the market's other tiling materials, and the hanging part moves in the
// draught. What hangs is found by height: `hang_top` stays put, `hang_low` moves the most.
render_mode cull_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 2.0;
uniform float bump = 0.7;
uniform float hang_top = 2.25;
uniform float hang_low = 1.95;
uniform float sway = 0.022;
uniform vec3 through : source_color = vec3(0.28);

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = 1.0 - smoothstep(hang_low, hang_top, w.y);
	float gust = 0.6 + 0.4 * sin(TIME * 0.37 + w.z * 0.21);
	float s = (sin(TIME * 1.9 + w.z * 2.1 + w.x) + 0.5 * sin(TIME * 3.3 + w.z * 5.3)) * gust;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(s * sway * loose, 0.0, s * sway * loose * 0.25, 0.0)).xyz;
	UV /= tile;
}

void fragment() {
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = texture(albedo_tex, UV).rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = orm.g;
	METALLIC = 0.0;
	AO = orm.r;
	BACKLIGHT = ALBEDO * through * 2.0;
}
