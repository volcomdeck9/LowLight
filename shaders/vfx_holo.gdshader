// Holograms (vfx.gd): a mask texture (alpha = shape) shown as light added to the frame,
// with scanlines on every other 3D pixel row, a bright band drifting up through it, a faint
// flutter, and now and then a band of rows torn sideways for a moment. Fades in the smog.
// `face` 1 turns the quad about the vertical to face the camera; 0 keeps it as placed.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

#include "res://shaders/vfx_common.gdshaderinc"

uniform sampler2D mask : filter_nearest;
uniform vec3 colour : source_color = vec3(0.2, 0.9, 1.0);
uniform float strength = 0.5;
uniform float face = 0.0;
uniform float seed = 0.0;
uniform vec2 uv_scale = vec2(1.0);

varying float v_fog;

void vertex() {
	vec3 p;
	if (face > 0.5) {
		vec3 centre = MODEL_MATRIX[3].xyz;
		vec3 to_eye = CAMERA_POSITION_WORLD - centre;
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(to_eye.x, 0.0, to_eye.z) + vec3(0.0001, 0.0, 0.0)));
		p = centre + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	} else {
		p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
	POSITION = vfx_snap(PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0));
	v_fog = vfx_fog(p, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	// Glitch: in about one half-second slot in eight, a band of rows slides sideways.
	float slot = floor(TIME * 2.0 + seed * 3.0);
	float band = vfx_hash(slot * 1.7 + seed);
	if (vfx_hash(slot + seed * 11.0) > 0.875 && abs(fract(uv.y) - band) < 0.07) {
		uv.x += (vfx_hash(slot + 5.0) - 0.5) * 0.3;
	}
	float shape = texture(mask, uv).a;
	float scan = mix(0.45, 1.0, step(0.5, fract(vfx_cell(FRAGCOORD.xy, VIEWPORT_SIZE).y * 0.5)));
	float sweep = 1.0 + 0.8 * exp(-pow((fract(UV.y + TIME * 0.12 + seed) - 0.5) * 14.0, 2.0));
	float flutter = 0.88 + 0.12 * vfx_hash(floor(TIME * 10.0) + seed * 7.0);
	ALBEDO = colour * strength * shape * scan * sweep * flutter * (1.0 - v_fog * 0.8);
}
