// The sea (sea.gd): oily black harbour water that carries the city. The one surface besides the sky that does not
// use ps1.gdshader. It shares the city's smog (the same maths and fog_color as ps1_body.gdshaderinc), so far water
// fades exactly like everything else, and the grit pass's per-pixel lights (the gr_* globals from lighting.gd).
// - vertex: four summed sine waves (two swells, two chops), calmed against the shore and flattened beyond the
//   moving grid's middle. sea.gd mirrors this exactly on the CPU (`height_at`): change WAVES in both together.
// - fragment: normals from the same waves plus two scrolling detail layers, rain rings and ripples; fresnel between
//   deep water and the sky's horizon; light streaks from a baked map of every light in the pool, smeared along the
//   sight line, plus sharp streaks from the six per-pixel lights on LIGHTING HIGH; foam and slop against the land.
shader_type spatial;
render_mode unshaded, cull_back;

// Seconds, set every frame by sea.gd (not TIME: the CPU mirror must read the same clock).
uniform float sea_time = 0.0;
// 1 = the open sea's swell; near 0 = a still sheet (the Heights' reservoir).
uniform float sea_state = 1.0;
// The camera's xz (the grid follows it in 8 m steps): waves are only stood up in the geometry near it.
uniform vec2 grid_centre = vec2(0.0);
// 0 = no shore texture (a sheet that is not the sea): no foam, no calming.
uniform float shore_on = 1.0;
// 0 = dry (nothing sets it yet: it rains everywhere outdoors), 1 = steady rain.
uniform float rain = 1.0;

uniform vec3 deep_color : source_color = vec3(0.013, 0.022, 0.026);
uniform vec3 murk_color : source_color = vec3(0.030, 0.040, 0.036);
uniform vec3 foam_color : source_color = vec3(0.17, 0.18, 0.18);
// The sky's own numbers (sky.gdshader): what the water mirrors at a glancing angle.
uniform vec3 zenith : source_color = vec3(0.012, 0.012, 0.035);
uniform vec3 glow_warm : source_color = vec3(0.85, 0.30, 0.16);
uniform vec3 glow_cool : source_color = vec3(0.10, 0.42, 0.50);
uniform float sky_share = 0.72;
uniform float streak_gain = 1.0;

// Smog, as in ps1_body.gdshaderinc.
uniform vec3 fog_color : source_color = vec3(0.11, 0.06, 0.15);
uniform float fog_start = 8.0;
uniform float fog_length = 175.0;
uniform float fog_height = 85.0;

// Baked by sea.gd over the square `map_rect` (origin xz, size xz):
// metres to the nearest land or low structure, 0..1 = 0..SHORE_RANGE.
uniform sampler2D shore_tex : hint_default_white, filter_linear, repeat_disable;
// every light in the pool splatted where it stands (half-float, mipmapped).
uniform sampler2D light_tex : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
// Tiling detail: a normal map of wind chop, and the noise it came from (foam break-up).
uniform sampler2D chop_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
// Up to eight ripples (sea.gd `ripple`): x, z, birth time, strength.
uniform vec4 ripples[8];

global uniform float gr_quality;
global uniform vec4 gr_lp0;
global uniform vec4 gr_lp1;
global uniform vec4 gr_lp2;
global uniform vec4 gr_lp3;
global uniform vec4 gr_lp4;
global uniform vec4 gr_lp5;
global uniform vec4 gr_lc0;
global uniform vec4 gr_lc1;
global uniform vec4 gr_lc2;
global uniform vec4 gr_lc3;
global uniform vec4 gr_lc4;
global uniform vec4 gr_lc5;

