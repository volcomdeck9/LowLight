// Steam, smog and spray puffs (vfx.gd). One MultiMesh of camera-facing quads; each instance
// is written once when it is born and the shader moves it from then on, so the script never
// touches a live puff. Instance origin = where it was born, INSTANCE_CUSTOM = (birth time on the wrapped clock,
// life, drift x, drift z), COLOR = light colour picked up at the vent (rgb) and density (a).
// Drawn with screen-door dither: solid pixels, no sorting, the PS1 way.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/vfx_common.gdshaderinc"

uniform sampler2D puff_tex : filter_nearest;
uniform float now = 0.0;          // vfx.gd's clock, counted round PUFF_WRAP
uniform float wrap = 60.0;        // vfx.gd's PUFF_WRAP
uniform float rise = 1.4;         // m/s straight up at birth, easing off
uniform float size_start = 0.6;   // quad size at birth and death, metres
uniform float size_end = 3.0;

varying vec3 v_tint;
varying float v_density;
varying float v_fog;

void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.x, wrap);
	float life = max(INSTANCE_CUSTOM.y, 0.01);
	float t = age / life;
	if (t < 0.0 || t > 1.0) {
		POSITION = vec4(2.0, 2.0, 0.5, 1.0);   // dead or not yet born: off screen
	} else {
		float lift = rise * life * (t - 0.4 * t * t);
		vec3 centre = MODEL_MATRIX[3].xyz + vec3(INSTANCE_CUSTOM.z * age, lift, INSTANCE_CUSTOM.w * age);
		float size = mix(size_start, size_end, sqrt(t)) * length(MODEL_MATRIX[0].xyz);
		vec3 p = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
		POSITION = vfx_snap(PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0));
		v_tint = COLOR.rgb;
		v_density = COLOR.a * smoothstep(0.0, 0.12, t) * (1.0 - t);
		v_fog = vfx_fog(p, CAMERA_POSITION_WORLD);
		// Thin out a puff the camera is inside, so walking through steam does not blank the view.
		v_density *= smoothstep(1.0, 4.0, length(centre - CAMERA_POSITION_WORLD));
	}
}

void fragment() {
	float d = texture(puff_tex, UV).r * v_density;
	if (d < vfx_bayer(vfx_cell(FRAGCOORD.xy, VIEWPORT_SIZE))) {
		discard;
	}
	ALBEDO = mix(v_tint, fog_color, v_fog);
}
