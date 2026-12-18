// The sky over the island: a smog-lit night that never gets fully dark.
// Bottom to top: haze the colour of the distance fog, a band of city glow
// (ember on one side of the sky, teal on the other), then the night: stars, the
// galaxy's band, and one big sight that `style` picks. A low cloud deck drifts
// across, lit from underneath, and now and then lightning flickers inside it.
// style 0: the old ringed planet and moon (kept for before/after pictures).
// style 1: aurora curtains over the eastern sea.
// style 2: a nebula and the galaxy's core.
// style 3: the planet's orbital ring arching across the sky.
shader_type sky;

uniform vec3 haze : source_color = vec3(0.11, 0.06, 0.15);   // must equal the world's fog colour
uniform vec3 zenith : source_color = vec3(0.012, 0.012, 0.035);
uniform vec3 glow_warm : source_color = vec3(0.85, 0.30, 0.16);
uniform vec3 glow_cool : source_color = vec3(0.10, 0.42, 0.50);
uniform vec3 cloud_lit : source_color = vec3(0.34, 0.14, 0.34);
uniform vec3 planet_dir = vec3(-0.55, 0.42, -0.72);
uniform vec3 moon_dir = vec3(0.62, 0.62, 0.48);
uniform float cloud_cover = 0.52;
uniform int style = 0;
// Lightning (storm.gd): seconds since the last strike began (large: none) and where in the cloud deck it is.
uniform float bolt_age = 99.0;
uniform vec2 bolt_at = vec2(0.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.0, 5.0);
		a *= 0.5;
	}
	return v;
}

float fbm3(vec3 p, int octaves) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < octaves; i++) {
		v += a * noise3(p);
		p = p * 2.07 + vec3(17.0, 5.0, 11.0);
		a *= 0.5;
	}
	return v;
}

// Fine stars on a grid round the sphere: sharp points of varied size, brightness
// and colour, steadier toward the zenith. `density` is the share of cells lit.
vec3 starfield(vec3 dir, float scale, float density, float size, float time) {
	vec3 p = dir * scale;
	vec3 c = floor(p);
	float h = hash3(c);
	if (h < 1.0 - density) {
		return vec3(0.0);
	}
	vec3 jitter = vec3(hash3(c + 1.7), hash3(c + 4.1), hash3(c + 8.3)) * 0.6 + 0.2;
	float d = length(p - c - jitter) / scale;
	float b = pow(hash3(c + 2.9), 6.0);
	float r = size * (0.6 + 1.6 * b);
	float core = smoothstep(r, r * 0.25, d);
	vec3 tint = mix(vec3(1.0, 0.78, 0.6), vec3(0.65, 0.8, 1.0), hash3(c + 6.6));
	float twinkle = 0.75 + 0.25 * sin(time * (0.7 + hash3(c + 3.3) * 2.0) + h * 60.0);
	return tint * core * (0.35 + 1.4 * b) * twinkle;
}