const float SHORE_RANGE = 32.0;
const float TAU2 = 6.2831853;
// The waves: direction (unit), length (m), period (s), height (m). sea.gd WAVES must match.
const int WAVE_COUNT = 4;
const vec2 WAVE_DIR[4] = vec2[](vec2(0.8602, 0.5099), vec2(0.5524, 0.8336), vec2(0.9798, -0.2000), vec2(-0.3015, 0.9535));
const float WAVE_LEN[4] = float[](52.0, 31.0, 14.0, 8.5);
const float WAVE_PERIOD[4] = float[](8.6, 6.4, 3.9, 2.9);
const float WAVE_AMP[4] = float[](0.15, 0.09, 0.04, 0.022);
// Where each wave leaves the geometry (metres from grid_centre along the further axis): the grid is 2 m to 40,
// 4 m to 104, 8 m to 200 and flat beyond.
const vec2 WAVE_FADE[4] = vec2[](vec2(110.0, 190.0), vec2(110.0, 190.0), vec2(70.0, 100.0), vec2(28.0, 40.0));
// How much of the swell is left right against the land.
const float SHORE_CALM = 0.25;

varying vec3 v_world;

float shore_metres(vec2 xz) {
	if (shore_on < 0.5) {
		return SHORE_RANGE;
	}
	vec2 uv = (xz - map_rect.xy) / map_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return SHORE_RANGE;
	}
	return textureLod(shore_tex, uv, 0.0).r * SHORE_RANGE;
}

float shore_factor(float metres) {
	return mix(SHORE_CALM, 1.0, smoothstep(0.5, 20.0, metres));
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 off = abs(world.xz - grid_centre);
	float reach = max(off.x, off.y);
	float calm = shore_factor(shore_metres(world.xz)) * sea_state;
	float h = 0.0;
	for (int i = 0; i < WAVE_COUNT; i++) {
		float keep = 1.0 - smoothstep(WAVE_FADE[i].x, WAVE_FADE[i].y, reach);
		float phase = dot(WAVE_DIR[i], world.xz) * TAU2 / WAVE_LEN[i] - sea_time * TAU2 / WAVE_PERIOD[i];
		h += WAVE_AMP[i] * keep * sin(phase);
	}
	world.y += h * calm;
	v_world = world;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
}

