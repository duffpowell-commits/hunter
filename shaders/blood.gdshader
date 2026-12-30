// Blood, two ways. On the floor (`floor_` on): a splat or a pool on a UV-centred quad, ragged at the edge, filling out as
// `grown` goes 0 to 1. On a body (off): a stain laid over whatever he wears, round the line from `at` to `to` (world) and
// gone by `reach`, with a wound at `hole` (hole_size 0 = none) and `specks` thrown over the rest of him. The ragged edge
// goes by his own texture, so it moves with him.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled, cull_back, specular_schlick_ggx;
uniform bool floor_ = false;
uniform float grown : hint_range(0.0, 1.0) = 1.0;
uniform vec3 at = vec3(0.0);
uniform vec3 to = vec3(0.0);
uniform float reach = 0.4;
uniform vec3 hole = vec3(0.0);
uniform float hole_size = 0.0;
uniform float specks = 0.0;
uniform float seed = 0.0;
uniform vec3 fresh : source_color = vec3(0.27, 0.007, 0.009);
uniform vec3 dark : source_color = vec3(0.075, 0.003, 0.004);
varying vec3 world;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n;
	float a;
	if (floor_) {
		vec2 p = UV - 0.5;
		float r = length(p) * 2.0;
		n = noise(UV * 4.0) * 0.65 + noise(UV * 11.0) * 0.35;
		float edge = grown * (0.30 + 0.85 * n);
		a = smoothstep(edge, edge - 0.07, r);
		float drops = step(0.80, noise(UV * 17.0 + 9.0)) * step(r, 0.96) * step(0.55, grown);
		a = max(a, drops * smoothstep(1.0, 0.6, r));
	} else {
		vec3 line = to - at;
		float u = clamp(dot(world - at, line) / max(dot(line, line), 0.0001), 0.0, 1.0);
		float d = distance(world, at + line * u) / (reach * (1.0 - 0.45 * u));
		n = noise(UV * 24.0) * 0.55 + noise(UV * 66.0) * 0.45;
		a = smoothstep(0.0, 0.10, grown * (1.2 - d) - n * 0.95);
		a = max(a, smoothstep(1.0 - specks, 1.03 - specks, noise(UV * 95.0 + 4.0)) * step(0.001, specks) * grown);
		if (hole_size > 0.0) {
			float g = distance(world, hole) / hole_size * (0.8 + 0.5 * n);
			a = max(a, smoothstep(1.7, 1.3, g));
			n = max(n, smoothstep(1.05, 0.85, g) * 2.0);
		}
	}
	ALBEDO = mix(fresh, dark, smoothstep(0.25, 0.9, n)) * (n > 1.0 ? 0.25 : 1.0);
	ROUGHNESS = floor_ ? 0.55 : 0.36;
	SPECULAR = floor_ ? 0.12 : 0.4;
	ALPHA = clamp(a, 0.0, 1.0) * 0.96;
}
