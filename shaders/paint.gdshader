// Hand-painted look (art direction, Dec 21 2026): the paint carries most of the form, light only
// decides lit or not, and shadows go to solid black. No outline. For models with a painted colour
// map, a normal map and a mask map (r = crevices, g = roughness, b = skin and eyes).
// scripts/paint.gd sets it up from a model's own textures.
shader_type spatial;
render_mode ambient_light_disabled;

uniform sampler2D color_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D mask_tex : filter_linear_mipmap, hint_default_white;
uniform float gain = 1.0;                      // brightens the paint
uniform float normal_strength = 1.0;
uniform float amb = 0.35;                      // light left in the shadows
uniform vec3 amb_up : source_color = vec3(0.20, 0.24, 0.33);
uniform vec3 amb_dn : source_color = vec3(0.05, 0.045, 0.05);
uniform float rim = 0.0;                       // edge light that lifts a person off a dark room
uniform vec3 rim_color : source_color = vec3(0.55, 0.68, 0.95);
uniform float skin_rim = 0.30;
uniform float emit = 0.0;                      // glow of the hottest paint (cracks, candle flames)
uniform float edge0 = 0.02;                    // where light turns to shadow
uniform float edge1 = 0.42;
uniform vec3 blood : source_color = vec3(1.0, 0.58, 0.46);
uniform float flash : hint_range(0.0, 1.0) = 0.0;   // hit flash (Character3D.hit)
uniform float wriggle = 0.0;                   // a crawling body: metres of side to side, none at the head
varying float skin;

void vertex() {
	VERTEX.x += sin(VERTEX.z * 5.0 + TIME * 7.0) * wriggle * (1.0 - smoothstep(0.0, 1.0, VERTEX.y * 0.8));
}

void fragment() {
	vec3 c = texture(color_tex, UV).rgb * gain;
	vec3 o = texture(mask_tex, UV).rgb;
	skin = smoothstep(0.62, 0.9, o.b);
	float eye = smoothstep(0.3, 0.45, o.b) * (1.0 - smoothstep(0.55, 0.7, o.b));
	NORMAL_MAP = texture(normal_tex, UV).xyz;
	NORMAL_MAP_DEPTH = mix(normal_strength, normal_strength * 0.35, skin);
	ALBEDO = c;
	ROUGHNESS = o.g;
	SPECULAR = 0.3;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 e = c * mix(amb_dn, amb_up, n.y * 0.5 + 0.5) * amb * mix(0.4, 1.0, o.r);
	e += c * eye * mix(0.16, 0.75, smoothstep(0.80, 0.97, min(c.r, c.b)));
	e += rim_color * rim * mix(1.0, skin_rim, skin) * pow(1.0 - nv, 2.6) * (0.2 + c * 1.6) * smoothstep(-0.35, 0.5, n.y) * o.r;
	e += c * c * emit * smoothstep(0.62, 0.92, c.r);
	EMISSION = mix(e, vec3(1.0), flash * 0.55);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float hard = smoothstep(edge0, edge1, nl) * (0.62 + 0.38 * clamp(nl, 0.0, 1.0));
	float d = mix(hard, pow(clamp((nl + 0.42) / 1.42, 0.0, 1.0), 1.55), skin * 0.92);
	vec3 h = normalize(LIGHT + VIEW);
	float sp = pow(max(dot(NORMAL, h), 0.0), mix(90.0, 9.0, ROUGHNESS)) * pow(clamp(1.05 - ROUGHNESS, 0.0, 1.0), 1.7) * 1.1 * step(0.0, nl);
	vec3 warm = mix(vec3(1.0), mix(blood, vec3(1.0), smoothstep(0.0, 0.55, d)), skin * 0.75);
	DIFFUSE_LIGHT += d * warm * ATTENUATION * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += sp * mix(vec3(1.0), ALBEDO * 4.0, 0.6) * ATTENUATION * LIGHT_COLOR / PI;
}
