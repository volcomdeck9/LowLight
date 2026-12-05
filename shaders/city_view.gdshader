shader_type spatial;
// The real city through a home's glass (housing/window_view.gd). The shell round a home draws, in screen space, the
// picture a second camera takes in the city (the player's camera carried rigidly to the home's real place), so every
// window and balcony shows the city from there with true parallax. Rain falls over it in thin lit streaks.
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_opaque;

uniform sampler2D view_tex : source_color, filter_linear;
uniform float rain = 1.0;
uniform float aspect = 1.333;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	vec3 c = texture(view_tex, SCREEN_UV).rgb;
	// Rain: columns of short falling streaks, two depths, brightened a little by what is behind them.
	float r = 0.0;
	for (int l = 0; l < 2; l++) {
		float cols = l == 0 ? 220.0 : 120.0;
		float speed = l == 0 ? 1.7 : 2.6;
		float len = l == 0 ? 0.035 : 0.06;
		vec2 uv = SCREEN_UV;
		uv.x += uv.y * 0.035;
		float col = floor(uv.x * cols);
		float ph = hash(col + float(l) * 31.0);
		float fall = fract(uv.y * 1.6 - TIME * speed * (0.8 + ph * 0.4) + ph * 7.0);
		float on = step(0.72, hash(col * 1.7 + floor(uv.y * 1.6 - TIME * speed * (0.8 + ph * 0.4) + ph * 7.0)));
		float across = abs(fract(uv.x * cols) - 0.5);
		r += on * smoothstep(len, 0.0, fall) * step(fall, len) * smoothstep(0.18, 0.0, across) * (l == 0 ? 0.10 : 0.16);
	}
	ALBEDO = c + vec3(0.55, 0.6, 0.7) * r * rain;
}
