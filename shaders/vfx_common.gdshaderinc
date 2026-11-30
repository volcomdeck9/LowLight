// Shared by the vfx_* shaders: the vertex snap and the smog of ps1.gdshader, so effects
// sit in the world like every other surface. Keep these numbers in step with ps1.gdshader.
uniform vec3 fog_color : source_color = vec3(0.11, 0.06, 0.15);   // set from World.FOG

const vec2 VFX_SNAP = vec2(320.0, 240.0);
const float VFX_FOG_START = 8.0;
const float VFX_FOG_LENGTH = 175.0;
const float VFX_FOG_HEIGHT = 85.0;

// The snap went with the rest of the pixel treatment (29 Nov 2026); set this to true to bring it back.
const bool VFX_RETRO = false;

vec4 vfx_snap(vec4 clip) {
	if (VFX_RETRO && clip.w > 0.0) {
		vec3 ndc = clip.xyz / clip.w;
		ndc.xy = floor(ndc.xy * VFX_SNAP + 0.5) / VFX_SNAP;
		clip.xyz = ndc * clip.w;
	}
	return clip;
}

// Share of the colour lost to smog between the eye and `p`, as ps1.gdshader works it out.
float vfx_fog(vec3 p, vec3 eye) {
	float mean_height = max((p.y + eye.y) * 0.5, 0.0);
	float thickness = exp(-mean_height / VFX_FOG_HEIGHT);
	return 1.0 - exp(-max(length(p - eye) - VFX_FOG_START, 0.0) * thickness / VFX_FOG_LENGTH);
}

// Ordered-dither threshold (0..1): screen-door transparency without sorting. `frag` is in
// chunky cells (see vfx_cell), not the view's own pixels, so the pattern stays visible.
float vfx_bayer(vec2 frag) {
	int x = int(mod(frag.x, 4.0));
	int y = int(mod(frag.y, 4.0));
	mat4 b = mat4(vec4(0.0, 8.0, 2.0, 10.0), vec4(12.0, 4.0, 14.0, 6.0),
		vec4(3.0, 11.0, 1.0, 9.0), vec4(15.0, 7.0, 13.0, 5.0));
	return (b[x][y] + 0.5) / 16.0;
}

float vfx_hash(float n) {
	return fract(sin(n * 12.9898 + 4.1) * 43758.5453);
}

// FRAGCOORD on the 240-row chunky grid that post.gdshader's rain and dither use.
// Clean picture: the view's own pixels, so screen-door patterns are as fine as they can be.
vec2 vfx_cell(vec2 frag, vec2 viewport) {
	return VFX_RETRO ? floor(frag * 240.0 / viewport.y) : floor(frag);
}
