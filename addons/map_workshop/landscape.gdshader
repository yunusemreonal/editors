shader_type canvas_item;
// Landscape in the info box: sky, distant mountain ranges and near hills in the terrain's own color.

uniform vec3 ground : source_color = vec3(0.6, 0.7, 0.4);
uniform float relief = 0.1;
uniform bool water = false;
uniform float trees = 0.0;
uniform float houses = 0.0;
uniform float seed = 0.0;
// Width / height
uniform float aspect = 2.4;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += noise(p) * size;
		p = p * 2.03 + 17.1;
		size *= 0.5;
	}
	return sum;
}

// Mountain line with sharp ridges.
float peaks(float x) {
	float sum = 0.0;
	float size = 0.55;
	for (int i = 0; i < 5; i++) {
		sum += (1.0 - abs(noise(vec2(x, 3.7)) * 2.0 - 1.0)) * size;
		x = x * 2.1 + 5.3;
		size *= 0.46;
	}
	return sum;
}

void fragment() {
	vec2 p = vec2(UV.x * aspect, 1.0 - UV.y);
	float shift = seed * 13.7;
	float horizon = 0.46;
	vec3 sky = mix(vec3(0.80, 0.86, 0.88), vec3(0.36, 0.56, 0.76), smoothstep(horizon, 1.0, p.y));
	float cloud = fbm(vec2(p.x * 1.5 + shift, p.y * 4.2 + shift));
	float puff = smoothstep(0.46, 0.72, cloud);
	sky = mix(sky, mix(vec3(0.74, 0.77, 0.80), vec3(1.0, 0.98, 0.94), smoothstep(0.5, 0.8, cloud)), puff * 0.85);
	sky += vec3(0.12, 0.08, 0.02) * (1.0 - smoothstep(0.0, 0.35, abs(p.y - horizon)));
	vec3 color = sky;
	vec3 haze = vec3(0.68, 0.76, 0.82);

	// Distant mountains
	float far = horizon + 0.02 + (water ? 0.03 : 0.05 + 0.40 * relief) * peaks(p.x * 1.1 + shift);
	if (p.y < far) {
		float light = fbm(vec2(p.x * 9.0 + p.y * 7.0, p.y * 16.0) + shift);
		vec3 rock = mix(mix(ground, vec3(0.45, 0.48, 0.55), 0.55), haze, 0.5) * (0.78 + 0.45 * light);
		float snow = smoothstep(0.62, 0.74, p.y + light * 0.08) * smoothstep(0.35, 0.8, relief);
		color = mix(rock, vec3(0.95), snow);
	}
	if (water) {
		if (p.y < horizon) {
			float depth = (horizon - p.y) / horizon;
			float wave = noise(vec2(p.x * mix(60.0, 9.0, depth), pow(depth, 0.55) * 46.0) + shift);
			color = mix(mix(haze, ground, 0.55), ground * 0.62, sqrt(depth));
			color += smoothstep(0.62, 0.95, wave) * mix(0.10, 0.20, depth);
			color -= (1.0 - smoothstep(0.1, 0.4, wave)) * 0.05;
		}
	} else {
		// Overlapping hills; the color gets darker as they come closer.
		for (int i = 0; i < 4; i++) {
			float near = float(i) / 3.0;
			float top = mix(horizon + 0.03, 0.13, near) + (0.05 + 0.16 * relief) * (noise(vec2(p.x * mix(2.2, 1.0, near) + shift + float(i) * 7.3, float(i))) - 0.25);
			float wood = trees * smoothstep(0.35, 0.6, noise(vec2(p.x * 2.0 + float(i) * 3.1, shift)) + 0.25 * trees);
			float crown = noise(vec2(p.x * mix(70.0, 26.0, near), float(i) + shift));
			float edge = top + wood * crown * mix(0.025, 0.10, near);
			// Settlement: roofs on the hill near the horizon.
			float town = 0.0;
			if (i == 1 && houses > 0.0) {
				float cell = floor(p.x * 24.0);
				town = houses * step(0.35, hash(vec2(cell, shift))) * (0.03 + 0.07 * hash(vec2(cell, shift + 2.0)));
				if (p.y > top && p.y < top + town) {
					color = mix(vec3(0.82, 0.74, 0.62), vec3(0.62, 0.34, 0.26), step(top + town - 0.018, p.y)) * (0.75 + 0.35 * step(0.5, fract(p.x * 24.0)));
				}
			}
			if (p.y < edge) {
				float field = fbm(vec2(p.x * mix(5.0, 2.4, near), (top - p.y) * mix(26.0, 10.0, near)) + float(i) * 9.0 + shift);
				vec3 soil = ground * mix(vec3(1.10, 1.06, 0.92), vec3(0.72, 0.80, 0.66), smoothstep(0.35, 0.65, field));
				soil *= mix(1.05, 0.72, near) * (0.86 + 0.30 * smoothstep(0.0, 0.10, p.y - top + 0.10));
				float leaf = noise(vec2(p.x * mix(90.0, 34.0, near), p.y * mix(90.0, 34.0, near)));
				float canopy = wood * smoothstep(top - mix(0.03, 0.12, near) * (0.5 + crown), top, p.y);
				soil = mix(soil, ground * vec3(0.42, 0.52, 0.38) * (0.6 + 0.8 * leaf), canopy);
				soil += 0.05 * (hash(floor(p * 260.0)) - 0.5);
				color = mix(soil, haze, (1.0 - near) * 0.32);
			}
		}
	}
	// Edges slightly dark
	vec2 c = UV - 0.5;
	color *= 1.0 - 0.55 * dot(c, c);
	COLOR = vec4(color, 1.0);
}
