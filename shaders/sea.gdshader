// The sea (sea.gd): oily black harbour water that carries the city. The one surface besides the sky that does not
// use ps1.gdshader. It shares the city's smog (the same maths and fog_color as ps1_body.gdshaderinc), so far water
// fades exactly like everything else, and the grit pass's per-pixel lights (the gr_* globals from lighting.gd).
// - vertex: four summed sine waves (two swells, two chops), calmed against the shore and flattened beyond the
//   moving grid's middle. sea.gd mirrors this exactly on the CPU (`height_at`): change WAVES in both together.
// - fragment: normals from the same waves plus six short wind ripples (sines, bent by a soft noise), rain rings
//   and ripples; fresnel between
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
uniform vec3 foam_color : source_color = vec3(0.32, 0.33, 0.33);
// The sky's own numbers (sky.gdshader): what the water mirrors at a glancing angle.
uniform vec3 zenith : source_color = vec3(0.012, 0.012, 0.035);
uniform vec3 glow_warm : source_color = vec3(0.85, 0.30, 0.16);
uniform vec3 glow_cool : source_color = vec3(0.10, 0.42, 0.50);
uniform float sky_share = 0.9;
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

// The light map read with its edge faded out: a coarse mip read from high up (the ceiling is 3 km since 18 Dec)
// would otherwise clamp its border texels into bright bands running off across the sea.
vec3 light_at(vec2 uv, float lod) {
	vec2 e = min(uv, 1.0 - uv);
	return textureLod(light_tex, uv, lod).rgb * smoothstep(0.0, 0.03, min(e.x, e.y));
}
// A soft tiling noise (512 px): gusts and bends the ripples, breaks up the foam.
uniform sampler2D noise_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
// Up to eight ripples (sea.gd `ripple`): x, z, birth time, strength.
uniform vec4 ripples[8];
// Up to eight hulls on the water (sea.gd `hull`): x, z, bow direction xz; half length, half beam, speed m/s, (time).
uniform vec4 hull_a[8];
uniform vec4 hull_b[8];
// Up to six boat lamps near the camera (sea.gd `lamps`): xyz, strength; colour. Lit on both LIGHTING settings: a pool
// on the water under each and a sharp streak toward the eye.
uniform int boat_lamps = 0;
uniform vec4 boat_lp[6];
uniform vec4 boat_lc[6];
// Whitecaps on the steepest crests (0 = none) and the sparkle that breaks the light columns into glints.
uniform float crest_foam = 1.0;
uniform float glitter = 1.0;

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
// Fragment-only ripples: direction, length m, speed m/s, slope, how far the noise bends the phase (radians).
const int RIPPLE_COUNT = 6;
const vec2 RIPPLE_DIR[6] = vec2[](vec2(0.829, 0.559), vec2(0.940, 0.342), vec2(0.669, 0.743), vec2(0.985, 0.174), vec2(0.766, 0.643), vec2(0.899, 0.438));
const float RIPPLE_LEN[6] = float[](5.3, 3.7, 2.6, 1.9, 1.3, 0.85);
const float RIPPLE_SPEED[6] = float[](2.3, 1.9, 1.6, 1.4, 1.15, 0.95);
const float RIPPLE_SLOPE[6] = float[](0.050, 0.045, 0.040, 0.034, 0.028, 0.022);
const float RIPPLE_BEND[6] = float[](3.0, 4.0, 5.0, 6.0, 7.0, 8.5);
const float STREAK_REACH = 300.0;   // metres a light's column runs toward the viewer
const float STREAK_FULL = 0.20;     // the brightest the lamps' columns get together, before the waves break them up
const float TAU2 = 6.2831853;
// The waves: direction (unit), length (m), period (s), height (m). sea.gd WAVES must match.
const int WAVE_COUNT = 4;
const vec2 WAVE_DIR[4] = vec2[](vec2(0.8602, 0.5099), vec2(0.5524, 0.8336), vec2(0.9798, -0.2000), vec2(-0.3015, 0.9535));
const float WAVE_LEN[4] = float[](52.0, 31.0, 14.0, 8.5);
const float WAVE_PERIOD[4] = float[](8.6, 6.4, 3.9, 2.9);
const float WAVE_AMP[4] = float[](0.17, 0.10, 0.05, 0.025);
// Stokes-like sharpness: sin(x) - sharp * cos(2x) (narrow crests, flat troughs). sea.gd WAVES[4] must match.
const float WAVE_SHARP[4] = float[](0.22, 0.28, 0.34, 0.38);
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
		h += WAVE_AMP[i] * keep * (sin(phase) - WAVE_SHARP[i] * cos(2.0 * phase));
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
	col += glow * band * 0.75;
	col += vec3(0.040, 0.048, 0.056) * smoothstep(0.08, 0.6, up);   // starlight and the nebula, averaged
	return col;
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

