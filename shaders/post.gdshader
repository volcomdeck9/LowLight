// Full-screen pass on the low-res 3D view: 15-bit colour with ordered dithering.
shader_type canvas_item;

uniform float levels = 31.0;
uniform float dither_strength = 1.0;

const mat4 BAYER = mat4(
	vec4(0.0, 8.0, 2.0, 10.0),
	vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0),
	vec4(15.0, 7.0, 13.0, 5.0));

void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
	vec4 c = texture(TEXTURE, UV);
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	float d = (BAYER[x][y] / 16.0 - 0.5) * dither_strength;
	c.rgb = floor(c.rgb * levels + d + 0.5) / levels;
	COLOR = c;
}
