// Smoke, steam, spray and downwash puffs (vfx_steam.gd, weapons.gd). One MultiMesh of camera-facing
// quads; each instance is written once when it is born and the shader moves it from then on, so the
// script never touches a live puff. Instance origin = where it was born, INSTANCE_CUSTOM = (birth time
// on the wrapped clock, life, drift x, drift z), COLOR = light colour picked up where it was born (rgb)
// and density (a). The instance basis carries the size (length of x) and, as ratios to it, how fast
// this puff rises (y) and how far it spreads (z): a uniform scale is the material's own rise and spread.
// Each puff is one of the four wisps in puff_tex (vfx_steam.gd `smoke_tex`: A density, R light from the
// top-left, G fine detail). A second, counter-turning read of the same wisp churns the detail as it
// rises, and the thin parts eat away first as it ages, so a puff breaks up into wisps instead of fading
// as a disc. Soft edges against the scene's depth, so no hard line where smoke meets the road or a wall.
// Smooth alpha (the clean picture: no hard steps, no dither). No depth write.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, skip_vertex_transform;

#include "res://shaders/vfx_common.gdshaderinc"

uniform sampler2D puff_tex : filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float now = 0.0;          // the owner's clock, counted round PUFF_WRAP
uniform float wrap = 60.0;        // PUFF_WRAP
uniform float rise = 1.4;         // m/s straight up at birth, easing off
uniform float size_start = 0.6;   // quad size at birth and death, metres
uniform float size_end = 3.0;
uniform float erode = 0.5;        // how much of the thin smoke is eaten away by the end of a life
uniform float soft = 0.7;         // metres over which a puff fades into what is behind it

varying vec3 v_tint;
varying float v_density;
varying float v_fog;
varying float v_erode;
varying vec2 v_cell;              // which of the four wisps, as an atlas offset
varying vec2 v_uv2;               // the counter-turning second read

vec2 turn(vec2 uv, float a, float scale) {
	uv -= 0.5;
	float c = cos(a);
	float s = sin(a);
	return vec2(uv.x * c - uv.y * s, uv.x * s + uv.y * c) * scale + 0.5;
}

void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.x, wrap);
	float life = max(INSTANCE_CUSTOM.y, 0.01);
	float t = age / life;
	if (t < 0.0 || t > 1.0) {
		POSITION = vec4(2.0, 2.0, 0.5, 1.0);   // dead or not yet born: off screen
	} else {
		float seed = INSTANCE_CUSTOM.x * 7.31 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.53;
		float pick = floor(vfx_hash(seed) * 4.0);
		v_cell = vec2(mod(pick, 2.0), floor(pick / 2.0)) * 0.5;
		float scale = length(MODEL_MATRIX[0].xyz);
		float rise_k = length(MODEL_MATRIX[1].xyz) / max(scale, 0.0001);
		float grow_k = length(MODEL_MATRIX[2].xyz) / max(scale, 0.0001);
		// Turned at birth and turning slowly as it rises; the light stays top-left because only the
		// outline turns (UVs), not the quad. The second read turns the other way.
		float spin0 = (vfx_hash(seed + 1.7) - 0.5) * 6.28;
		float rate = (vfx_hash(seed + 3.1) - 0.5) * 1.4;
		float lift = rise * rise_k * life * (t - 0.4 * t * t);
		// Carried by the drift, slowing as the air takes it.
		vec2 carry = INSTANCE_CUSTOM.zw * age * (1.0 - 0.35 * t);
		vec3 centre = MODEL_MATRIX[3].xyz + vec3(carry.x, lift, carry.y);
		// Swells fast, then slows: smoke spreading out.
		float grow = 1.0 - (1.0 - t) * (1.0 - t);
		float size = mix(size_start, size_end * grow_k, grow) * scale;
		vec3 p = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
		VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;   // view space, for the soft edge in the fragment
		POSITION = vfx_snap(PROJECTION_MATRIX * vec4(VERTEX, 1.0));
		v_uv2 = turn(UV, -(spin0 * 0.7 + rate * t * 2.0), 0.8 + 0.15 * t);
		UV = turn(UV, spin0 + rate * t, 1.0);
		v_tint = COLOR.rgb;
		// Comes in quickly and thins as it spreads; the erosion in the fragment does the rest.
		v_density = COLOR.a * smoothstep(0.0, 0.1, t) * (1.0 - t * t);
		v_erode = erode * t;
		v_fog = vfx_fog(p, CAMERA_POSITION_WORLD);
		// Thin out a puff the camera is inside, so walking through steam does not blank the view.
		v_density *= smoothstep(0.6, 3.0, length(centre - CAMERA_POSITION_WORLD));
	}
}

void fragment() {
	vec2 uv = UV;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		discard;
	}
	vec4 a1 = texture(puff_tex, v_cell + uv * 0.5);
	vec2 uv2 = clamp(v_uv2, vec2(0.0), vec2(1.0));
	vec4 a2 = texture(puff_tex, v_cell + uv2 * 0.5);
	float detail = mix(a1.g, a2.g, 0.5);
	// The body of the wisp, with the thin parts eaten away first as it ages.
	float body = a1.a * mix(0.7, 1.0, a2.a);
	float keep = smoothstep(v_erode, v_erode + 0.5, detail * 0.6 + body * 0.55);
	float dens = body * keep;
	// Soft against the scene: fade where the puff runs into the ground or a wall.
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float behind = -view.z / view.w;
	float near = smoothstep(0.0, soft, behind + VERTEX.z);
	float a = dens * v_density * near;
	if (a <= 0.004) {
		discard;
	}
	// Lit from the top-left where it was born; thin edges let a little more light through.
	float light = mix(a1.r, a2.r, 0.35);
	vec3 col = v_tint * mix(0.5, 1.25, light) * (1.0 + 0.2 * (1.0 - dens));
	ALBEDO = mix(col, fog_color, v_fog);
	ALPHA = min(a, 0.9);
}