// A light's mirror image: a sharp streak along the sight line toward the eye (as on wet streets).
vec3 mirror_streak(vec4 lp, vec3 lc, vec3 p, vec3 eye, vec3 v, vec2 sight, vec2 slope, float tilt) {
	if (lp.w <= 0.0 || lp.y < p.y + 0.3) {
		return vec3(0.0);
	}
	vec3 to_m = vec3(lp.x, 2.0 * p.y - lp.y, lp.z) - eye;
	float dm = length(to_m);
	vec3 dl = to_m / dm;
	vec2 flat_l = normalize(dl.xz);
	if (dot(sight, flat_l) < 0.0) {
		return vec3(0.0);
	}
	float across = (sight.x * flat_l.y - sight.y * flat_l.x) * dm + (slope.x * sight.y - slope.y * sight.x) * dm * 0.8;
	float along = dl.y + v.y + tilt * 0.8;
	float spread = along > 0.0 ? 0.34 : 0.05;
	float w = exp(-across * across * 1.6) * exp(-along * along / (spread * spread));
	return lc * (lp.w * w / (1.0 + dm * 0.03));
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
	float crest = 0.0;   // how near the top of its sharpest crests this point is, the short waves weighted up
	for (int i = 0; i < WAVE_COUNT; i++) {
		float k = TAU2 / WAVE_LEN[i];
		float phase = dot(WAVE_DIR[i], p.xz) * k - t * TAU2 / WAVE_PERIOD[i];
		float keep = 1.0 - smoothstep(WAVE_LEN[i] * 25.0, WAVE_LEN[i] * 60.0, dist);
		slope += WAVE_DIR[i] * (WAVE_AMP[i] * k * (cos(phase) + 2.0 * WAVE_SHARP[i] * sin(2.0 * phase)) * keep);
		float shaped = sin(phase) - WAVE_SHARP[i] * cos(2.0 * phase);
		lift += WAVE_AMP[i] * shaped * keep;
	}
	// Whitecaps only where the crests of several waves stack up (the summed surface near its top), so they come and go.
	crest = smoothstep(0.17, 0.34, lift * sea_state);
	slope *= calm;
	lift *= calm;

	// Wind ripples: short sines running with the wind (crests lie across it), their phase bent and their height
	// gusted by one soft noise, so there is no grid and no cell edge anywhere. Each drops out once it is too fine.
	float gust = texture(noise_tex, p.xz / 37.0 + t * vec2(0.012, 0.007)).r;
	float bend = texture(noise_tex, p.xz / 11.0 - t * vec2(0.010, 0.016)).r;
	vec2 chop = vec2(0.0);
	for (int i = 0; i < RIPPLE_COUNT; i++) {
		float k = TAU2 / RIPPLE_LEN[i];
		float keep = 1.0 - smoothstep(RIPPLE_LEN[i] * 22.0, RIPPLE_LEN[i] * 55.0, dist);
		float phase = dot(RIPPLE_DIR[i], p.xz) * k - t * RIPPLE_SPEED[i] * k + bend * RIPPLE_BEND[i];
		chop += RIPPLE_DIR[i] * (RIPPLE_SLOPE[i] * cos(phase) * keep);
	}
	chop *= (0.35 + 1.3 * gust) * (0.45 + 0.55 * sea_state) * mix(0.6, 1.0, smoothstep(0.0, 12.0, metres));
	slope += chop;

	// Rain rings near the eye, and ripples asked for by the game.
	if (rain > 0.0 && dist < 38.0) {
		float near = (1.0 - smoothstep(14.0, 38.0, dist)) * rain;
		slope += (rain_rings(p.xz, 0.83, 0.0) + rain_rings(p.xz + 11.3, 1.31, 5.0)) * 0.22 * near;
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
	vec2 flat_to = p.xz - eye.xz;
	float flat_len = length(flat_to);
	vec2 sight = flat_len > 0.05 ? flat_to / flat_len : vec2(1.0, 0.0);
	// How far a facet tips toward the eye: the back of a wave mirrors the bright low sky, its face the dark above.
	float tilt = dot(slope, -sight);

	// Fresnel: black water looking down, a mirror of the sky's horizon at a glancing angle. The mirror's strength
	// follows the level surface (per-facet fresnel is noise at a distance); where it looks follows the waves.
	float facing = clamp(mix(v.y, dot(n, v), 0.3), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - facing, 3.6);   // rough water mirrors more at middling angles than glass
	vec3 r = reflect(-v, n);
	vec2 map_uv = (p.xz - map_rect.xy) / map_rect.zw;
	vec3 local = light_at(map_uv, 3.0);   // lamp light falling here
	vec3 body = mix(deep_color, murk_color, (1.0 - smoothstep(0.0, 10.0, metres)) * shore_on);
	body += murk_color * local * 2.0;
	vec3 mirror = sky_mirror(vec3(r.x, abs(r.y) + 0.035, r.z));
	vec3 col = mix(body, mirror, fresnel * sky_share);

	// Light streaks. A light beyond this point along the sight line is mirrored here, smeared toward the viewer into
	// a column. Walk the baked light map away from the eye: each pixel takes its own steps (from drifting noise, so
	// the column breaks into moving flecks instead of bands), reading the map sharp so the column stays narrow.
	bool high = gr_quality > 0.5;
	int steps = high ? 10 : 6;
	float count = float(steps);
	// 0..1, smooth everywhere (no clamp, no fract: either would draw contour lines on the water).
	float fine = texture(noise_tex, p.xz / 4.3 + t * vec2(0.04, -0.03)).r;
	// No straight term (it drew rows) and only a turn or two of phase across the noise (more draws contour rings).
	float wander = 0.5 + 0.5 * sin(fine * 6.5 + bend * 7.5 + gust * 4.0 + t * 0.9);
	float view_lod = max(log2(dist * 0.012), 0.0);   // a column as wide as a few hundredths of the distance to the eye
	// (23 Dec 2026) Giving the sideways spread back is right for a few lone lamps, but over a whole lit city the blurred
	// map does not dim as it is read coarser, so far water grew brighter with distance until the harbour read as pale
	// sand from the air. Past the near water (view_lod 0, under about 85 m) most of the give-back is taken off again,
	// and more where the eye looks down on it: a column is long only at a glancing angle.
	float tame = exp2(-0.8 * view_lod) * mix(1.0, 0.45, smoothstep(0.08, 0.45, v.y) * smoothstep(80.0, 300.0, dist));
	vec3 streaks = vec3(0.0);
	for (int i = 0; i < steps; i++) {
		float f = (float(i) + wander) / count;
		float reach = 2.0 + STREAK_REACH * f * f;
		float gap = STREAK_REACH * 2.0 * f / count + 1.0;      // metres this step stands for
		float lod = max(view_lod, log2(gap / 14.0));
		vec2 q = p.xz + sight * reach + vec2(-sight.y, sight.x) * (slope.x * sight.y - slope.y * sight.x) * reach * 1.5
			+ slope * reach * 0.6;
		// What the softer level spread sideways is given back: a smear is long, not wide.
		streaks += light_at((q - map_rect.xy) / map_rect.zw, lod) * (exp2(lod) * gap * 0.25 / (1.0 + reach / 110.0));
	}
	// Brightest where a facet tips the right way; the faces between stay dark, so the column is broken by the waves.
	float glint = 0.3 + 1.6 * smoothstep(-0.09, 0.13, -tilt);
	float graze = pow(1.0 - clamp(v.y, 0.0, 1.0), 1.5);
	// Far columns are thin on screen and sit in the smog: they are lifted so the harbour still carries them.
	float far_lift = 1.0 + min(dist / 130.0, 2.2);
	streaks *= (0.35 + 0.65 * graze) * 0.10 * far_lift * tame * streak_gain;
	// Off a dense shore hundreds of lamps add up here. Held down before the waves break it up, not only after: the
	// limit below comes too late for that, and turned every such stretch into one flat pale sheet with no facets.
	streaks /= 1.0 + dot(streaks, vec3(0.3, 0.5, 0.2)) / STREAK_FULL;
	vec3 shine = streaks * glint;

	// The six per-pixel lights: a sharp streak on the sight line to each one's mirror image (as on wet streets).
	if (high) {
		vec4 lp[6] = vec4[](gr_lp0, gr_lp1, gr_lp2, gr_lp3, gr_lp4, gr_lp5);
		vec4 lc[6] = vec4[](gr_lc0, gr_lc1, gr_lc2, gr_lc3, gr_lc4, gr_lc5);
		vec3 sum = vec3(0.0);
		for (int i = 0; i < 6; i++) {
			sum += mirror_streak(lp[i], lc[i].rgb, p, eye, v, sight, slope, tilt);
		}
		shine += sum * glint * 0.8 * streak_gain;
	}
	// Boat lamps: their streaks (both settings), and a soft pool of their light on the water round each hull.
	vec3 boat_sum = vec3(0.0);
	for (int i = 0; i < boat_lamps; i++) {
		boat_sum += mirror_streak(boat_lp[i], boat_lc[i].rgb, p, eye, v, sight, slope, tilt);
		vec3 dl = boat_lp[i].xyz - p;
		float h = max(dl.y, 0.3);
		float d2 = dot(dl.xz, dl.xz);
		col += boat_lc[i].rgb * boat_lp[i].w * (h * h / (d2 + h * h)) * exp(-sqrt(d2) / 9.0) * 0.05;
	}
	shine += boat_sum * glint * 0.8 * streak_gain;
	// Glitter: the light columns break into small sharp glints where the fine ripples face the right way (bright
	// flecks on a darker column: about the same light overall).
	float g1 = texture(noise_tex, p.xz / 0.9 + t * vec2(0.11, -0.07)).r;
	float g2 = texture(noise_tex, p.xz / 0.55 - t * vec2(0.06, 0.13)).r;
	float flecks = smoothstep(0.6, 0.85, g1 * 0.55 + g2 * 0.55 + tilt * 2.0) * (1.0 - smoothstep(30.0, 140.0, dist));
	shine *= mix(1.0, 0.6 + 2.4 * flecks, glitter * (1.0 - smoothstep(30.0, 140.0, dist)));
	float shine_lum = dot(shine, vec3(0.3, 0.5, 0.2));
	shine = mix(vec3(shine_lum), shine, 0.62);   // many colours mixed on the water grey out a little: no rainbow film
	shine /= 1.0 + shine_lum * 1.3;   // many lamps together glare, they do not white the water out

	// Foam and slop against the land: a ragged band that breathes with the swell, and a thin lapping line.
	float foam = 0.0;
	if (shore_on > 0.5 && metres < 8.0) {
		float n1 = texture(noise_tex, p.xz / 5.5 + t * vec2(0.02, -0.013)).r;
		float n2 = texture(noise_tex, p.xz / 1.7 - t * vec2(0.035, 0.02)).r;
		float breath = sin(t * 0.73 + n1 * 5.0 + (p.x + p.z) * 0.05);
		float width = 3.6 + 1.2 * breath;
		float band = 1.0 - smoothstep(0.2, width, metres);
		foam = smoothstep(0.42, 0.85, band * 0.9 + (n1 * 0.6 + n2 * 0.4 - 0.5) * 0.9 + band * band * 0.35);
		float lap = exp(-pow((metres - width - 0.6 - n1) * 2.2, 2.0)) * smoothstep(0.3, 0.65, n2);
		foam = clamp(foam + lap * 0.45, 0.0, 1.0) * mix(0.3, 1.0, smoothstep(0.36, 0.62, n1 * 0.45 + n2 * 0.55));   // torn, never a sheet
	}
	foam = clamp(foam + clamp(ripple_lift, 0.0, 1.0) * 0.25, 0.0, 1.0);

	// Whitecaps: thin, streaky foam on the sharp tops of the crests, gusted, out to about 150 m.
	float streak_n = texture(noise_tex, vec2(p.x * 0.31 + p.z * 0.12, p.z * 0.31 - p.x * 0.12) / 2.3 + t * vec2(0.05, 0.03)).r;
	float caps = crest * calm * smoothstep(0.5, 0.85, gust * 0.5 + streak_n * 0.7) * (1.0 - smoothstep(60.0, 150.0, dist));
	foam = max(foam, clamp(caps, 0.0, 0.3) * crest_foam);

	// Hulls: a ring of churned water at the waterline, the wash straight behind, and the two arms of the V.
	for (int i = 0; i < 8; i++) {
		vec4 ha = hull_a[i];
		vec4 hb = hull_b[i];
		if (hb.x <= 0.0) {
			continue;
		}
		vec2 d = p.xz - ha.xy;
		if (dot(d, d) > 40000.0) {
			continue;
		}
		vec2 f = ha.zw;
		float al = dot(d, f);
		float ac = dot(d, vec2(-f.y, f.x));
		float spd = hb.z;
		float go = smoothstep(1.0, 9.0, spd);
		float churn = texture(noise_tex, p.xz / 1.9 - f * t * 0.4).r;
		// Waterline: metres outside the hull's ellipse (squashed to its beam), a band that widens with speed.
		float out_m = length(vec2(al * hb.y / max(hb.x, 0.1), ac)) - hb.y;
		float band = 0.35 + spd * 0.05;
		float ring = (1.0 - smoothstep(0.0, band, out_m)) * step(-0.4, out_m) * (0.35 + 0.65 * go);
		// Behind the stern.
		float back = -al - hb.x * 0.9;
		float wash = 0.0;
		float arms = 0.0;
		if (back > 0.0) {
			float reach_w = 6.0 + spd * 3.0;
			float fade = 1.0 - smoothstep(0.0, reach_w, back);
			// The wash: a churned band no wider than the hull at first, broken up by the noise (not a white sheet).
			float wide = hb.y * 0.45 + back * 0.03;
			float broken = smoothstep(0.5, 0.9, churn + texture(noise_tex, p.xz / 3.7 + f * t * 0.25).r * 0.5 - 0.15);
			wash = exp(-(ac * ac) / (wide * wide)) * fade * fade * go * 0.2 * broken;
			float arm_at = hb.y * 0.9 + back * 0.36;   // the Kelvin wedge, about 19.5 degrees each side
			float arm_w = 0.5 + back * 0.04;
			float off = abs(ac) - arm_at;
			// (1 Dec 2026, boat-models: the arms read as two bright smooth beams from a high view; toned down and broken
			// up by the churn like the wash, fading sooner.)
			arms = exp(-(off * off) / (arm_w * arm_w)) * (1.0 - smoothstep(0.0, reach_w * 1.3, back)) * go * 0.34
				* (0.3 + 0.7 * smoothstep(0.35, 0.8, churn));
		}
		float hull_foam = max(ring, max(wash, arms)) * smoothstep(0.2, 0.7, churn * 0.7 + 0.45 - back * 0.004);
		foam = max(foam, clamp(hull_foam, 0.0, 0.9));
	}
	vec3 foam_lamp = local * 14.0;
	foam_lamp /= 1.0 + dot(foam_lamp, vec3(0.3, 0.5, 0.2));   // under a lit quay it brightens, it does not glare
	vec3 foam_lit = foam_color * (vec3(0.75, 0.75, 0.8) + foam_lamp * 0.7);
	col = mix(col, foam_lit, foam * 0.85);
	shine *= 1.0 - foam * 0.6;

	// Smog, as on every other surface; but what the far water shows is mirrored light, which carries further (as
	// lit windows do), so the sea meets the sky as a band of the horizon's glow and not as one haze.
	float mean_height = max((p.y + eye.y) * 0.5, 0.0);
	float thickness = exp(-mean_height / fog_height);
	float fog = 1.0 - exp(-max(dist - fog_start, 0.0) * thickness / fog_length);
	// Seen from high up (the ceiling is 3 km) the smog over the water is thin and the mesh's edge, 7 km out, would
	// stand against the sky: the last few kilometres fade into the horizon colour the sky meets.
	fog = max(fog, smoothstep(3800.0, 6600.0, dist));
	ALBEDO = mix(col, fog_color, fog * mix(1.0, 0.3, fresnel)) + shine * (1.0 - fog * 0.45);
}
