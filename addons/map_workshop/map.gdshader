shader_type canvas_item;
// Draws smooth borders, terrain relief and the coast from the province number texture.

uniform sampler2D id_tex : filter_nearest, repeat_disable;
// rgb: fill color. a: terrain number + 32 * selected + 64 * fog (0 clear, 1 explored, 2 unknown).
uniform sampler2D color_tex : filter_nearest, repeat_disable;
// rg: state number. ba: country number.
uniform sampler2D group_tex : filter_nearest, repeat_disable;
uniform float relief : hint_range(0.0, 1.0) = 1.0;
// 0: province only, 1: state highlighted, 2: country highlighted.
uniform int border_level = 0;
uniform int hovered = 0;
// 16 neighbor slots per province: the other province of the border with a river (rgb).
uniform sampler2D river_tex : filter_nearest, repeat_disable;
// Theme. The colors come from the map's theme.
uniform float t_saturation = 1.0;
uniform vec3 t_tint = vec3(0.93, 0.85, 0.68);
uniform float t_tint_amount = 0.0;
uniform vec3 t_light = vec3(1.0);
uniform float t_stain = 0.0;
uniform float t_relief = 1.0;
uniform vec3 t_sea = vec3(0.25, 0.44, 0.55);
uniform float t_sea_amount = 0.0;
uniform vec3 t_shore = vec3(0.50, 0.73, 0.76);
uniform float t_shore_amount = 0.6;
uniform vec3 t_hatch = vec3(0.50, 0.42, 0.30);
uniform float t_hatch_amount = 0.0;
uniform vec3 t_border = vec3(0.10, 0.11, 0.13);
uniform vec3 t_river = vec3(0.27, 0.53, 0.72);
uniform vec3 t_unknown = vec3(0.10, 0.11, 0.125);
// Conquest animation: xy starting point, z radius, w province number.
uniform int conquest_count = 0;
uniform vec4 conquest[16];
uniform vec4 conquest_color[16];
uniform bool show_empty = false;
// Terrains. pattern_a: pattern, ground (0 land, 1 sea, 2 lake), relief, size. pattern_b: density, strength, empty, second pattern.
// Patterns 100 and up are the user's drawings: 100 + 2 * picture index + own colors.
uniform vec4 pattern_a[32];
uniform vec4 pattern_b[32];
uniform sampler2DArray pattern_images : source_color, filter_linear_mipmap, repeat_enable;
// Ground pictures. a: index of the first picture, number of pictures, size (map pixels), matching the terrain color. b: brightness, smooth transition, hide seams.
uniform vec4 ground_a[32];
uniform vec4 ground_b[32];
// Height / width ratio of each ground picture.
uniform float ground_aspect[32];
uniform sampler2DArray ground_images : source_color, filter_linear_mipmap, repeat_enable;
// Terrain view: pictures are drawn in their own colors. In other views they stay faded so that the country color is not spoiled.
uniform bool terrain_view = false;

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

int id_at(ivec2 p) {
	p = clamp(p, ivec2(0), textureSize(id_tex, 0) - 1);
	vec3 v = floor(texelFetch(id_tex, p, 0).rgb * 255.0 + 0.5);
	return int(v.r) + int(v.g) * 256 + int(v.b) * 65536;
}

vec4 info_at(int id) {
	return texelFetch(color_tex, ivec2(id % 256, id / 256), 0);
}

int code_of(vec4 info) {
	return int(info.a * 255.0 + 0.5) % 32;
}

bool is_selected(vec4 info) {
	return (int(info.a * 255.0 + 0.5) / 32) % 2 == 1;
}

int fog_of(vec4 info) {
	return (int(info.a * 255.0 + 0.5) / 64) % 4;
}

bool has_river(int id, int other) {
	ivec2 start = ivec2((id % 16) * 16, id / 16);
	for (int i = 0; i < 16; i++) {
		vec3 v = floor(texelFetch(river_tex, start + ivec2(i, 0), 0).rgb * 255.0 + 0.5);
		int found = int(v.r) + int(v.g) * 256 + int(v.b) * 65536;
		if (found == 0) return false;
		if (found == other) return true;
	}
	return false;
}

bool is_water(int code) {
	return pattern_a[code].y > 0.5;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float ridges(vec2 p) {
	float sum = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		sum += amp * (1.0 - abs(2.0 * value_noise(p) - 1.0));
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		amp *= 0.5;
	}
	return sum;
}

