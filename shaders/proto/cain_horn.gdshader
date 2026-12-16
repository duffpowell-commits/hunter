// Cain's horns (HUNTER-RIG-001 prototype): dark ridged horn, gold-tipped, house toon light.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/proto/cain_noise.gdshaderinc"
#include "res://shaders/proto/cain_horn.gdshaderinc"

uniform vec4 base_col : source_color = vec4(0.26, 0.17, 0.14, 1.0);
uniform vec4 gold : source_color = vec4(0.86, 0.64, 0.26, 1.0);
uniform float gilt = 0.0;   // gold filament ridges (true demon)
varying float tt;

void vertex() {
	tt = UV.y;
	horn_bend(VERTEX, NORMAL, UV.y);
}

void fragment() {
	float ring = smoothstep(0.82, 0.95, abs(sin(tt * 70.0)));
	vec3 c = mix(base_col.rgb, base_col.rgb * 1.8, ring * 0.5);
	c = mix(c, gold.rgb * 0.7, smoothstep(0.8, 1.0, tt) * 0.6);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = gold.rgb * ring * gilt * 0.5;
}

void light() {
	DIFFUSE_LIGHT += cn_toon(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, 3.0, 0.35);
}
