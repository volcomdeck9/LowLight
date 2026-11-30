// Smoke, steam, spray and downwash puffs (vfx_steam.gd, weapons.gd). One MultiMesh of camera-facing
// quads; each instance is written once when it is born and the shader moves it from then on, so the
// script never touches a live puff. Instance origin = where it was born, INSTANCE_CUSTOM = (birth time
// on the wrapped clock, life, drift x, drift z), COLOR = light colour picked up where it was born (rgb)
// and density (a).
// Each puff is one of the four billow clouds in puff_tex (Tex.puff), turned and slowly spun by a hash
// of its birth time, lit on its top-left and shaded underneath. It is drawn with PS1-style
// semi-transparency: alpha comes in a few hard steps (no dither: a screen-door pattern read as a
// checkerboard over the street), and the edges stay hard pixels. No depth write, so puffs
// layer over each other in pool order instead of cutting holes.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

#include "res://shaders/vfx_common.gdshaderinc"

uniform sampler2D puff_tex : filter_nearest;
uniform float now = 0.0;          // the owner's clock, counted round PUFF_WRAP
uniform float wrap = 60.0;        // PUFF_WRAP
uniform float rise = 1.4;         // m/s straight up at birth, easing off
uniform float size_start = 0.6;   // quad size at birth and death, metres
uniform float size_end = 3.0;
uniform float steps = 5.0;        // alpha levels: few, like the old hardware's blend modes

varying vec3 v_tint;
varying float v_density;
varying float v_fog;
varying vec2 v_cell;              // which of the four clouds, as an atlas offset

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
		// Turned at birth and spinning a little as it rises; the light stays top-left because
		// only the outline turns (UVs), not the quad.
		float spin = (vfx_hash(seed + 1.7) - 0.5) * 6.28 + (vfx_hash(seed + 3.1) - 0.5) * 1.2 * t;
		float lift = rise * life * (t - 0.4 * t * t);
		vec3 centre = MODEL_MATRIX[3].xyz + vec3(INSTANCE_CUSTOM.z * age, lift, INSTANCE_CUSTOM.w * age);
		// Swells fast, then slows: smoke spreading out.
		float size = mix(size_start, size_end, 1.0 - (1.0 - t) * (1.0 - t)) * length(MODEL_MATRIX[0].xyz);
		vec3 p = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
		POSITION = vfx_snap(PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0));
		vec2 uv = UV - 0.5;
		float c = cos(spin);
		float s = sin(spin);
		UV = vec2(uv.x * c - uv.y * s, uv.x * s + uv.y * c) + 0.5;
		v_tint = COLOR.rgb;
		// Comes in quickly, thins as it spreads, gone at the end.
		v_density = COLOR.a * smoothstep(0.0, 0.08, t) * (1.0 - t) * (1.0 - 0.35 * t);
		v_fog = vfx_fog(p, CAMERA_POSITION_WORLD);
		// Thin out a puff the camera is inside, so walking through steam does not blank the view.
		v_density *= smoothstep(1.0, 4.0, length(centre - CAMERA_POSITION_WORLD));
	}
}

void fragment() {
	vec2 uv = UV;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		discard;
	}
	vec4 cloud = texture(puff_tex, v_cell + uv * 0.5);
	float a = cloud.a * v_density;
	a = floor(a * steps + 0.4) / steps;
	if (a <= 0.0) {
		discard;
	}
	// The light picked up where it was born, brighter on the lit side, darker underneath.
	vec3 col = v_tint * mix(0.6, 1.2, cloud.r);
	ALBEDO = mix(col, fog_color, v_fog);
	ALPHA = min(a, 0.85);
}