// Pattern of the texture. amount: density, power: strength.
vec3 decorate(vec3 color, int motif, vec2 p, float amount, float power, vec2 dx, vec2 dy) {
	if (motif == 1) {
		vec2 c = floor(p / 3.4);
		vec2 jitter = vec2(hash(c), hash(c + 71.3)) - 0.5;
		vec2 d = fract(p / 3.4) - 0.5 - jitter * 0.4;
		float crown = (1.0 - smoothstep(0.24, 0.34, length(d))) * step(hash(c + 17.0), amount);
		float lit = clamp(0.5 - dot(d, vec2(1.0, 1.2)) * 1.6, 0.0, 1.0);
		color *= 1.0 + (mix(0.62, 1.08, lit) - 1.0) * crown * power;
	} else if (motif == 2) {
		float wave = sin(p.y * 1.1 + 2.5 * value_noise(p * 0.12) + p.x * 0.25);
		color *= 1.0 + 0.05 * wave * power * amount;
	} else if (motif == 3) {
		vec2 c = vec2(floor(p.x / 5.0), floor(p.y / 2.4));
		float dash = step(hash(c), amount) * step(abs(fract(p.y / 2.4) - 0.5), 0.17) * step(abs(fract(p.x / 5.0) - 0.5), 0.33);
		color = mix(color, vec3(0.33, 0.47, 0.5), clamp(dash * 0.6 * power, 0.0, 1.0));
	} else if (motif == 4) {
		vec2 c = floor(p / 3.2);
		vec2 d = abs(fract(p / 3.2) - 0.5);
		float block = step(hash(c), amount) * step(max(d.x, d.y), 0.3);
		color *= 1.0 - (0.45 - 0.35 * hash(c + 9.0)) * block * power;
	} else if (motif == 5) {
		float seam = abs(value_noise(p * 0.22) - 0.5) + 0.35 * abs(value_noise(p * 0.55 + 11.0) - 0.5);
		color *= 1.0 - 0.5 * power * (1.0 - smoothstep(0.03 * amount, 0.10 * amount + 0.001, seam));
	} else if (motif == 6) {
		vec2 c = floor(p / 3.0);
		vec2 d = fract(p / 3.0) - 0.5 - (vec2(hash(c + 3.0), hash(c + 41.0)) - 0.5) * 0.5;
		float size = 0.1 + 0.16 * hash(c + 5.0);
		float stone = (1.0 - smoothstep(size - 0.05, size + 0.03, length(d * vec2(1.0, 1.35)))) * step(hash(c), amount);
		float lit = clamp(0.5 - dot(d, vec2(1.4, 1.8)), 0.0, 1.0);
		color = mix(color, vec3(dot(color, vec3(0.34))) * mix(0.55, 1.35, lit), clamp(stone * power, 0.0, 1.0));
	} else if (motif == 7) {
		float band = smoothstep(0.25, 0.4, abs(fract((p.x + p.y) / 6.0) - 0.5));
		color *= 1.0 - 0.28 * power * band * amount;
	} else if (motif == 8) {
		vec2 c = floor(p / 4.6);
		vec2 d = fract(p / 4.6) - 0.5 - (vec2(hash(c + 8.0), hash(c + 29.0)) - 0.5) * 0.35;
		float gem = step(abs(d.x) * 1.9 + abs(d.y), 0.36) * step(hash(c), amount);
		color *= 1.0 + (d.x < 0.0 ? 0.55 : -0.4) * gem * power;
	} else if (motif >= 100) {
		int packed = motif - 100;
		vec4 sample_color = textureGrad(pattern_images, vec3(p / 24.0, float(packed / 2)), dx / 24.0, dy / 24.0);
		// For a drawn pattern, density is how many of the tiles are shown.
		sample_color.a *= step(hash(floor(p / 24.0) + 5.0), amount);
		if (packed % 2 == 1) {
			color = mix(color, sample_color.rgb, clamp(sample_color.a * power, 0.0, 1.0));
		} else {
			// Only its light and dark is used; the color comes from the terrain or the country.
			float tone = dot(sample_color.rgb, vec3(0.3, 0.59, 0.11));
			color *= 1.0 + (0.35 + 1.3 * tone - 1.0) * sample_color.a * power;
		}
	}
	return max(color, vec3(0.0));
}

