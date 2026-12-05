// Shared cheap noise for the Cain forms prototype (HUNTER-RIG-001). No textures: phone-friendly.
float cn_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float cn_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(cn_hash(i), cn_hash(i + vec3(1, 0, 0)), f.x),
			mix(cn_hash(i + vec3(0, 1, 0)), cn_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(cn_hash(i + vec3(0, 0, 1)), cn_hash(i + vec3(1, 0, 1)), f.x),
			mix(cn_hash(i + vec3(0, 1, 1)), cn_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Cellular edges: x = distance to the nearest cell border (small = on a crack), y = that cell's hash.
vec2 cn_cells(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 o = vec3(cn_hash(i + g), cn_hash(i + g + 11.3), cn_hash(i + g + 27.1));
				float d = length(g + o - f);
				if (d < d1) {
					d2 = d1;
					d1 = d;
					id = cn_hash(i + g + 5.7);
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
	}
	return vec2(d2 - d1, id);
}

// The house toon light (shaders/toon.gdshader): hard bands, shadows never below shade_floor.
vec3 cn_toon(vec3 n, vec3 l, float att, vec3 lc, float bands, float shade_floor) {
	float ndl = clamp(dot(n, l), 0.0, 1.0) * att;
	float stepped = floor(ndl * bands) / (bands - 1.0);
	return lc / PI * mix(shade_floor, 1.0, clamp(stepped, 0.0, 1.0));
}
