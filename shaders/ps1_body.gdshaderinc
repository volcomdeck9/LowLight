// The body of ps1.gdshader and its cut-out variant ps1_cut.gdshader (see the top of ps1.gdshader).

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
#ifdef PS1_CUT
// Cut-outs (crossed-card trees, fences; ps1_cut.gdshader): texels with alpha under this are discarded, and alpha no
// longer marks self-lit pixels (only `emission` does).
uniform float alpha_cut = 0.5;
#endif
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

// --- The grit pass. Globals are declared in project.godot [shader_globals] and set by lighting.gd. ---
// 1 = LIGHTING HIGH (per-pixel lights, normal maps, detail grain); 0 = LOW, the per-vertex picture.
global uniform float gr_quality;
// The shared grain, laid in world space at DETAIL_TILE metres a tile.
global uniform sampler2D gr_detail : filter_linear_mipmap, repeat_enable;
// The per-pixel lights: xyz position, w = the share of the light drawn per pixel (0..1, eased at the cut so a
// light never pops); colour in rgb. Six slots (lighting.gd PIXEL_LIGHTS).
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
// The driven vehicle's lamps (car.gd `_lamps`), on both lighting settings. Headlights: a cone from the nose,
// gr_hl_pos = (position, strength), gr_hl_dir = (beam direction, reach in metres). Brake lights: a short red
// glow behind the tail, gr_bl_pos = (position, strength). Strength 0 switches each off.
// City light through a bought home's windows (18 Dec 2026, interiors pass), LIGHTING HIGH only: up to four panes,
// each cast into the room as a shaped patch (frame, mullions, blind slats, rain running down the glass) that softens
// with distance. Set every frame by homes.gd `_push_window_light`; strength (wc.w) 0 = off.
//   wc: pane centre, strength   wu: half the pane along the wall, half its height
//   wd: direction the light travels (into the room), blinds 0/1   wk: colour, mullion count
global uniform vec4 gr_wc0;
global uniform vec4 gr_wc1;
global uniform vec4 gr_wc2;
global uniform vec4 gr_wc3;
global uniform vec4 gr_wu0;
global uniform vec4 gr_wu1;
global uniform vec4 gr_wu2;
global uniform vec4 gr_wu3;
global uniform vec4 gr_wd0;
global uniform vec4 gr_wd1;
global uniform vec4 gr_wd2;
global uniform vec4 gr_wd3;
global uniform vec4 gr_wk0;
global uniform vec4 gr_wk1;
global uniform vec4 gr_wk2;
global uniform vec4 gr_wk3;
global uniform vec4 gr_hl_pos;
global uniform vec4 gr_hl_dir;
global uniform vec4 gr_bl_pos;
const vec3 HEADLIGHT_COL = vec3(1.0, 0.94, 0.82);
const vec3 BRAKE_COL = vec3(1.0, 0.06, 0.04);
const float BRAKE_REACH = 6.0;
const float DETAIL_TILE = 0.6;
// Extra light in the pool straight under a light (per-pixel lights only).
const float POOL = 2.2;
// How wet the ground under a deck still is (a share of `wet`).
const float SHELTER_DAMP = 0.4;
// Tangent-space normal map derived from the albedo's brightness (normals.gd); flat when unset.
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_strength = 0.0;
// How much of the detail grain shows up close (0 = none).
uniform float detail = 0.0;


// Highlights from the per-pixel lights on dry surfaces (wet ground adds its own).
uniform float gloss = 0.0;
// Wall grime (lighting.gd: scenery 1, indoors and anything that moves 0): darkening over the first metre and a half
// above `grime_floor` (the lowest point of the meshes drawn with the material) and faint vertical streaks.
// Material uniforms, not instance ones: the city has more instances than the instance-uniform buffer holds.
uniform float grime_floor = 0.0;
uniform float grime = 0.0;

uniform vec3 light_pos[MAX_LIGHTS];
uniform vec3 light_col[MAX_LIGHTS];
uniform int light_count = 0;
uniform float light_radius = 20.0;
// Per-pixel lights only (LIGHTING HIGH): 0 = the city's smooth falloff; above 0, nearer to a real lamp's inverse
// square, hotter close up and weaker far off, unchanged at about 2.2 m (a ceiling lamp's pool on the floor).
// Interiors set it (housing build.gd `FALLOFF`, 18 Dec 2026) so a room has lit pools and darker corners.
uniform float falloff = 0.0;