// What the water mirrors: the sky's haze, zenith and city-glow band (sky.gdshader's base gradient, no clouds).
vec3 sky_mirror(vec3 dir) {
	float up = max(dir.y, 0.0);
	float side = dir.x * 0.6 + dir.z * 0.4;
	vec3 glow = mix(glow_cool, glow_warm, smoothstep(-0.5, 0.6, side));
	float band = smoothstep(0.0, 0.07, up) * exp(-up * 7.0);
	vec3 col = mix(fog_color, zenith, smoothstep(0.0, 0.55, up));
	col += glow * band * 0.75 * 0.6;                              // the clouds hide some of the band
	col += vec3(0.036, 0.044, 0.052) * smoothstep(0.08, 0.6, up);   // starlight and the nebula, averaged
	return mix(fog_color, col, smoothstep(0.0, 0.05, dir.y));
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Rain: one small ring at a time in each cell of a grid, spreading and dying. Returns a slope.
vec2 rain_rings(vec2 xz, float cell, float seed) {
	vec2 g = xz / cell;
	vec2 id = floor(g);
	float r0 = hash2(id + seed);
	float age = fract(sea_time * (0.7 + 0.5 * r0) + r0 * 9.0);
	float born = floor(sea_time * (0.7 + 0.5 * r0) + r0 * 9.0);
	vec2 c = vec2(hash2(id + born * 0.37 + 3.1 + seed), hash2(id - born * 0.21 + 7.7 + seed)) * 0.5 + 0.25;
	vec2 d = fract(g) - c;
	float r = length(d);
	float front = age * 0.42;
	float x = (r - front) * 26.0;
	float ring = sin(x) * exp(-x * x * 0.35) * (1.0 - age) * (1.0 - age);
	return d / max(r, 0.001) * ring;
}

void fragment() {
	vec3 p = v_world;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = eye - p;
	float dist = length(to_eye);
	vec3 v = to_eye / max(dist, 0.001);
	float t = sea_time;

	float metres = shore_metres(p.xz);
	float calm = shore_factor(metres) * sea_state;

	// Slope of the waves, each one dropped once it is finer than the picture can hold.
	vec2 slope = vec2(0.0);
	float lift = 0.0;
	for (int i = 0; i < WAVE_COUNT; i++) {
		float k = TAU2 / WAVE_LEN[i];
		float phase = dot(WAVE_DIR[i], p.xz) * k - t * TAU2 / WAVE_PERIOD[i];
		float keep = 1.0 - smoothstep(WAVE_LEN[i] * 25.0, WAVE_LEN[i] * 60.0, dist);
		slope += WAVE_DIR[i] * (WAVE_AMP[i] * k * cos(phase) * keep);
		lift += WAVE_AMP[i] * sin(phase) * keep;
	}
	slope *= calm;
	lift *= calm;

	// Wind chop: two layers of the baked normal map drifting across each other.
	vec2 c1 = texture(chop_tex, p.xz / 7.0 + t * vec2(0.031, 0.017)).xy * 2.0 - 1.0;
	vec2 c2 = texture(chop_tex, vec2(p.z, -p.x) / 19.0 + t * vec2(-0.011, 0.019)).xy * 2.0 - 1.0;
	vec2 chop = (c1 * 0.55 + c2 * 0.8) * (0.16 + 0.24 * sea_state) * mix(0.6, 1.0, smoothstep(0.0, 12.0, metres));
	slope += chop;

	// Rain rings near the eye, and ripples asked for by the game.
	if (rain > 0.0 && dist < 38.0) {
		float near = (1.0 - smoothstep(14.0, 38.0, dist)) * rain;
		slope += (rain_rings(p.xz, 0.83, 0.0) + rain_rings(p.xz + 11.3, 1.31, 5.0)) * 0.35 * near;
	}
	float ripple_lift = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 rp = ripples[i];
		float age = t - rp.z;
		if (rp.w <= 0.0 || age < 0.0 || age > 5.0) {
			continue;
		}
		vec2 d = p.xz - rp.xy;
		float r = length(d);
		float x = (r - age * 1.3) * 5.0;
		float ring = sin(x) * exp(-x * x * 0.12) * rp.w * exp(-age * 0.8) / (1.0 + r * 0.6);
		slope += d / max(r, 0.01) * ring * 0.5;
		ripple_lift += ring;
	}

	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));

	// Fresnel: black water looking down, the sky's horizon at a glancing angle.
	float facing = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
	vec3 r = reflect(-v, n);
	r.y = abs(r.y);
	vec3 local = textureLod(light_tex, (p.xz - map_rect.xy) / map_rect.zw, 3.0).rgb;   // lamp light falling here
	vec3 body = mix(deep_color, murk_color, (1.0 - smoothstep(0.0, 10.0, metres)) * shore_on);
	body += murk_color * local * 2.5;
	vec3 col = mix(body, sky_mirror(r), fresnel * sky_share);

	// Light streaks. A light beyond this point along the sight line is mirrored here, smeared toward the viewer:
	// walk the baked light map away from the eye, wider and softer with each step, pushed about by the waves.
	vec2 flat_to = p.xz - eye.xz;
	float flat_len = length(flat_to);
	vec2 sight = flat_len > 0.05 ? flat_to / flat_len : vec2(1.0, 0.0);
	float graze = pow(1.0 - clamp(v.y, 0.0, 1.0), 2.0);
	vec3 streaks = vec3(0.0);
	float wander = texture(noise_tex, p.xz / 3.1 + t * vec2(0.05, 0.03)).r;
	// Each pixel walks its own steps, so the samples never line up as bands. The map is read softer as the walk
	// lengthens (its blur about a third of the reach, so the steps overlap into one smear), and what the softer
	// level spread sideways is given back: a smear is long, not wide.
	bool high = gr_quality > 0.5;
	int steps = high ? 8 : 5;
	float stride = high ? 1.7 : 2.3;
	float reach = 3.0 + 2.5 * wander;
	float weight = 1.0;
	for (int i = 0; i < steps; i++) {
		float lod = max(log2(reach * 0.075), 0.0);
		vec2 q = p.xz + sight * reach + slope * reach * 1.6;
		streaks += textureLod(light_tex, (q - map_rect.xy) / map_rect.zw, lod).rgb * (weight * exp2(lod));
		reach *= stride;
		weight *= high ? 0.9 : 0.84;
	}
	streaks *= high ? 0.75 : 1.2;   // the same light from either count of steps
	// One strong lamp should read as a streak; a faint spread of far ones should not grey the water.
	float strong = dot(streaks, vec3(0.3, 0.5, 0.2));
	streaks *= 1.4 * strong / (strong + 0.12);
	// The chop breaks a streak into flecks: bright where a facet tips toward the eye.
	float tip = smoothstep(-0.6, 0.8, dot(c1 + c2, -sight) + lift * 2.0);
	float fleck = 0.12 + 2.0 * tip * tip;
	vec3 shine = streaks * fleck * (0.3 + 0.7 * graze) * 0.21 * streak_gain;

	// The six per-pixel lights: a sharp streak on the sight line to each one's mirror image (as on wet streets).
	if (gr_quality > 0.5) {
		vec4 lp[6] = vec4[](gr_lp0, gr_lp1, gr_lp2, gr_lp3, gr_lp4, gr_lp5);
		vec4 lc[6] = vec4[](gr_lc0, gr_lc1, gr_lc2, gr_lc3, gr_lc4, gr_lc5);
		vec3 d = -v;
		vec3 sum = vec3(0.0);
		for (int i = 0; i < 6; i++) {
			if (lp[i].w <= 0.0 || lp[i].y < p.y + 0.3) {
				continue;
			}
			vec3 to_m = vec3(lp[i].x, 2.0 * p.y - lp[i].y, lp[i].z) - eye;
			float dm = length(to_m);
			vec3 dl = to_m / dm;
			vec2 flat_l = normalize(dl.xz);
			if (dot(sight, flat_l) < 0.0) {
				continue;
			}
			float across = (sight.x * flat_l.y - sight.y * flat_l.x) * dm + (slope.x * sight.y - slope.y * sight.x) * dm * 0.5;
			float along = dl.y - d.y + dot(slope, sight) * 0.6;
			float spread = along > 0.0 ? 0.30 : 0.05;
			float w = exp(-across * across * 0.9) * exp(-along * along / (spread * spread));
			sum += lc[i].rgb * (lp[i].w * w / (1.0 + dm * 0.04));
		}
		shine += sum * fleck * 0.35 * streak_gain;
	}

	// Foam and slop against the land: a ragged band that breathes with the swell, and a thin lapping line.
	float foam = 0.0;
	if (shore_on > 0.5 && metres < 6.0) {
		float n1 = texture(noise_tex, p.xz / 5.5 + t * vec2(0.02, -0.013)).r;
		float n2 = texture(noise_tex, p.xz / 1.7 - t * vec2(0.035, 0.02)).r;
		float breath = sin(t * 0.73 + n1 * 5.0 + (p.x + p.z) * 0.05);
		float width = 2.3 + 0.9 * breath;
		float band = 1.0 - smoothstep(0.3, width, metres);
		foam = smoothstep(0.50, 0.95, band * 0.85 + (n1 * 0.6 + n2 * 0.4 - 0.5) * 0.9 + band * band * 0.3);
		float lap = exp(-pow((metres - width - 0.5 - n1) * 2.4, 2.0)) * smoothstep(0.35, 0.7, n2);
		foam = clamp(foam + lap * 0.35, 0.0, 1.0);
	}
	foam = clamp(foam + clamp(ripple_lift, 0.0, 1.0) * 0.25, 0.0, 1.0);
	vec3 foam_lit = foam_color * (vec3(0.80, 0.78, 0.86) + local * 12.0);
	col = mix(col, foam_lit, foam * 0.8);
	shine *= 1.0 - foam * 0.7;
	shine /= 1.0 + dot(shine, vec3(0.3, 0.5, 0.2)) * 2.6;   // many lamps together glare, they do not white the water out

	// Smog, exactly as on every other surface; the streaks are light and carry a little further.
	float mean_height = max((p.y + eye.y) * 0.5, 0.0);
	float thickness = exp(-mean_height / fog_height);
	float fog = 1.0 - exp(-max(dist - fog_start, 0.0) * thickness / fog_length);
	ALBEDO = mix(col, fog_color, fog) + shine * (1.0 - fog * 0.8);
}
