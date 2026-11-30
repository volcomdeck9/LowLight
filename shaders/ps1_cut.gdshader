// ps1.gdshader for cut-outs (world.gd `mat(..., alpha_cut)`): texels with alpha under `alpha_cut` are discarded and
// alpha does not mean self-lit. A separate variant so the discard does not cost the rest of the city early depth.
shader_type spatial;
render_mode unshaded, cull_back;
#define PS1_CUT
#include "res://shaders/ps1_body.gdshaderinc"
