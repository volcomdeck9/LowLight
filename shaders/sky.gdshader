// The sky over the island: a smog-lit night that never gets fully dark.
// Bottom to top: haze the colour of the distance fog, a band of city glow
// (ember on one side of the sky, teal on the other), then near-black with a
// few stars, a ringed planet and a small moon. A low cloud deck drifts across,
// lit from underneath, and now and then lightning flickers inside it.
shader_type sky;

uniform vec3 haze : source_color = vec3(0.11, 0.06, 0.15);   // must equal the world's fog colour
uniform vec3 zenith : source_color = vec3(0.012, 0.012, 0.035);
uniform vec3 glow_warm : source_color = vec3(0.85, 0.30, 0.16);
uniform vec3 glow_cool : source_color = vec3(0.10, 0.42, 0.50);
uniform vec3 cloud_lit : source_color = vec3(0.34, 0.14, 0.34);
uniform vec3 planet_dir = vec3(-0.55, 0.42, -0.72);
uniform vec3 moon_dir = vec3(0.62, 0.62, 0.48);
uniform float cloud_cover = 0.52;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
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

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = max(dir.y, 0.0);

	// Base gradient.
	float side = dir.x * 0.6 + dir.z * 0.4;                     // which way round the horizon
	vec3 glow = mix(glow_cool, glow_warm, smoothstep(-0.5, 0.6, side));
	float band = smoothstep(0.0, 0.07, up) * exp(-up * 7.0);    // strongest just above the haze
	vec3 col = mix(haze, zenith, smoothstep(0.0, 0.55, up));
	col += glow * band * 0.75;

	// Stars: one per cell of a coarse grid, so they stay as steady chunky points.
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

	// Small pale moon.
	float md = dot(dir, normalize(moon_dir));
	col = mix(col, vec3(0.72, 0.84, 0.92), smoothstep(0.9994, 0.9996, md));
	col += vec3(0.10, 0.14, 0.18) * smoothstep(0.985, 1.0, md) * 0.5;

	// Cloud deck, drifting. Thicker toward the horizon, lit from below by the city.
	vec2 cp = dir.xz / (up + 0.12) * 1.6 + vec2(TIME * 0.006, TIME * 0.0035);
	float cloud = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.32, fbm(cp));
	float under = fbm(cp * 2.3 + 9.0);
	vec3 cc = mix(vec3(0.03, 0.025, 0.06), mix(cloud_lit, glow * 0.6, exp(-up * 3.5)), under * (0.35 + 0.65 * exp(-up * 2.2)));
	// Lightning: a brief double flicker a few times a minute, in one patch of cloud.
	float slot = floor(TIME / 7.0);
	float t = fract(TIME / 7.0) * 7.0;
	float strike = step(0.55, hash(vec2(slot, 4.0))) * (step(t, 0.07) + step(0.16, t) * step(t, 0.22));
	vec2 where = (vec2(hash(vec2(slot, 1.0)), hash(vec2(slot, 2.0))) - 0.5) * 9.0;
	cc += vec3(0.65, 0.7, 1.0) * strike * exp(-length(cp - vec2(TIME * 0.006, TIME * 0.0035) - where) * 0.9) * (0.4 + under);
	col = mix(col, cc, cloud * smoothstep(0.02, 0.16, up) * 0.92);

	// Everything sinks into the haze at the horizon; below it there is only haze.
	col = mix(haze, col, smoothstep(0.0, 0.05, dir.y));

	// The mainland: a far megacity across the water, a jagged strip of towers
	// standing in the haze with a scatter of lit floors. Thickest to the east.
	float az = atan(dir.z, dir.x);
	float presence = max(1.0 - smoothstep(0.7, 1.5, abs(az)), smoothstep(0.45, 0.7, noise(vec2(az * 1.7, 11.0))));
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