// --- Effects set by vfx.gd. Every default leaves the surface exactly as it was. ---
// Wet ground: the lights in `light_pos` mirrored in the surface as streaks that run
// toward the viewer, strongest at grazing angles and in puddles. Ground only.
uniform float wet = 0.0;
// Where the ground is roofed over (under the Crown's deck) it stays dry: `dry_mask` covers
// the xz rectangle `dry_rect` (origin, size) and red > 0.5 marks a covered texel; it
// applies to surfaces lower than `dry_below`.
// Green > 0.5 marks a texel roofed at the second level (Kiln's Midline under the Skyline): it applies to
// surfaces from `dry_below` up to `dry_below2`.
uniform sampler2D dry_mask : filter_nearest, repeat_disable;
uniform vec4 dry_rect = vec4(0.0);
uniform float dry_below = -1000.0;
uniform float dry_below2 = -1000.0;
// Neon life, for self-lit pixels: `flicker` is how far a failing tube dims in its bad
// moments, `blink` makes it a beacon that flashes once a second or so, `cycle` (radians
// per second) drifts its colour toward `cycle_tint` and back. `pulse_seed` sets the rhythm.
uniform float flicker = 0.0;
uniform float blink = 0.0;
uniform float cycle = 0.0;
uniform vec3 cycle_tint : source_color = vec3(1.0);
uniform float pulse_seed = 0.0;
// Building faces (lighting.gd sets it on the facade textures): each room (5 m of face, one 2.5 m storey) keeps its
// lit windows on or off for minutes at a time, so the pattern of lights changes slowly as the night goes on.
uniform float windows = 0.0;
uniform float window_shift = 0.0;  // seconds added to the clock (LOWLIGHT_WINDOW_SHIFT, for pictures)
const float WINDOW_MIN = 300.0;    // seconds a room keeps its state, at least
const float WINDOW_SPAN = 900.0;   // ... and up to this much longer
const float WINDOW_OFF = 0.3;      // share of lit rooms that are dark at any moment
const float WINDOW_EASE = 0.5;     // seconds a switch takes (no pop)

varying vec3 v_uvw;
varying vec3 v_light;
varying float v_fog;
varying float v_far;   // 0 near, 1 far: dims self-lit pixels with distance
varying vec2 v_mask;
varying vec3 v_world;
varying vec3 v_nrm;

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

// Where water stands on wet ground (0..1), in world metres. Nothing here repeats with a tile or has an edge, so no
// seam can show where one road piece meets the next (4 Dec 2026, the user: vary the puddles, leave some ground bare):
// - `cover` (patches about 40 m across) sets how much of a stretch stands in water, from dry to well pooled;
// - `style` (about 50 m) blends broad shallow sheets with clusters of small pools;
// - potholes: on a POT_CELL grid about one cell in POT_SHARE holds one round-ish pool, placed wholly inside its cell
//   (so it never meets a cell edge), sized and squashed by the cell's hash; they show on dry stretches too.
const float POT_CELL = 7.0;
const float POT_SHARE = 0.2;
float puddle_at(vec2 p) {
	vec2 w = vec2(value_noise(p * 0.06), value_noise(p * 0.06 + vec2(17.3, 5.1)));
	vec2 q = p + (w - 0.5) * 10.0;
	float broad = value_noise(q * 0.21) * 0.6 + value_noise(q * 0.53 + 3.7) * 0.28 + value_noise(q * 1.7 + 9.1) * 0.12;
	float small = value_noise(q * 0.62 + 21.0) * 0.55 + value_noise(q * 1.4 + 5.3) * 0.3 + value_noise(q * 3.1 + 2.2) * 0.15;
	float style = smoothstep(0.3, 0.7, value_noise(p * 0.02 + vec2(-7.0, 29.0)));
	float n = mix(broad, small, style);
	float cover = value_noise(p * 0.025 + vec2(41.0, 13.0));
	float th = mix(1.05, 0.46, smoothstep(0.3, 0.75, cover));
	float pool = smoothstep(th, th + 0.08, n);
	vec2 c = floor(p / POT_CELL);
	float h = hash2(c + vec2(3.1, 7.7));
	if (h < POT_SHARE) {
		float r = mix(0.35, 1.1, hash2(c + vec2(11.0, 2.0)));
		float squash = mix(0.7, 1.3, h / POT_SHARE);
		float edge = (r + 0.15) / 0.7 + 0.05;          // the furthest the pool can reach from its centre
		vec2 ctr = c * POT_CELL + edge + vec2(hash2(c + vec2(5.0, 9.0)), hash2(c + vec2(13.0, 1.0))) * (POT_CELL - 2.0 * edge);
		vec2 d = p - ctr;
		float dist = length(d * vec2(1.0, squash)) + (value_noise(p * 2.3) - 0.5) * 0.25;
		pool = max(pool, 1.0 - smoothstep(r - 0.12, r, dist));
	}
	return pool;
}

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

