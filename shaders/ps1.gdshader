// The surface shader (the file keeps its old name). Since 29 Nov 2026 the picture is clean: smooth filtered
// textures, steady vertices, perspective-correct mapping. The old PS1 treatment is still here behind `retro`:
// - vertex snapping (geometry wobble), only with retro = 1
// - affine texture mapping (texture swim), only with retro = 1
// - per-vertex lighting from a fixed list of neon lights
// - distance smog that fades into the sky's horizon colour
// - texture alpha < 1 marks self-lit pixels (windows, stripes)
// - vertex colours multiply the texture (used for the painted character)
shader_type spatial;
render_mode unshaded, cull_back;

const int MAX_LIGHTS = 96;

// Smooth filtering; textures that carry mipmaps (the 512 px repaints, building faces, roofs) use them with distance.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// 0 = the clean picture. 1 brings back the vertex snap and the texture swim (nothing sets it).
uniform float retro = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
// Tiles per metre. Above 0 the texture is laid out in the world (floor by x/z, walls by their run and height,
// measured from uv_origin) instead of by the mesh's UVs, so a pattern keeps its size on walls of any length.
uniform float world_uv = 0.0;
uniform vec3 uv_origin = vec3(0.0);
uniform float emission = 0.0;
uniform float glow = 0.85;   // brightness of self-lit pixels
// Texture drift in tiles per second (the sea uses it).
uniform vec2 uv_scroll = vec2(0.0);

// Character recolouring (off for everything else). The painted character mesh
// stores masks in UV2: x = outfit, y = hair; the rest is skin.
uniform float recolour = 0.0;
uniform vec3 outfit_tint : source_color = vec3(1.0);
uniform vec3 hair_tint : source_color = vec3(1.0);
uniform vec3 skin_tint : source_color = vec3(1.0);

// Snap grid in half-screen units, whatever the view's resolution: (160, 120) snaps to a
// 320x240 grid (true PS1); (320, 240) to a 640x480 one, a milder wobble.
uniform vec2 snap_res = vec2(320.0, 240.0);
// 0 = normal perspective-correct textures, 1 = full PS1 texture swim.
uniform float affine = 0.3;

uniform vec3 ambient = vec3(0.24, 0.21, 0.34);
// Smog: nothing before fog_start, then thickening with distance. fog_length is
// the distance over which about two thirds of the colour is lost.
uniform vec3 fog_color : source_color = vec3(0.11, 0.06, 0.15);
uniform float fog_start = 8.0;
uniform float fog_length = 175.0;
uniform float fog_height = 85.0;

uniform vec3 light_pos[MAX_LIGHTS];
uniform vec3 light_col[MAX_LIGHTS];
uniform int light_count = 0;
uniform float light_radius = 20.0;

// --- Effects set by vfx.gd. Every default leaves the surface exactly as it was. ---
// Wet ground: the lights in `light_pos` mirrored in the surface as streaks that run
// toward the viewer, strongest at grazing angles and in puddles. Ground only.
uniform float wet = 0.0;
// Where the ground is roofed over (under the Crown's deck) it stays dry: `dry_mask` covers
// the xz rectangle `dry_rect` (origin, size) and red > 0.5 marks a covered texel; it
// applies to surfaces lower than `dry_below`.
uniform sampler2D dry_mask : filter_nearest, repeat_disable;
uniform vec4 dry_rect = vec4(0.0);
uniform float dry_below = -1000.0;
// Neon life, for self-lit pixels: `flicker` is how far a failing tube dims in its bad
// moments, `blink` makes it a beacon that flashes once a second or so, `cycle` (radians
// per second) drifts its colour toward `cycle_tint` and back. `pulse_seed` sets the rhythm.
uniform float flicker = 0.0;
uniform float blink = 0.0;
uniform float cycle = 0.0;
uniform vec3 cycle_tint : source_color = vec3(1.0);
uniform float pulse_seed = 0.0;

varying vec3 v_uvw;
varying vec3 v_light;
varying float v_fog;
varying float v_far;   // 0 near, 1 far: dims self-lit pixels with distance
varying vec2 v_mask;
varying vec3 v_world;

