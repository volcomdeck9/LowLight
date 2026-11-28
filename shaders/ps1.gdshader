// PS1-style surface shader.
// - vertex snapping (geometry wobble)
// - affine texture mapping (texture swim)
// - per-vertex lighting from a fixed list of neon lights
// - linear distance fog
// - texture alpha < 1 marks self-lit pixels (windows, stripes)
// - vertex colours multiply the texture (used for the painted character)
shader_type spatial;
render_mode unshaded, cull_back;

const int MAX_LIGHTS = 64;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float emission = 0.0;

// Character recolouring (off for everything else). The painted character mesh
// stores masks in UV2: x = outfit, y = hair; the rest is skin.
uniform float recolour = 0.0;
uniform vec3 outfit_tint : source_color = vec3(1.0);
uniform vec3 hair_tint : source_color = vec3(1.0);
uniform vec3 skin_tint : source_color = vec3(1.0);

// Snap grid in half-screen units: (160, 120) snaps to whole pixels of the
// 320x240 view (true PS1); (320, 240) snaps to half pixels, a milder wobble.
uniform vec2 snap_res = vec2(320.0, 240.0);
// 0 = normal perspective-correct textures, 1 = full PS1 texture swim.
uniform float affine = 0.3;

uniform vec3 ambient = vec3(0.24, 0.21, 0.34);
uniform vec3 fog_color : source_color = vec3(0.05, 0.02, 0.09);
uniform float fog_start = 14.0;
uniform float fog_end = 72.0;

uniform vec3 light_pos[MAX_LIGHTS];
uniform vec3 light_col[MAX_LIGHTS];
uniform int light_count = 0;
uniform float light_radius = 20.0;

varying vec3 v_uvw;
varying vec3 v_light;
varying float v_fog;
varying vec2 v_mask;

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

	// Vertex snapping in screen space.
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view_pos;
	vec3 ndc = clip.xyz / clip.w;
	ndc.xy = floor(ndc.xy * snap_res + 0.5) / snap_res;
	clip.xyz = ndc * clip.w;
	POSITION = clip;

	// Affine mapping: cancel perspective correction.
	float w = mix(1.0, clip.w, affine);
	v_uvw = vec3(UV * uv_scale * w, w);

	v_fog = clamp((length(view_pos.xyz) - fog_start) / (fog_end - fog_start), 0.0, 1.0);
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
	vec3 col = tex.rgb * tint.rgb * paint * mix(v_light, vec3(1.0), self_lit);
	ALBEDO = mix(col, fog_color, v_fog);
}
