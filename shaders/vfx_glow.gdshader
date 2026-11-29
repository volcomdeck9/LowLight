// Small lights that face the camera (vfx.gd): aircraft and tower strobes, thruster glow.
// Added to the frame, never smaller than `min_pixels` 3D pixels so a far strobe still shows,
// and faded by the smog (less than walls, as lit pixels are in ps1.gdshader).
// Per instance: scale = size in metres, COLOR = colour (rgb) times strength (a),
// INSTANCE_CUSTOM = (blink period s, phase 0..1, time lit s, 0); a period of 0 is steady.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

#include "res://shaders/vfx_common.gdshaderinc"

uniform float min_pixels = 1.6;

varying vec3 v_col;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	float dist = length(centre - CAMERA_POSITION_WORLD);
	// A 3D pixel at this distance is 2 * dist / (240 * P[1][1]) metres tall.
	float size = max(length(MODEL_MATRIX[0].xyz), min_pixels * 2.0 * dist / (240.0 * PROJECTION_MATRIX[1][1]));
	vec3 p = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = vfx_snap(PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0));
	float on = 1.0;
	if (INSTANCE_CUSTOM.x > 0.0) {
		on = step(fract(TIME / INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y) * INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.z);
	}
	v_col = COLOR.rgb * COLOR.a * on * (1.0 - 0.62 * vfx_fog(centre, CAMERA_POSITION_WORLD));
}

void fragment() {
	// A hard core and a dim halo: two steps, no smooth falloff.
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = v_col * (step(r, 0.45) + 0.3 * step(r, 1.0));
}