float hash1(float n) {
	return fract(sin(n * 12.9898 + 4.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Brightness of self-lit pixels under `flicker` and `blink` (1 when both are off).
float neon_level(float time) {
	float level = 1.0;
	if (flicker > 0.0) {
		// Steady for a few seconds, then a second or so of stutter; each sign keeps its own rhythm.
		float slot = floor(time * 0.45 + pulse_seed * 7.0);
		float bad = step(0.72, hash1(slot + pulse_seed * 13.0));
		float chop = step(0.5, hash1(floor(time * 7.0) + pulse_seed * 31.0));
		level -= flicker * bad * chop;
	}
	if (blink > 0.0) {
		float phase = fract(time / 1.4 + pulse_seed);
		level *= mix(1.0 - blink, 1.0, step(phase, 0.12));
	}
	return level;
}

// Light from `light_pos` reflected off wet ground at world point `p`.
vec3 wet_reflection(vec3 p, vec3 eye) {
	vec3 d = normalize(p - eye);
	vec2 sight = normalize(d.xz);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < light_count; i++) {
		vec3 lp = light_pos[i];
		if (lp.y < p.y + 0.3) {
			continue;
		}
		// The light's mirror image under the surface; the streak lies on the sight line to it.
		vec3 to_m = vec3(lp.x, 2.0 * p.y - lp.y, lp.z) - eye;
		float dm = length(to_m);
		vec3 dl = to_m / dm;
		vec2 flat_l = normalize(dl.xz);
		if (dot(sight, flat_l) < 0.0) {
			continue;
		}
		// Narrow across the screen (in metres at the light, so near lamps make wide streaks)...
		float across = (sight.x * flat_l.y - sight.y * flat_l.x) * dm;
		// ...and long up and down it, mostly running toward the viewer.
		float along = dl.y - d.y;
		float spread = along > 0.0 ? 0.22 : 0.035;
		float w = exp(-across * across * 2.2) * exp(-along * along / (spread * spread));
		sum += light_col[i] * w / (1.0 + dm * 0.04);
	}
	return sum;
}

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 world_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);

	// Per-vertex lighting.
	// Ambient is slightly stronger on upward faces so shapes read without a nearby light.
	vec3 lit = ambient * (0.8 + 0.35 * world_nrm.y);
	for (int i = 0; i < light_count; i++) {
		vec3 to_light = light_pos[i] - world_pos;
		float dist = length(to_light);
		if (dist < light_radius) {
			float att = 1.0 - dist / light_radius;
			float ndl = max(dot(world_nrm, to_light / max(dist, 0.001)), 0.0);
			lit += light_col[i] * att * att * (0.25 + 0.75 * ndl);
		}
	}
	v_light = lit;
	v_mask = UV2;
	v_world = world_pos;

	// Vertex snapping in screen space.
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	if (retro > 0.5 && clip.w > 0.0) {   // vertices behind the camera are left alone so big polygons clip cleanly
		vec3 ndc = clip.xyz / clip.w;
		// snap_res is laid out for a 4:3 view; a wider one (the Steam Deck's 16:10) gets more columns so cells stay square.
		vec2 sr = snap_res;
		float wide = (VIEWPORT_SIZE.x / VIEWPORT_SIZE.y) * snap_res.y / snap_res.x;
		if (abs(wide - 1.0) > 0.01) {
			sr.x *= wide;
		}
		ndc.xy = floor(ndc.xy * sr + 0.5) / sr;
		clip.xyz = ndc * clip.w;
	}
	POSITION = clip;

	// Affine mapping: cancel perspective correction.
	float w = mix(1.0, max(clip.w, 0.0), affine * retro);
	vec2 uv = UV * uv_scale;
	if (world_uv > 0.0) {
		vec3 p = (world_pos - uv_origin) * world_uv;
		vec3 n = abs(world_nrm);
		uv = n.y > 0.6 ? p.xz : (n.x > n.z ? vec2(p.z, -p.y) : vec2(p.x, -p.y));
	}
	v_uvw = vec3((uv + uv_scroll * TIME) * w, w);

	// The smog lies low: sight lines that run high above the streets pass through less of it.
	float mean_height = max((world_pos.y + CAMERA_POSITION_WORLD.y) * 0.5, 0.0);
	float thickness = exp(-mean_height / fog_height);
	v_far = smoothstep(25.0, 240.0, length(view_pos.xyz));
	v_fog = 1.0 - exp(-max(length(view_pos.xyz) - fog_start, 0.0) * thickness / fog_length);
}

void fragment() {
	vec2 uv = v_uvw.xy / v_uvw.z;
	vec4 tex = texture(albedo_tex, uv);
	float self_lit = max(emission, 1.0 - tex.a);
	// COLOR is the mesh's vertex colour (white when a mesh has none).
	vec3 paint = COLOR.rgb;
	if (recolour > 0.5) {
		float lum = dot(paint, vec3(0.3, 0.5, 0.2));
		vec3 skin = paint * skin_tint;
		vec3 hair = lum * 12.0 * hair_tint;
		vec3 outfit = lum * 3.0 * outfit_tint;
		paint = mix(mix(skin, hair, v_mask.y), outfit, v_mask.x);
	}
	// Self-lit pixels glow at `glow` strength up close and fall away with distance,
	// so a city of windows reads as lights in haze and not as glare.
	// Where a distant texel is a blend of lit and unlit pixels, the lit share keeps its
	// full glow (the texel's colour is already dimmed by the blend), so far towers show the
	// true average of their windows.
	vec3 lighting = v_light * (1.0 - self_lit) + vec3(glow * mix(1.0, 0.8, v_far) * neon_level(TIME)) * min(self_lit * 8.0, 1.0);
	vec3 hue = tint.rgb;
	if (cycle > 0.0) {
		hue = mix(tint.rgb, cycle_tint, 0.5 + 0.5 * sin(TIME * cycle + pulse_seed * 6.28));
	}
	vec3 col = tex.rgb * hue * paint * lighting;
	if (wet > 0.0) {
		float amount = wet;
		if (dry_rect.z > 0.0 && v_world.y < dry_below) {
			vec2 m = (v_world.xz - dry_rect.xy) / dry_rect.zw;
			if (m.x >= 0.0 && m.y >= 0.0 && m.x < 1.0 && m.y < 1.0) {
				amount *= 1.0 - step(0.5, texture(dry_mask, m).r);
			}
		}
		if (amount > 0.0) {
			// Wet ground is darker, and shines where it holds water: puddles are fixed to the
			// ground (world space), so they do not crawl when the camera moves.
			vec3 d = normalize(v_world - CAMERA_POSITION_WORLD);
			float graze = pow(1.0 - clamp(-d.y, 0.0, 1.0), 3.0);
			float puddle = smoothstep(0.5, 0.72, value_noise(v_world.xz * 0.3));
			float shine = amount * mix(0.3, 1.0, puddle) * (0.3 + 0.7 * graze);
			col = col * mix(1.0, 0.88, amount) + wet_reflection(v_world, CAMERA_POSITION_WORLD) * shine * 0.45 + fog_color * shine * 0.25;
		}
	}
	// Lit windows and signs carry further through the haze than walls do.
	ALBEDO = mix(col, fog_color, v_fog * mix(1.0, 0.62, self_lit));
}