// The galaxy's band: a great circle of faint light with dark dust lanes in it.
// Returns the light and, in .w, how much of the band is here (for denser stars).
vec4 galaxy(vec3 dir, vec3 pole, float strength) {
	float lat = dot(dir, normalize(pole));
	float band = exp(-lat * lat / 0.022);
	float core = exp(-dot(dir - normalize(vec3(0.75, 0.35, -0.55)), dir - normalize(vec3(0.75, 0.35, -0.55))) * 3.0);
	float cloud = fbm3(dir * 6.0, 5);
	float dust = smoothstep(0.45, 0.75, fbm3(dir * 11.0 + 3.0, 5)) * exp(-lat * lat / 0.004);
	float light = band * (0.35 + 0.9 * cloud) * (1.0 - 0.85 * dust);
	vec3 col = mix(vec3(0.32, 0.36, 0.62), vec3(0.95, 0.72, 0.55), core) * light * (0.7 + 1.6 * core);
	return vec4(col * strength, band);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = max(dir.y, 0.0);

	// Base gradient.
	float side = dir.x * 0.6 + dir.z * 0.4;                     // which way round the horizon
	vec3 glow = mix(glow_cool, glow_warm, smoothstep(-0.5, 0.6, side));
	float band = smoothstep(0.0, 0.07, up) * exp(-up * 7.0);    // strongest just above the haze
	vec3 col = mix(haze, zenith, smoothstep(0.0, 0.55, up));
	col += glow * band * 0.75;
	float night = smoothstep(0.06, 0.4, up);                     // how far the smog lets the night through
	float cover = cloud_cover;

	if (style == 0) {
		// Stars: one per cell of a coarse grid.
		vec2 sp = dir.xz / (up + 0.35) * 46.0;
		vec2 cell = floor(sp);
		float star = step(0.985, hash(cell)) * step(length(fract(sp) - 0.5), 0.22);
		star *= 0.55 + 0.45 * sin(TIME * (1.0 + hash(cell + 3.0) * 3.0) + hash(cell) * 40.0);
		col += vec3(0.8, 0.85, 1.0) * star * smoothstep(0.12, 0.5, up);

		// Ringed planet: a lit crescent, a dark limb and a thin tilted ring.
		vec3 pd = normalize(planet_dir);
		vec3 px = normalize(cross(pd, vec3(0.0, 1.0, 0.0)));
		vec3 py = cross(px, pd);
		vec2 q = vec2(dot(dir, px), dot(dir, py)) / 0.16;
		if (dot(dir, pd) > 0.0) {
			float r = length(q);
			vec2 rq = vec2(q.x * 0.94 + q.y * 0.34, (q.y * 0.94 - q.x * 0.34) * 3.6);
			float rr = length(rq);
			float ring = smoothstep(1.28, 1.36, rr) * smoothstep(1.95, 1.85, rr);
			bool behind = rq.y > 0.0 && r < 1.0;
			if (r < 1.0) {
				float shade = clamp(dot(normalize(vec3(q, sqrt(1.0 - r * r))), normalize(vec3(-0.7, 0.45, 0.45))), 0.0, 1.0);
				float bands = 0.82 + 0.18 * sin(q.y * 11.0 + sin(q.x * 3.0));
				col = mix(vec3(0.03, 0.02, 0.05), vec3(0.86, 0.60, 0.50) * bands, shade);
			}
			if (!behind) {
				col = mix(col, vec3(0.80, 0.66, 0.62), ring * 0.65);
			}
		}
	} else {
		// The night itself: a deeper zenith, the galaxy and a fine starfield.
		vec3 pole = style == 3 ? vec3(0.2, 0.35, 0.9) : vec3(-0.35, 0.45, 0.82);
		vec4 gal = galaxy(dir, pole, style == 2 ? 0.55 : 0.3);
		vec3 stars = starfield(dir, 220.0, 0.05 + 0.22 * gal.w, 0.0015, TIME) + starfield(dir, 90.0, 0.05, 0.0022, TIME) * 1.3;
		col += (gal.rgb + stars) * night;

		if (style == 1) {
			// Aurora: curtains hanging in a sheet high over the eastern sea. Each layer is a
			// slice of the sheet at one height; the folds drift and the rays shimmer slowly.
			vec3 a = vec3(0.0);
			if (dir.y > 0.02) {
				float jit = hash(dir.xz * 1731.0 + dir.y * 97.0);   // hides the steps between slices
				for (int i = 0; i < 28; i++) {
					float h = 1.0 + (float(i) + jit) * 0.09;
					vec2 p = dir.xz / dir.y * h;
					// the curtain's line runs north to south out east, folding as it goes
					float fold = 0.9 * sin(p.y * 0.55 + TIME * 0.025) + 0.55 * sin(p.y * 1.3 - TIME * 0.04 + 1.7)
						+ 1.2 * (fbm(vec2(p.y * 0.35, TIME * 0.01)) - 0.5);
					float x = p.x - 2.4 - fold;
					float sheet = exp(-x * x * 2.5);
					float rays = 0.35 + 0.65 * pow(noise(vec2(p.y * 9.0 + fold * 4.0, TIME * 0.15)), 2.0);
					float lo = float(i) / 28.0;
					vec3 c = mix(vec3(0.15, 1.0, 0.55), vec3(0.75, 0.25, 0.95), smoothstep(0.25, 0.9, lo));
					c = mix(vec3(0.95, 0.2, 0.45), c, smoothstep(0.0, 0.08, lo));   // a pink hem at the bottom
					a += c * sheet * rays * (1.0 - lo) * exp(-length(p) * 0.06);
				}
			}
			col += a * 0.11 * smoothstep(0.02, 0.16, up);
			cover = cloud_cover - 0.1;
			// A small pale moon, high in the west.
			float md = dot(dir, normalize(vec3(-0.5, 0.7, 0.3)));
			col = mix(col, vec3(0.82, 0.86, 0.9), smoothstep(0.99988, 0.99992, md));
			col += vec3(0.12, 0.14, 0.18) * pow(max(md, 0.0), 400.0) * 0.6;
		} else if (style == 2) {
			// A nebula round the galaxy's core: teal and magenta gas with a warm heart,
			// dark threads through it, young stars bright inside it.
			vec3 nc = normalize(vec3(0.75, 0.35, -0.55));
			float near = exp(-dot(dir - nc, dir - nc) * 4.5);
			vec3 w = dir * 3.0 + vec3(fbm3(dir * 4.0, 3), fbm3(dir * 4.0 + 5.0, 3), 0.0) * 1.5;
			float gas1 = smoothstep(0.42, 0.8, fbm3(w, 5));
			float gas2 = smoothstep(0.5, 0.85, fbm3(w * 1.7 + 9.0, 5));
			float threads = smoothstep(0.55, 0.7, fbm3(dir * 14.0 + 2.0, 4));
			vec3 neb = vec3(0.1, 0.65, 0.7) * gas1 + vec3(0.85, 0.2, 0.6) * gas2 + vec3(1.0, 0.6, 0.35) * gas1 * gas2 * 1.5;
			neb *= near * (1.0 - 0.75 * threads);
			col += neb * 0.5 * night + starfield(dir, 400.0, 0.3, 0.0011, TIME) * near * night;
			cover = cloud_cover - 0.08;
			// A shooting star now and then.
			float slot = floor(TIME / 5.0);
			float t = fract(TIME / 5.0) * 5.0;
			if (hash(vec2(slot, 9.0)) > 0.4 && t < 0.6) {
				vec3 s0 = normalize(vec3(hash(vec2(slot, 1.0)) - 0.5, 0.55 + 0.4 * hash(vec2(slot, 2.0)), hash(vec2(slot, 3.0)) - 0.5));
				vec3 sv = normalize(cross(s0, vec3(hash(vec2(slot, 4.0)) - 0.5, 1.0, hash(vec2(slot, 5.0)) - 0.5)));
				vec3 head = normalize(s0 + sv * t * 0.35);
				vec3 rel = dir - head;
				float along = dot(rel, -sv);
				float off = length(rel + sv * along);
				float trail = step(0.0, along) * smoothstep(0.12, 0.0, along) * smoothstep(0.0012, 0.0, off);
				col += vec3(0.8, 0.9, 1.0) * trail * smoothstep(0.6, 0.3, t) * night;
			}
		} else if (style == 3) {
			// The orbital ring: a belt of debris and plating round the world's equator, seen
			// from under it as bands arching from the eastern to the western horizon. The
			// planet's shadow cuts across it; the structure along its rim shows as lights.
			vec3 n = normalize(vec3(0.0, 0.5, 0.866));
			float s = dot(dir, n);
			float u = atan(dot(dir, vec3(1.0, 0.0, 0.0)), dot(dir, normalize(cross(vec3(1.0, 0.0, 0.0), n))));
			float r = (s - 0.06) / 0.34;                                  // 0..1 across the belt
			vec3 ringc = vec3(0.0);
			if (r > -0.05 && r < 1.08) {
				float bands = 0.35 + 0.65 * noise(vec2(r * 45.0, 1.0));
				bands *= 0.7 + 0.3 * noise(vec2(r * 220.0, 3.0));
				float gaps = smoothstep(0.02, 0.0, abs(r - 0.36)) + smoothstep(0.035, 0.0, abs(r - 0.71)) * 0.85;
				float edge = smoothstep(-0.05, 0.03, r) * smoothstep(1.08, 0.98, r);
				float dense = mix(0.55, 1.0, smoothstep(0.2, 0.6, r)) * mix(1.0, 0.5, smoothstep(0.75, 1.0, r));
				float lit = smoothstep(-0.35, 0.15, dir.x * 0.8 - dir.z * 0.2 + 0.2);   // the planet's shadow lies to the west
				vec3 tone = mix(vec3(0.75, 0.68, 0.62), vec3(0.85, 0.55, 0.45), r);
				ringc = tone * bands * dense * edge * (1.0 - gaps) * mix(0.05, 0.6, lit);
				// the plated rim: a thin bright line with lit stations along it
				float rim = smoothstep(0.012, 0.0, abs(r - 0.02));
				float beads = step(0.93, hash(vec2(floor(u * 260.0), 2.0))) * smoothstep(0.03, 0.0, abs(r - 0.02));
				ringc += vec3(0.55, 0.85, 1.0) * rim * 0.35 + vec3(1.0, 0.85, 0.55) * beads * 1.2;
			}
			col = col * (1.0 - 0.6 * clamp(length(ringc) * 2.0, 0.0, 1.0)) + ringc * night * 0.9;
			// Ships moving along the ring's rim.
			for (int i = 0; i < 4; i++) {
				float fi = float(i);
				float su = fract(hash(vec2(fi, 7.0)) + TIME * (0.002 + 0.002 * hash(vec2(fi, 8.0)))) * 6.2832 - 3.1416;
				float du = abs(u - su);
				col += vec3(1.0, 0.95, 0.85) * smoothstep(0.004, 0.0, du) * smoothstep(0.02, 0.0, abs(r - 0.05 - 0.05 * fi)) * night;
			}
			cover = cloud_cover - 0.06;
			// A small pale moon.
			float md = dot(dir, normalize(moon_dir));
			col = mix(col, vec3(0.78, 0.84, 0.9), smoothstep(0.99985, 0.9999, md));
			col += vec3(0.10, 0.13, 0.17) * pow(max(md, 0.0), 300.0) * 0.6;
		}
	}

	if (style == 0) {
		// Small pale moon.
		float md = dot(dir, normalize(moon_dir));
		col = mix(col, vec3(0.72, 0.84, 0.92), smoothstep(0.9994, 0.9996, md));
		col += vec3(0.10, 0.14, 0.18) * smoothstep(0.985, 1.0, md) * 0.5;
	}

	// Cloud deck, drifting. Thicker toward the horizon, lit from below by the city.
	vec2 cp = dir.xz / (up + 0.12) * 1.6 + vec2(TIME * 0.006, TIME * 0.0035);
	float cloud = smoothstep(1.0 - cover, 1.0 - cover + 0.32, fbm(cp));
	float under = fbm(cp * 2.3 + 9.0);
	vec3 cc = mix(vec3(0.03, 0.025, 0.06), mix(cloud_lit, glow * 0.6, exp(-up * 3.5)), under * (0.35 + 0.65 * exp(-up * 2.2)));
	// Lightning: a brief double flicker in one patch of cloud. storm.gd decides when and where (a few times a
	// minute), so its thunder can follow.
	float strike = step(bolt_age, 0.07) + step(0.16, bolt_age) * step(bolt_age, 0.22);
	vec2 where = bolt_at;
	cc += vec3(0.65, 0.7, 1.0) * strike * exp(-length(cp - vec2(TIME * 0.006, TIME * 0.0035) - where) * 0.9) * (0.4 + under);
	col = mix(col, cc, cloud * smoothstep(0.02, 0.16, up) * 0.92);

	// Everything sinks into the haze at the horizon; below it there is only haze.
	col = mix(haze, col, smoothstep(0.0, 0.05, dir.y));

	// The mainland: a far megacity across the water, a jagged strip of towers
	// standing in the haze with a scatter of lit floors. Thickest to the east.
	float az = atan(dir.z, dir.x);
	float presence = max(1.0 - smoothstep(0.7, 1.5, abs(az)), smoothstep(0.45, 0.7, noise(vec2(az * 1.7, 11.0))));
	// The real mainland (mainland.gd) stands in front of this painted one; climbing, the painted one would float
	// over the haze past the far plane, so it fades out with height.
	presence *= 1.0 - smoothstep(120.0, 320.0, POSITION.y);
	float tower = floor(az * 160.0);
	float block = floor(az * 44.0);
	float rise = 0.008 + 0.030 * pow(hash(vec2(tower, 7.0)), 4.0) + 0.016 * hash(vec2(block, 3.0));
	rise *= presence * (0.6 + 0.4 * noise(vec2(az * 5.0, 2.0)));
	if (dir.y > 0.0 && dir.y < rise) {
		vec3 far = mix(haze, haze * 0.5 + vec3(0.0, 0.004, 0.012), smoothstep(0.0, 0.012, dir.y));
		float lit = step(0.80, hash(vec2(floor(az * 480.0), floor(dir.y * 1100.0))));
		vec3 window = mix(vec3(1.0, 0.75, 0.42), vec3(0.45, 0.85, 1.0), step(0.7, hash(vec2(tower, 5.0))));
		far += window * lit * 0.42 * smoothstep(0.002, 0.01, dir.y);
		// A red marker on the tallest ones.
		far += vec3(0.9, 0.1, 0.08) * step(rise - 0.0016, dir.y) * step(0.036, rise);
		col = far;
	}
	COLOR = col;
}
