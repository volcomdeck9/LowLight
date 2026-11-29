// Engine exhaust (vfx_jet.gd): a tapered tube along +z (uv.y 0 at the nozzle, 1 at the tip), light
// added to the frame. White-hot at the nozzle, the craft's glow colour down the plume, turbulence
// running back along it, shock diamonds when the engine is pushed hard, and a dithered ragged tip
// on the chunky grid. `flare` mode draws a camera-facing disc of glow at the nozzle instead.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

#include "res://shaders/vfx_common.gdshaderinc"

uniform vec3 hot : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 colour : source_color = vec3(0.2, 0.9, 1.0);
uniform vec3 fringe : source_color = vec3(0.45, 0.3, 1.0);
uniform float power = 0.0;       // 0 idle .. 1 full: brighter, longer hot core
uniform float boost = 0.0;       // 0..1 afterburner: shock diamonds, violet fringe
uniform float strength = 1.0;    // overall level (sputtering, fading out)
uniform float seed = 0.0;
uniform bool flare = false;

varying vec3 v_world;
varying vec3 v_normal;

void vertex() {
	if (flare) {
		// Face the camera from the nozzle.
		vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float size = length(MODEL_MATRIX[0].xyz);
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		v_world = centre + (right * VERTEX.x + up * VERTEX.y) * size;
		v_normal = INV_VIEW_MATRIX[2].xyz;
	} else {
		v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		v_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	}
	POSITION = vfx_snap(PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_world, 1.0));
}

void fragment() {
	float fog = vfx_fog(v_world, CAMERA_POSITION_WORLD);
	float threshold = vfx_bayer(vfx_cell(FRAGCOORD.xy, VIEWPORT_SIZE));
	if (flare) {
		float r = length(UV - 0.5) * 2.0;
		float glow = pow(max(1.0 - r, 0.0), 2.2);
		if (glow < threshold * 0.25) {
			discard;
		}
		vec3 c = mix(colour, hot, smoothstep(0.35, 0.9, glow));
		ALBEDO = c * glow * strength * (0.35 + 0.35 * power + 0.5 * boost) * (1.0 - 0.8 * fog);
	} else {
		float t = UV.y;
		vec3 to_eye = normalize(CAMERA_POSITION_WORLD - v_world);
		float facing = abs(dot(v_normal, to_eye));          // brightest through the middle of the plume
		float flick = 0.88 + 0.12 * vfx_hash(floor(TIME * 20.0) + seed);
		// Turbulence: bright knots carried back along the plume, a little different round it.
		float knots = 0.75 + 0.25 * sin(t * 26.0 - TIME * 55.0 + UV.x * 18.85 + seed);
		// Shock diamonds: standing bright bands, closer together near the nozzle.
		float diamonds = boost * pow(abs(sin(pow(t, 0.8) * 5.0 * 3.14159)), 6.0) * (1.0 - t) * facing;
		float body = pow(facing, 1.3) * pow(1.0 - t, 1.4 - 0.6 * power) * knots * flick;
		float level = (body + diamonds * 1.4) * strength;
		// A ragged, dithered tip rather than a smooth fade.
		if (level < threshold * 0.12 + 0.01) {
			discard;
		}
		// White only right at the nozzle (further back when pushed), the craft's colour down the plume.
		float heat = clamp(1.0 - t * (4.5 - 2.5 * power - 1.0 * boost) + 0.7 * diamonds, 0.0, 1.0);
		vec3 c = mix(colour, hot, heat * heat);
		c = mix(c, fringe, boost * smoothstep(0.3, 0.9, t) * 0.8);
		ALBEDO = c * level * (0.36 + 0.32 * power + 0.34 * boost) * (1.0 - 0.8 * fog);
	}
}
