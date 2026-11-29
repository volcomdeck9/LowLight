// Full-screen pass on the low-res 3D view: rain streaks, then 15-bit colour
// with ordered dithering.
shader_type canvas_item;

uniform float levels = 31.0;
uniform float dither_strength = 1.0;
// 0 = dry (indoors), 1 = steady rain.
uniform float rain = 0.0;

const mat4 BAYER = mat4(
	vec4(0.0, 8.0, 2.0, 10.0),
	vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0),
	vec4(15.0, 7.0, 13.0, 5.0));

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
	vec4 c = texture(TEXTURE, UV);

	// Rain: each column of pixels carries drops falling at its own speed, slanted a little.
	if (rain > 0.0) {
		float col = px.x + floor(px.y * 0.25);
		float speed = 150.0 + hash(vec2(col, 1.0)) * 110.0;
		float y = px.y - TIME * speed + hash(vec2(col, 2.0)) * 400.0;
		float drop = floor(y / 56.0);
		float along = fract(y / 56.0);
		float on = step(hash(vec2(col, drop)), 0.10 * rain) * step(along, 0.12 + hash(vec2(drop, col)) * 0.1);
		c.rgb += vec3(0.20, 0.24, 0.32) * on * (0.5 + 0.5 * along * 6.0);
	}

	int x = int(mod(px.x, 4.0));
	int y4 = int(mod(px.y, 4.0));
	float d = (BAYER[x][y4] / 16.0 - 0.5) * dither_strength;
	c.rgb = floor(c.rgb * levels + d + 0.5) / levels;
	COLOR = c;
}
