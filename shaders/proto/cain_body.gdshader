// Cain's body (HUNTER-RIG-001 prototype): the shared mannequin, recoloured by baked vertex colours
// (jacket, tee, jeans, sneakers, skin, hair), then rewoven by uniforms as he changes:
//   crack: gold lines open across skin (face, neck, hands) -> everywhere as bark takes over
//   bark:  the outfit dissolves into dark thorned bark strands with gold filament edges
// Same light model as shaders/toon.gdshader; pair with shaders/outline.gdshader as next_pass.
// CUSTOM0 = bind-pose position (xyz) + outfit zone (w), baked by scripts/proto/cain_rig.gd.
shader_type spatial;
#include "res://shaders/proto/cain_noise.gdshaderinc"

uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float bark : hint_range(0.0, 1.0) = 0.0;
uniform float hair : hint_range(0.0, 1.0) = 1.0;
uniform float bands = 3.0;
uniform float shade_floor = 0.35;
uniform vec4 rim_color : source_color = vec4(1.0, 0.62, 0.22, 1.0);
uniform float rim_strength = 0.0;
uniform float rim_width = 0.3;
uniform float flash = 0.0;
uniform float eye_glow = 0.4;          // modelled amber eyes (zone 9) glow brighter as he turns
uniform vec4 gold : source_color = vec4(0.86, 0.64, 0.26, 1.0);
uniform vec4 bark_dark : source_color = vec4(0.13, 0.09, 0.11, 1.0);
uniform vec4 bark_light : source_color = vec4(0.27, 0.19, 0.23, 1.0);   // v5: darker, quieter bark

varying vec4 bind;

void vertex() {
	bind = CUSTOM0;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float zone = bind.w;
	vec3 p = bind.xyz;
	// Hair recedes into the scalp as the bark comes (zone 1 = hair).
	if (zone > 0.5 && zone < 1.5) {
		base = mix(vec3(0.16, 0.12, 0.10), base, hair);
	}
	vec3 emit = vec3(0.0);
	if (zone > 8.5 && zone < 9.5) {
		emit += base * eye_glow;                            // amber eyes
	}
	if (bark > 0.001) {
		float n = cn_noise(p * 7.0) * 0.7 + cn_noise(p * 19.0) * 0.3;
		float reveal = bark * 1.3 - 0.15;
		// Twisted strands: stripes wound around each limb, warped so they braid.
		float u = p.y * 9.0 + atan(p.x, p.z + 0.001) * 1.2 + sin(p.y * 14.0 + p.x * 21.0) * 0.9
			+ cn_noise(p * 11.0) * 2.0;
		float s = abs(fract(u) - 0.5) * 2.0;
		vec3 strand = mix(bark_dark.rgb, bark_light.rgb, smoothstep(0.2, 0.9, s));
		float filament = smoothstep(0.95, 0.995, s) * smoothstep(0.2, 0.8, bark);
		strand = mix(strand, gold.rgb, filament * 0.6);
		float inside = step(n, reveal);
		float seam = (1.0 - smoothstep(0.0, 0.05, abs(n - reveal))) * step(0.02, bark) * (1.0 - step(0.98, bark));
		base = mix(base, strand, inside);
		emit += gold.rgb * (filament * inside * 0.12 + seam * 0.5);          // restrained gold (v5)
	}
	if (crack > 0.001) {
		// Skin cracks: fine gold lines. Once the bark has him they thin to filaments between strands.
		vec2 c = cn_cells(p * 22.0);
		float skin = 1.0 - step(0.5, zone);                 // zone 0 = skin
		float reach = max(skin, 0.6 * smoothstep(0.5, 1.0, bark));
		float open = step(c.y, crack * 1.1) * reach;
		float w = mix(0.05, 0.022, bark);
		float line = 1.0 - smoothstep(w * 0.5, w, c.x);
		base = mix(base, gold.rgb * 0.8, line * open);
		emit += gold.rgb * line * open * mix(0.6, 0.25, bark);
	}
	ALBEDO = base;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = emit + rim_color.rgb * rim_strength * step(1.0 - rim_width, fres) + vec3(flash);
}

void light() {
	DIFFUSE_LIGHT += cn_toon(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, bands, shade_floor);
}
