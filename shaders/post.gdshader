// Full-screen pass on the 3D view: rain streaks, then 15-bit colour with ordered
// dithering. Rain, dither and scanlines sit on `grid`, a coarser grid than the view's
// own pixels, so they stay chunky whatever resolution the view is drawn at. Screen touches from vfx.gd (colour fringe, lightning
// glow, vignette, scanlines) each have a strength uniform; 0 switches one off,
// and all are off unless vfx.gd sets them.
shader_type canvas_item;

uniform float levels = 31.0;
// The chunky grid, in cells across and down the frame.
uniform vec2 grid = vec2(320.0, 240.0);
uniform float dither_strength = 1.0;
// 1 = the old chunky picture (15-bit colour, dither, blocky rain). 0 = clean: full colour, fine rain.
uniform float retro = 0.0;
// 0 = dry (indoors), 1 = steady rain.
uniform float rain = 0.0;
// Red and blue drift apart toward the screen edges, by this many grid cells at the corners
// (growing with the square of the distance from the middle, so the middle stays sharp).
uniform float fringe = 0.0;
// How much the sky's lightning lights the upper half of the frame.
uniform float flash = 0.0;
// Darkening of the corners.
uniform float vignette = 0.0;
// Darkening of the last quarter of every grid row: a CRT's gaps between lines.
uniform float scanlines = 0.0;
// The colour grade (grit pass, 30 Nov 2026): 1 = on, 0 = the raw view (LOWLIGHT_GRADE=off, for comparisons).
uniform float grade = 1.0;
// Lift of the deep shadows (dark places stay readable) and the matching pull on the mids, so the mean does not rise.
uniform float grade_lift = 0.10;
uniform float grade_pull = 0.45;
// Saturation kept on dull surfaces (1 = all); bright, saturated light (neon) keeps nearly all of its own.
uniform float grade_sat = 0.72;
uniform vec3 grade_shadow = vec3(-0.012, 0.0025, 0.011);   // teal pushed into the shadows (adds no luminance)
uniform vec3 grade_high = vec3(0.03, -0.003, -0.06);   // sodium warmth in the highlights (adds no luminance)

const mat4 BAYER = mat4(
	vec4(0.0, 8.0, 2.0, 10.0),
	vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0),
	vec4(15.0, 7.0, 13.0, 5.0));

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Gentle filmic grade on display values (0..1): saturation compressed on surfaces, teal shadows, warm highlights,
// a toe that lifts the deep shadows paid for by slightly lower mids, and a soft shoulder so nothing clips hard.
vec3 grade_colour(vec3 c) {
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float peak = max(c.r, max(c.g, c.b));
	float chroma = peak - min(c.r, min(c.g, c.b));
	float keep = mix(grade_sat, 1.0, smoothstep(0.3, 0.75, peak) * smoothstep(0.15, 0.5, chroma));
	c = vec3(l) + (c - vec3(l)) * keep;
	// Tone: per channel, so hue holds.
	vec3 x = clamp(c, 0.0, 4.0);
	vec3 one = vec3(1.0) - min(x, vec3(1.0));
	x = x + grade_lift * x * one * one * one - grade_pull * x * x * one;
	// Shoulder above 0.8.
	vec3 over = max(x - vec3(0.8), vec3(0.0));
	x = min(x, vec3(0.8)) + 0.2 * (vec3(1.0) - exp(-over * 5.0));
	// Split tone by luminance.
	float l2 = dot(x, vec3(0.2126, 0.7152, 0.0722));
	x += grade_shadow * (1.0 - smoothstep(0.0, 0.35, l2)) * smoothstep(0.0, 0.04, l2);
	x += grade_high * smoothstep(0.45, 0.95, l2);
	return max(x, vec3(0.0));
}

// The sky's lightning clock (sky.gdshader: same hash, slot length and odds; keep them in
// step). Returns a single soft pulse at the start of a slot with a strike, so the frame
// brightens once, gently, while the cloud flickers.
float lightning(float time) {
	float slot = floor(time / 7.0);
	float t = fract(time / 7.0) * 7.0;
	float strike = step(0.55, fract(sin(dot(vec2(slot, 4.0), vec2(127.1, 311.7))) * 43758.5453));
	return strike * exp(-t * 9.0);
}

void fragment() {
	vec2 px = floor(UV * grid);
	vec4 c = texture(TEXTURE, UV);
	vec2 centred = UV - 0.5;
	if (fringe > 0.0) {
		vec2 shift = centred * dot(centred, centred) * 4.0 * fringe / grid * (retro > 0.5 ? 1.0 : 0.35);
		c.r = texture(TEXTURE, UV + shift).r;
		c.b = texture(TEXTURE, UV - shift).b;
	}

	if (grade > 0.0) {
		c.rgb = mix(c.rgb, grade_colour(c.rgb), grade);
	}

	// Rain: each column of pixels carries drops falling at its own speed, slanted a little.
	if (rain > 0.0) {
		// Clean: thin streaks on a grid three times finer, fewer lit per column so the frame holds as much rain.
		float fine = retro > 0.5 ? 1.0 : 3.0;
		vec2 rp = floor(UV * grid * fine);
		float col = rp.x + floor(rp.y * 0.25);
		float speed = (150.0 + hash(vec2(col, 1.0)) * 110.0) * fine;
		float y = rp.y - TIME * speed + hash(vec2(col, 2.0)) * 400.0 * fine;
		float drop = floor(y / (56.0 * fine));
		float along = fract(y / (56.0 * fine));
		float on = step(hash(vec2(col, drop)), 0.10 * rain / sqrt(fine)) * step(along, 0.12 + hash(vec2(drop, col)) * 0.1);
		c.rgb += vec3(0.20, 0.24, 0.32) * on * (0.5 + 0.5 * along * 6.0) * (retro > 0.5 ? 1.0 : 0.7);
	}

	if (flash > 0.0) {
		// Indoors the flash comes in through the glass, weaker.
		c.rgb += vec3(0.55, 0.6, 0.85) * flash * lightning(TIME) * smoothstep(0.6, 0.0, UV.y) * (0.4 + 0.6 * rain);
	}
	c.rgb *= 1.0 - vignette * dot(centred, centred) * 2.0;

	int x = int(mod(px.x, 4.0));
	int y4 = int(mod(px.y, 4.0));
	float d = (BAYER[x][y4] / 16.0 - 0.5) * dither_strength;
	if (retro > 0.5) {
		c.rgb = floor(c.rgb * levels + d + 0.5) / levels;
		// Applied after the colour depth, at window resolution: one dark band per grid row.
		float row = fract(UV.y * grid.y);
		c.rgb *= 1.0 - scanlines * step(0.75, row);
	}
	COLOR = c;
}