// 1 while this pixel's room has its lights on, 0 while off, easing between over WINDOW_EASE.
float window_on(vec3 p, vec3 n, float time) {
	if (abs(n.y) > 0.5) {
		return 1.0;
	}
	bool side_x = abs(n.x) > abs(n.z);
	float along = side_x ? p.z : p.x;
	float plane = side_x ? p.x : p.z;
	vec3 cell = vec3(floor(along / 5.0), floor(p.y / 2.5), round(plane * 2.0) * 2.0 + step(0.0, n.x + n.z));
	float period = WINDOW_MIN + hash13(cell) * WINDOW_SPAN;
	float t = time / period + hash13(cell + 17.3);
	float seg = floor(t);
	float into = fract(t) * period;
	vec3 k = vec3(1.7, 3.1, 5.3);
	float cur = step(WINDOW_OFF, hash13(cell + seg * k));
	float prev = step(WINDOW_OFF, hash13(cell + (seg - 1.0) * k));
	return mix(prev, cur, smoothstep(0.0, WINDOW_EASE, into));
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

// How much of a window's light reaches p (0..1): p traced back along the light to the pane's plane, then the pane's
// shape there. The edges soften with the distance travelled, so slats far from the glass blur into an even grey.
float window_pass(vec3 p, vec4 wc, vec4 wu, vec4 wd, vec4 wk, float tm, out float travel) {
	vec3 dir = wd.xyz;
	vec3 along = wu.xyz;
	float hw = length(along);
	vec3 ax = along / max(hw, 0.001);
	vec3 into = normalize(cross(ax, vec3(0.0, 1.0, 0.0)));
	if (dot(into, dir) < 0.0) {
		into = -into;
	}
	float depth = dot(p - wc.xyz, into);
	float dn = dot(dir, into);
	travel = depth / max(dn, 0.05);
	if (depth < 0.02 || travel > 9.0) {
		return 0.0;
	}
	vec3 q = p - dir * travel - wc.xyz;
	float x = dot(q, ax);
	float y = q.y;
	float hh = wu.w;
	float soft = 0.015 + 0.035 * travel;
	float m = smoothstep(0.0, soft, hw - 0.08 - abs(x)) * smoothstep(0.0, soft, hh - 0.08 - abs(y));
	if (m <= 0.0) {
		return 0.0;
	}
	float panes = max(wk.w, 1.0);
	float u = (x / (2.0 * hw) + 0.5) * panes;
	float to_bar = abs(fract(u + 0.5) - 0.5) * 2.0 * hw / panes;   // metres to the nearest mullion
	if (panes > 1.5) {
		m *= smoothstep(0.0, soft, to_bar - 0.025);
	}
	if (wd.w > 0.5) {
		// Blind slats 8.5 cm apart, tilted open: about half the light comes through, in bands.
		// The slats sit right at the glass and the city's light is hard: their edges stay sharper than the frame's.
		float band = abs(fract(y / 0.085) - 0.5) * 0.085;
		float open_w = 0.021;
		float sb = 0.003 + 0.008 * travel;
		m *= mix(0.5, smoothstep(open_w + sb, open_w - sb, band), clamp(1.0 - sb / 0.035, 0.0, 1.0));
	}
	// Rain on the glass: thin runs and beads drifting down, their shadows dappling the patch.
	float r = value_noise(vec2(x * 11.0, y * 4.0 + tm * 0.9)) * value_noise(vec2(x * 23.0 + 5.0, y * 9.0 + tm * 1.7));
	m *= 1.0 - 0.45 * smoothstep(0.18, 0.5, r) * (1.0 - clamp(soft / 0.25, 0.0, 1.0));
	return m;
}

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 world_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);

	// Per-vertex lighting.
	// Ambient is slightly stronger on upward faces so shapes read without a nearby light.
	vec3 lit = ambient * (0.8 + 0.35 * world_nrm.y);
	bool px = gr_quality > 0.5;
	vec4 gl[6] = vec4[](gr_lp0, gr_lp1, gr_lp2, gr_lp3, gr_lp4, gr_lp5);
	for (int i = 0; i < light_count; i++) {
		vec3 to_light = light_pos[i] - world_pos;
		float dist = length(to_light);
		if (dist < light_radius) {
			float att = 1.0 - dist / light_radius;
			float ndl = max(dot(world_nrm, to_light / max(dist, 0.001)), 0.0);
			// A light the fragment draws per pixel keeps only the rest of its share here.
			float keep = 1.0;
			if (px) {
				for (int j = 0; j < 6; j++) {
					vec3 dd = gl[j].xyz - light_pos[i];
					if (dot(dd, dd) < 0.0004) {
						keep = 1.0 - gl[j].w;
					}
				}
			}
			lit += light_col[i] * att * att * (0.25 + 0.75 * ndl) * keep;
		}
	}
	v_light = lit;
	v_mask = UV2;
	v_world = world_pos;
	v_nrm = world_nrm;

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

