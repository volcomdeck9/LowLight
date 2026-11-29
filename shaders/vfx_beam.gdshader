// Searchlight beams (vfx.gd): an open cone, light added to the frame. Brightest along the
// middle of the cone as seen (where the sight line crosses most of it) and near the lamp,
// fading out down its length and in the smog. The post pass dithers the faint end.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

#include "res://shaders/vfx_common.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.75, 0.85, 1.0);
uniform float strength = 0.12;
uniform float beam_length = 160.0;   // the cone mesh's height; its lamp end is at -y

varying float v_along;
varying vec3 v_normal;
varying vec3 v_world;

void vertex() {
	v_along = clamp(0.5 + VERTEX.y / beam_length, 0.0, 1.0);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	POSITION = vfx_snap(PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_world, 1.0));
}

void fragment() {
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_world);
	float core = pow(abs(dot(v_normal, to_eye)), 1.5);
	float fade = pow(1.0 - v_along, 1.6);
	float fog = vfx_fog(v_world, CAMERA_POSITION_WORLD);
	ALBEDO = colour * strength * core * fade * (1.0 - 0.7 * fog);
}
