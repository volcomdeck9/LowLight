// The surface shader (the file keeps its old name). Since 29 Nov 2026 the picture is clean: smooth filtered
// textures, steady vertices, perspective-correct mapping. The old PS1 treatment is still here behind `retro`:
// - vertex snapping (geometry wobble), only with retro = 1
// - affine texture mapping (texture swim), only with retro = 1
// - per-vertex lighting from a fixed list of neon lights
// - distance smog that fades into the sky's horizon colour
// - texture alpha < 1 marks self-lit pixels (windows, stripes)
// - vertex colours multiply the texture (used for the painted character)
// The grit pass (30 Nov 2026) adds, on LIGHTING HIGH (`gr_quality` 1):
// - per-pixel lighting for the few lights nearest the camera (lighting.gd picks them into the gr_lp* / gr_lc*
//   globals each frame; the vertex loop leaves out the share they take, so nothing is lit twice)
// - a normal map derived from the albedo (normals.gd, `normal_tex`, `normal_strength`) for those lights
// - a shared detail grain (`gr_detail`, `detail`) blended in close up
// and on both settings: wall grime toward the floor and vertical streaks (`grime`, `grime_floor`), wet ground
// with puddles and highlights in the colour of the lights over them.
shader_type spatial;
render_mode unshaded, cull_back;
#include "res://shaders/ps1_body.gdshaderinc"