// Cotangent frame from screen derivatives: no mesh tangents needed (the batches have none).
vec3 bumped(vec3 n, vec3 p, vec2 uv, vec3 m) {
	vec3 dp1 = dFdx(p);
	vec3 dp2 = dFdy(p);
	vec2 du1 = dFdx(uv);
	vec2 du2 = dFdy(uv);
	vec3 dp2perp = cross(dp2, n);
	vec3 dp1perp = cross(n, dp1);
	vec3 t = dp2perp * du1.x + dp1perp * du2.x;
	vec3 b = dp2perp * du1.y + dp1perp * du2.y;
	float k = max(dot(t, t), dot(b, b));
	if (k < 1e-12) {
		return n;
	}
	float inv = inversesqrt(k);
	return normalize(t * inv * m.x + b * inv * m.y + n * m.z);
}

void fragment() {
	vec2 uv = v_uvw.xy / v_uvw.z;
	vec4 tex = texture(albedo_tex, uv);
	// Ground (only ground materials get `wet`): break the 4 m repeat of the road and paving textures (4 Dec 2026, the
	// user: the same blotches on every road square). A second copy turned a quarter is blended in by a slow
	// world-space field. A quarter turn keeps tile edges on tile edges, so joints still line up; nothing has a seam.
	vec2 uv_turn = vec2(-uv.y, uv.x);
	float turn_mix = 0.0;
	if (wet > 0.0 && v_nrm.y > 0.7) {
		turn_mix = smoothstep(0.42, 0.58, value_noise(v_world.xz * 0.13 + vec2(3.0, 71.0)));
		if (turn_mix > 0.0) {
			tex = mix(tex, texture(albedo_tex, uv_turn), turn_mix);
		}
	}
	float self_lit = max(emission, 1.0 - tex.a);
#ifdef PS1_CUT
	// Only the cut-out variant (ps1_cut.gdshader) has a discard in it, so the rest of the city keeps early depth.
	if (tex.a < alpha_cut) {
		discard;
	}
	self_lit = emission;
#endif
	// COLOR is the mesh's vertex colour (white when a mesh has none).
	vec3 paint = COLOR.rgb;
	if (recolour > 0.5) {
		float lum = dot(paint, vec3(0.3, 0.5, 0.2));
		vec3 skin = paint * skin_tint;
		vec3 hair = lum * 12.0 * hair_tint;
		vec3 outfit = lum * 3.0 * outfit_tint;
		paint = mix(mix(skin, hair, v_mask.y), outfit, v_mask.x);
	}
	vec3 hue = tint.rgb;
	if (cycle > 0.0) {
		hue = mix(tint.rgb, cycle_tint, 0.5 + 0.5 * sin(TIME * cycle + pulse_seed * 6.28));
	}
	vec3 base = tex.rgb * hue * paint;
	vec3 n = normalize(v_nrm);
	float dist = length(v_world - CAMERA_POSITION_WORLD);
	bool high = gr_quality > 0.5;

	// Grime on walls: dirt kicked up over the first metre and a half, and rain streaks running down.
	if (grime > 0.0 && abs(n.y) < 0.6) {
		float h = v_world.y - grime_floor;
		float run = abs(n.x) > abs(n.z) ? v_world.z : v_world.x;
		float foot = 1.0 - smoothstep(0.0, 1.6, h);
		foot *= foot * (0.75 + 0.5 * value_noise(vec2(run * 0.7, 3.0)));   // splash line uneven along the wall
		float streak = value_noise(vec2(run * 2.3, v_world.y * 0.12));
		streak = smoothstep(0.5, 0.9, streak) * value_noise(vec2(run * 0.4, v_world.y * 0.05 + 7.0));
		float dirt = clamp(foot * 0.55 + streak * 0.38, 0.0, 0.65) * grime;
		base *= 1.0 - dirt * (1.0 - self_lit);
	}

	// The wet ground: how wet here (dry under a deck) and where water stands.
	float amount = 0.0;
	float puddle = 0.0;
	float roofed = 0.0;
	if (wet > 0.0) {
		amount = wet;
		if (dry_rect.z > 0.0 && v_world.y < dry_below2) {
			vec2 m = (v_world.xz - dry_rect.xy) / dry_rect.zw;
			if (m.x >= 0.0 && m.y >= 0.0 && m.x < 1.0 && m.y < 1.0) {
				vec4 dm = texture(dry_mask, m);
				roofed = step(0.5, v_world.y < dry_below ? dm.r : dm.g);
			}
		}
		// Under a deck no rain falls: the ground is only damp (grease and run-off), with no standing water.
		amount *= 1.0 - (1.0 - SHELTER_DAMP) * roofed;
		// Puddles are fixed to the ground (world space), so they do not crawl when the camera moves.
		puddle = puddle_at(v_world.xz) * amount * (1.0 - roofed);
	}

	vec3 lit_px = vec3(0.0);
	vec3 shine_px = vec3(0.0);
	if (high) {
		// Grain up close, laid in the world (floor by x/z, walls by their run and height).
		if (detail > 0.0 && dist < 25.0) {
			vec3 an = abs(n);
			vec2 dp = an.y > 0.6 ? v_world.xz : (an.x > an.z ? vec2(v_world.z, v_world.y) : vec2(v_world.x, v_world.y));
			float g = texture(gr_detail, dp / DETAIL_TILE).r;
			base *= 1.0 + (g - 0.5) * 0.55 * detail * (1.0 - smoothstep(8.0, 25.0, dist)) * (1.0 - self_lit);
		}
		vec3 nn = n;
		if (normal_strength > 0.0) {
			vec3 m = texture(normal_tex, uv).xyz * 2.0 - 1.0;
			m.xy *= normal_strength * (1.0 - puddle);   // standing water is flat
			nn = bumped(n, v_world, uv, normalize(m));
			if (turn_mix > 0.0) {   // the turned copy's bumps, in its own frame (bumped takes the frame from the uv)
				vec3 m2 = texture(normal_tex, uv_turn).xyz * 2.0 - 1.0;
				m2.xy *= normal_strength * (1.0 - puddle);
				nn = normalize(mix(nn, bumped(n, v_world, uv_turn, normalize(m2)), turn_mix));
			}
		}
		vec3 eye = normalize(CAMERA_POSITION_WORLD - v_world);
		vec4 lp[6] = vec4[](gr_lp0, gr_lp1, gr_lp2, gr_lp3, gr_lp4, gr_lp5);
		vec4 lc[6] = vec4[](gr_lc0, gr_lc1, gr_lc2, gr_lc3, gr_lc4, gr_lc5);
		// Wet ground shines hard where water stands, softer where it is only damp.
		float spec_k = gloss + amount * mix(0.3, 1.8, puddle / max(amount, 0.001));
		float spec_p = mix(36.0, 120.0, puddle / max(amount, 0.001));
		for (int i = 0; i < 6; i++) {
			if (lp[i].w <= 0.0) {
				continue;
			}
			vec3 to_light = lp[i].xyz - v_world;
			float d = length(to_light);
			if (d >= light_radius) {
				continue;
			}
			vec3 l = to_light / max(d, 0.001);
			float att = 1.0 - d / light_radius;
			att *= att;
			if (falloff > 0.0) {
				att *= min((1.0 + falloff * 5.0) / (1.0 + falloff * d * d), 2.0);
			}
			// Wrapped like the vertex light so a light handed over between the two keeps its brightness...
			float ndl = dot(nn, l);
			float diff = 0.25 + 0.75 * max(ndl, 0.0);
			// ...but thrown down and narrowed: lamps and signs overhead leave a pool under them and less round it.
			float overhead = smoothstep(0.45, 0.92, l.y);
			float pool = 0.7 + POOL * overhead * (1.0 - d / light_radius);
			vec3 c = lc[i].rgb * lp[i].w * att;
			lit_px += c * diff * pool;
			if (spec_k > 0.0 && ndl > 0.0) {
				float s = pow(max(dot(nn, normalize(l + eye)), 0.0), spec_p);
				shine_px += c * s * spec_k;
			}
		}
		// City light through the windows of the home the player is in.
		vec4 wc[4] = vec4[](gr_wc0, gr_wc1, gr_wc2, gr_wc3);
		vec4 wu[4] = vec4[](gr_wu0, gr_wu1, gr_wu2, gr_wu3);
		vec4 wd[4] = vec4[](gr_wd0, gr_wd1, gr_wd2, gr_wd3);
		vec4 wk[4] = vec4[](gr_wk0, gr_wk1, gr_wk2, gr_wk3);
		for (int i = 0; i < 4; i++) {
			if (wc[i].w <= 0.0) {
				continue;
			}
			float travel;
			float m = window_pass(v_world, wc[i], wu[i], wd[i], wk[i], TIME, travel);
			if (m > 0.0) {
				float ndl = max(dot(nn, -wd[i].xyz), 0.0);
				lit_px += wk[i].rgb * wc[i].w * m * ndl / (1.0 + 0.06 * travel * travel);
			}
		}
	}

	// The driven vehicle's headlights and brake lights.
	vec3 lamp_px = vec3(0.0);
	if (gr_hl_pos.w > 0.0) {
		vec3 d = v_world - gr_hl_pos.xyz;
		vec3 f = gr_hl_dir.xyz;
		float ahead = dot(d, f);
		float dist_l = length(d);
		if (ahead > 0.3 && dist_l < gr_hl_dir.w) {
			// A wide, flat beam: the spread across is measured against the spread up and down.
			vec3 r = normalize(cross(f, vec3(0.0, 1.0, 0.0)));
			vec3 u = cross(r, f);
			vec2 s = vec2(dot(d, r), dot(d, u)) / ahead;
			float cone = 1.0 - smoothstep(0.55, 1.0, length(s / vec2(0.62, 0.30)));
			float x = dist_l / gr_hl_dir.w;
			float att = (1.0 - x) * (1.0 - 0.5 * x) * min(ahead / 2.5, 1.0);   // carries further than a street lamp
			float ndl = max(dot(n, -d / max(dist_l, 0.001)), 0.0);
			lamp_px += HEADLIGHT_COL * gr_hl_pos.w * cone * att * (0.6 + 0.4 * ndl);   // headlights skim the road, so the angle counts for little
		}
	}
	if (gr_bl_pos.w > 0.0) {
		vec3 d = v_world - gr_bl_pos.xyz;
		float dist_b = length(d);
		if (dist_b < BRAKE_REACH) {
			float att = 1.0 - dist_b / BRAKE_REACH;
			float ndl = max(dot(n, -d / max(dist_b, 0.001)), 0.0);
			lamp_px += BRAKE_COL * gr_bl_pos.w * att * att * (0.3 + 0.7 * ndl);
		}
	}

	// Self-lit pixels glow at `glow` strength up close and fall away with distance,
	// so a city of windows reads as lights in haze and not as glare.
	// Where a distant texel is a blend of lit and unlit pixels, the lit share keeps its
	// full glow (the texel's colour is already dimmed by the blend), so far towers show the
	// true average of their windows.
	// A room with its lights off: its window pixels are dark glass lit like the wall round them.
	if (windows > 0.5 && self_lit > 0.001) {
		float off = 1.0 - window_on(v_world, v_nrm, TIME + window_shift);
		base = mix(base, base * vec3(0.1, 0.11, 0.13), off * min(self_lit * 2.0, 1.0));
		self_lit *= 1.0 - off;
	}
	vec3 lighting = (v_light + lit_px + lamp_px) * (1.0 - self_lit) + vec3(glow * mix(1.0, 0.8, v_far) * neon_level(TIME)) * min(self_lit * 8.0, 1.0);
	vec3 col = base * lighting + min(shine_px, vec3(0.6)) * (1.0 - self_lit);
	if (amount > 0.0) {
		// Wet ground is darker (standing water darker still), and mirrors the lights over it.
		vec3 d = normalize(v_world - CAMERA_POSITION_WORLD);
		float graze = pow(1.0 - clamp(-d.y, 0.0, 1.0), 3.0);
		float shine = amount * mix(0.3, 1.0, puddle / max(amount, 0.001)) * (0.3 + 0.7 * graze);
		col = col * mix(1.0, 0.86, amount) * (1.0 - 0.25 * puddle) + wet_reflection(v_world, CAMERA_POSITION_WORLD) * shine * 0.5 + fog_color * shine * 0.25;
	}
	// Lit windows and signs carry further through the haze than walls do.
	ALBEDO = mix(col, fog_color, v_fog * mix(1.0, 0.62, self_lit));
}
