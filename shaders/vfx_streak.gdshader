// Tracer rounds (weapons.gd): one MultiMesh of quads, each stretched along the round's path and
// turned about it to face the camera. Instance origin = the round's head, basis z = the streak
// (direction times length, pointing back along the path), basis x = width; COLOR = colour times
// strength. Added to the frame, never thinner than `min_pixels` 3D pixels, faded by the smog.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

#include "res://shaders/vfx_common.gdshaderinc"

uniform float min_pixels = 1.0;

varying vec3 v_col;

void vertex() {
	vec3 head = MODEL_MATRIX[3].xyz;
	vec3 tail = MODEL_MATRIX[2].xyz;
	float dist = length(head - CAMERA_POSITION_WORLD);
	float width = max(length(MODEL_MATRIX[0].xyz), min_pixels * 2.0 * dist / (240.0 * PROJECTION_MATRIX[1][1]));
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - head);
	vec3 side = cross(normalize(tail + vec3(0.0, 1e-5, 0.0)), to_eye);
	side = length(side) > 1e-4 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
	// The quad's VERTEX.y runs -0.5..0.5: 0.5 is the head, -0.5 the far end of the tail.
	vec3 p = head + tail * (0.5 - VERTEX.y) + side * VERTEX.x * width;
	POSITION = vfx_snap(PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0));
	v_col = COLOR.rgb * COLOR.a * (1.0 - 0.62 * vfx_fog(head, CAMERA_POSITION_WORLD));
}

void fragment() {
	// Brighter at the head (UV.y 0): two steps along the streak, no smooth falloff.
	ALBEDO = v_col * (0.45 + 0.55 * step(UV.y, 0.35));
}