// A tiled picture. Seams are hidden by blending the start of a tile with the end of the previous one.
vec4 tiled(int layer, vec2 uv, bool seamless, vec2 dx, vec2 dy) {
	uv.y /= ground_aspect[layer];
	dx.y /= ground_aspect[layer];
	dy.y /= ground_aspect[layer];
	if (!seamless) return textureGrad(ground_images, vec3(uv, float(layer)), dx, dy);
	const float seam = 0.16;
	const float span = 1.0 - seam;
	vec2 at = fract(uv / span) * span;
	vec2 old = 1.0 - smoothstep(0.0, seam, at);
	vec4 color = textureGrad(ground_images, vec3(at, float(layer)), dx, dy) * (1.0 - old.x) * (1.0 - old.y);
	if (old.x > 0.0) color += textureGrad(ground_images, vec3(at.x + span, at.y, float(layer)), dx, dy) * old.x * (1.0 - old.y);
	if (old.y > 0.0) color += textureGrad(ground_images, vec3(at.x, at.y + span, float(layer)), dx, dy) * (1.0 - old.x) * old.y;
	if (old.x > 0.0 && old.y > 0.0) color += textureGrad(ground_images, vec3(at + span, float(layer)), dx, dy) * old.x * old.y;
	return color;
}

// Surface of the terrain: flat color, a ground picture over it, patterns over that.
vec3 surface(vec3 color, int code, vec2 p, float detail, bool own, vec2 dx, vec2 dy) {
	vec4 ground = ground_a[code];
	if (ground.y > 0.5) {
		bool seamless = ground_b[code].z > 0.5;
		int layer = int(ground.x + 0.5);
		float mixed = 0.0;
		if (ground.y > 1.5) {
			// Several pictures mix in soft patches.
			float n = smoothstep(0.2, 0.8, value_noise(p / ground.z * 0.8 + 31.0)) * ground.y * 0.999;
			layer += int(n);
			mixed = int(n) + 1 < int(ground.y + 0.5) ? smoothstep(0.7, 1.0, fract(n)) : 0.0;
		}
		vec4 image = tiled(layer, p / ground.z, seamless, dx / ground.z, dy / ground.z);
		if (mixed > 0.0) image = mix(image, tiled(layer + 1, p / ground.z, seamless, dx / ground.z, dy / ground.z), mixed);
		image.rgb = min(image.rgb * ground_b[code].x, vec3(1.0));
		vec3 toned = color * (0.35 + 1.3 * dot(image.rgb, vec3(0.3, 0.59, 0.11)));
		vec3 painted = own ? mix(image.rgb, toned, ground.w) : mix(color, toned, 0.5);
		color = mix(color, painted, image.a * min(relief, 1.0));
	}
	if (detail > 0.0) {
		float size = pattern_a[code].w;
		vec4 extra = pattern_b[code];
		vec3 drawn = decorate(color, int(pattern_a[code].x + 0.5), p / size, extra.x, extra.y, dx / size, dy / size);
		drawn = decorate(drawn, int(extra.w + 0.5), p / size + 13.7, extra.x, extra.y, dx / size, dy / size);
		color = mix(color, drawn, detail);
	}
	return color;
}

vec3 apply_theme(vec3 color, bool water, float near, vec2 p) {
	if (water) {
		color = mix(color, t_sea, t_sea_amount);
		color = mix(color, t_shore, near * t_shore_amount);
		float hatch = smoothstep(0.35, 0.75, sin(p.y * 2.2 + value_noise(p * 0.08) * 2.0));
		color = mix(color, t_hatch, hatch * smoothstep(0.02, 0.45, near) * t_hatch_amount);
	} else {
		color = mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), color, t_saturation);
		color = mix(color, t_tint, t_tint_amount) * t_light;
	}
	float stain = 0.92 + 0.16 * value_noise(p * 0.03) * value_noise(p * 0.11 + 7.0) + 0.04 * hash(floor(p * 2.0));
	return color * mix(1.0, stain, t_stain);
}

void fragment() {
	float shade = relief * t_relief;
	float near = 0.0;
	// Sum the 5x5 cells around the pixel with soft weights. The heaviest province wins;
	// the difference between the first two weights gives the distance to the border. This removes the pixel stairs.
	ivec2 base = ivec2(floor(pos));
	int ids[4] = {-1, -1, -1, -1};
	float weights[4] = {0.0, 0.0, 0.0, 0.0};
	float total = 0.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 d = vec2(base + ivec2(x, y)) + 0.5 - pos;
			vec2 k = max(1.0 - d * d / 6.25, 0.0);
			float w = k.x * k.x * k.y * k.y;
			int id = id_at(base + ivec2(x, y));
			total += w;
			for (int i = 0; i < 4; i++) {
				if (ids[i] == id || ids[i] == -1) {
					ids[i] = id;
					weights[i] += w;
					break;
				}
			}
		}
	}
	int first = 0;
	for (int i = 1; i < 4; i++) {
		if (weights[i] > weights[first]) first = i;
	}
	int second = first == 0 ? 1 : 0;
	for (int i = 0; i < 4; i++) {
		if (i != first && weights[i] > weights[second]) second = i;
	}
	int id = ids[first];
	int other = ids[second];
	float px = 1.0 / max(length(dFdx(pos)), 0.0001); // size of one map pixel on screen
	float edge = other < 0 ? 1000.0 : (weights[first] - weights[second]) / total / 0.75;

	vec4 info = info_at(id);
	int code = code_of(info);
	vec3 color = info.rgb;
	for (int i = 0; i < conquest_count; i++) {
		if (int(conquest[i].w + 0.5) != id) continue;
		float ahead = distance(pos, conquest[i].xy) + (value_noise(pos * 0.25) - 0.5) * 8.0 - conquest[i].z;
		color = mix(color, conquest_color[i].rgb, smoothstep(-0.8, 0.8, ahead));
		color = mix(color, vec3(1.0, 0.95, 0.8), (1.0 - smoothstep(0.0, 4.0, abs(ahead))) * 0.6);
	}
	float alpha = 1.0;
	bool water = is_water(code);
	vec2 dx = dFdx(pos);
	vec2 dy = dFdy(pos);
	float detail = smoothstep(0.7, 2.0, px) * shade;

	if (id == 0) {
		vec2 c = floor(pos / 8.0);
		color = mod(c.x + c.y, 2.0) < 1.0 ? vec3(0.20, 0.21, 0.23) : vec3(0.225, 0.235, 0.255);
		alpha = show_empty ? 1.0 : 0.0;
	} else if (water) {
		// Water that gets lighter near the coast.
		for (int i = 0; i < 16; i++) {
			float angle = float(i) * 2.399963;
			vec2 offset = vec2(cos(angle), sin(angle)) * (1.5 + float(i) * 0.75);
			int near_id = id_at(ivec2(floor(pos + offset)));
			if (near_id != 0 && !is_water(code_of(info_at(near_id)))) near += 1.0 / 16.0;
		}
		color *= 1.0 + (value_noise(pos * vec2(0.05, 0.16)) - 0.5) * 0.08 * shade;
		color = surface(color, code, pos, detail, true, dx, dy);
	} else {
		// Smooth transition: the share of the surrounding terrains. Right on the border the two terrains mix half and half.
		int near_ids[3] = {id, 0, 0};
		int near_codes[3] = {code, -1, -1};
		float shares[3] = {1.0, 0.0, 0.0};
		float reach = ground_b[code].y * 16.0;
		if (terrain_view && reach > 0.5) {
			for (int i = 0; i < 32; i++) {
				float angle = float(i) * 2.399963;
				int near_id = id_at(ivec2(floor(pos + vec2(cos(angle), sin(angle)) * reach * sqrt((float(i) + 0.5) / 32.0))));
				if (near_id == 0 || near_id == id) continue;
				int near_code = code_of(info_at(near_id));
				if (near_code == code || is_water(near_code)) continue;
				for (int k = 1; k < 3; k++) {
					if (near_codes[k] == -1 || near_codes[k] == near_code) {
						if (near_codes[k] == -1) near_ids[k] = near_id;
						near_codes[k] = near_code;
						shares[k] += 1.0 / 32.0;
						shares[0] -= 1.0 / 32.0;
						break;
					}
				}
			}
		}
		float rough = 0.0;
		for (int i = 0; i < 4; i++) {
			if (ids[i] > 0) {
				vec4 pattern = pattern_a[code_of(info_at(ids[i]))];
				if (pattern.y < 0.5) rough += pattern.z * weights[i] / total;
			}
		}
		vec3 blended = surface(color, code, pos, detail, terrain_view, dx, dy) * shares[0];
		for (int k = 1; k < 3; k++) {
			if (shares[k] <= 0.0) continue;
			blended += surface(info_at(near_ids[k]).rgb, near_codes[k], pos, detail, terrain_view, dx, dy) * shares[k];
			rough = mix(rough, pattern_a[near_codes[k]].z, shares[k]);
		}
		color = blended;
		vec2 p = pos * 0.085;
		float h = ridges(p);
		vec2 slope = vec2(ridges(p + vec2(0.05, 0.0)) - h, ridges(p + vec2(0.0, 0.05)) - h) / 0.05;
		float light = dot(slope, vec2(0.6, 0.8)) * 0.24;
		color *= 1.0 + clamp(light, -0.6, 0.5) * rough * shade;
		float snow = smoothstep(0.80, 0.95, h) * smoothstep(0.75, 1.0, rough);
		color = mix(color, vec3(0.95), snow * 0.55 * shade);
	}
	if (id != 0) color = apply_theme(color, water, near, pos);

	// Borders: province first, state over it, country over that.
	if (other >= 0 && other != id) {
		vec4 mine = floor(texelFetch(group_tex, ivec2(id % 256, id / 256), 0) * 255.0 + 0.5);
		vec4 theirs = floor(texelFetch(group_tex, ivec2(other % 256, other / 256), 0) * 255.0 + 0.5);
		bool other_water = is_water(code_of(info_at(other)));
		bool coast = water != other_water;
		bool state_border = any(notEqual(mine.rg, theirs.rg));
		bool country_border = any(notEqual(mine.ba, theirs.ba));
		float half_width = 0.55;
		float strength = water && other_water ? 0.22 : 0.45;
		if (border_level >= 1 && !water && !other_water) strength = 0.28;
		if (border_level >= 1 && state_border) {
			half_width = 0.9;
			strength = 0.65;
		}
		if (border_level == 2 && country_border) {
			half_width = 1.5;
			strength = 0.9;
			// Strip of the country color that darkens along the border.
			if (!water) color = mix(color, color * color * 0.9, (1.0 - smoothstep(0.0, 2.2, edge)) * 0.6);
		}
		if (coast) {
			half_width = 0.9;
			strength = 0.8;
		}
		vec3 ink = t_border;
		// Province lines must not darken everything on the minimap.
		if (!coast && !(border_level == 2 && country_border)) strength *= clamp(px * 1.4, 0.0, 1.0);
		// The line should get a little thicker when zooming in.
		half_width *= clamp(sqrt(px), 0.8, 2.2);
		float line = 1.0 - smoothstep(half_width - 0.5, half_width + 0.5, edge * px);
		color = mix(color, ink, line * strength);
		if (!water && !other_water && id > 0 && other > 0 && has_river(id, other)) {
			float river_width = 1.0 * clamp(sqrt(px), 0.7, 2.4);
			float river = 1.0 - smoothstep(river_width - 0.5, river_width + 0.5, edge * px);
			vec3 river_color = t_river;
			color = mix(color, river_color, river);
		}
		if (id != 0) alpha = 1.0;
	}
	float mist = 0.0;
	float unknown = 0.0;
	float chosen = 0.0;
	for (int i = 0; i < 4; i++) {
		if (ids[i] <= 0) continue;
		vec4 part = info_at(ids[i]);
		int fog = fog_of(part);
		if (fog == 1) mist += weights[i] / total;
		if (fog == 2) unknown += weights[i] / total;
		if (is_selected(part)) chosen += weights[i] / total;
	}
	if (mist > 0.0) {
		vec3 faded = mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), t_unknown, 0.55);
		color = mix(color, faded, mist);
	}
	if (unknown > 0.0) {
		float cloud = value_noise(pos * 0.05) * 0.6 + value_noise(pos * 0.13 + 3.0) * 0.4;
		vec3 cover = t_unknown * mix(0.85, 1.2, cloud);
		color = mix(color, cover, unknown);
	}
	if (is_selected(info)) color = mix(color, vec3(1.0, 0.93, 0.72), 0.22);
	// Selection frame: where the selected and unselected weights balance out.
	if (chosen > 0.001 && chosen < 0.999) {
		float glow = 1.0 - smoothstep(1.3, 2.3, abs(2.0 * chosen - 1.0) / 0.75 * px);
		color = mix(color, vec3(1.0, 0.85, 0.42), glow);
		alpha = max(alpha, glow);
	}
	if (hovered > 0 && id == hovered) color = mix(color, vec3(1.0), 0.12);
	COLOR = vec4(color, alpha);
}
