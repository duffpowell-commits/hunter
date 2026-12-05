// One leaf-shaped strip, many jobs (HUNTER-RIG-001 prototype): MultiMesh instances on Cain's bones.
//   kind 0 feather (v5 refinement): soft dark vane with barbs, ink edge, thin gold shaft (demon mantle,
//          crown, the break's mass). Organic, matte: no metal sheen, no spikes.
//   kind 1 eye:  amber iris, slit pupil, ink lids that open with the form
//   kind 2 maw:  toothed mouth (the transition grin, the demon face, the break's extra maws)
//   kind 3 hair: dark wavy hair lock (the mannequin fallback only; the v5 mesh has modelled hair)
//   kind 4 bark strand: a narrow fibrous twisted strand (wraps limbs, talons, roots, between feathers)
// INSTANCE_CUSTOM: r = form it starts growing at, g = kind + sway phase * 0.5 (phase 0..1),
//                  b = curl (radians along its length), a = form it sinks at (0 = never).
// (Compatibility has no INSTANCE_COLOR, so everything rides in the custom data.)
// Mesh: strip along +Y (UV.y 0 root .. 1 tip), width along X (UV.x 0..1), built in cain_rig.gd.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/proto/cain_noise.gdshaderinc"

uniform float form = 0.0;           // Cain's form value, 0..3 (cain_forms_rules.gd)
uniform float ramp = 0.4;           // form units an instance takes to grow in fully
uniform float sway_speed = 1.6;
uniform float sway_amt = 0.1;      // radians of sway at the tip (talons and roots stay still)
uniform vec4 gold : source_color = vec4(0.86, 0.64, 0.26, 1.0);
uniform vec4 bark_dark : source_color = vec4(0.13, 0.09, 0.11, 1.0);
uniform vec4 bark_light : source_color = vec4(0.40, 0.28, 0.33, 1.0);
uniform vec4 amber : source_color = vec4(1.0, 0.66, 0.20, 1.0);
uniform vec4 hair_col : source_color = vec4(0.12, 0.085, 0.07, 1.0);
uniform float eye_glow = 0.9;

varying float kind;
varying float grow;
varying vec2 uv;

void vertex() {
	kind = floor(INSTANCE_CUSTOM.g + 0.001);
	float phase = fract(INSTANCE_CUSTOM.g) * 2.0;
	float g = smoothstep(INSTANCE_CUSTOM.r, INSTANCE_CUSTOM.r + ramp, form);
	if (INSTANCE_CUSTOM.a > 0.0) {
		g *= 1.0 - smoothstep(INSTANCE_CUSTOM.a, INSTANCE_CUSTOM.a + ramp, form);
	}
	grow = g;
	uv = UV;
	float t = UV.y;
	// Blades and hair sway; eyes, maws and anything with phase 0 (talons, floor roots) hold still.
	float sways = (kind < 0.5 || kind > 2.5) && phase > 0.001 ? 1.0 : 0.0;   // feathers, hair, bark
	float k = INSTANCE_CUSTOM.b + sin(TIME * sway_speed + phase * 6.283) * sway_amt * sways;
	vec3 v = VERTEX;
	if (abs(k) > 0.01) {
		// Bend the strip along its length into an arc of total angle k (stays the same length).
		float a = k * t;
		float y = sin(a) / k;
		float z = (1.0 - cos(a)) / k;
		v = vec3(v.x, y - v.z * sin(a), z + v.z * cos(a));
		NORMAL = vec3(NORMAL.x, NORMAL.y * cos(a) - NORMAL.z * sin(a), NORMAL.y * sin(a) + NORMAL.z * cos(a));
	}
	VERTEX = v * g;
}

void fragment() {
	if (grow < 0.01) {
		discard;
	}
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float e = abs(uv.x * 2.0 - 1.0);           // 0 centre line .. 1 edge
	float t = uv.y;
	vec3 c;
	vec3 emit = vec3(0.0);
	if (kind < 0.5) {
		// Feather: a soft vane of angled barbs either side of a thin shaft; ragged, rounded tip;
		// dark plum-black with a faint cooler sheen toward the edge; gold only as a hairline shaft.
		float tipcut = smoothstep(0.82, 1.0, t) * 0.55;
		float rag = 0.12 * cn_noise(vec3(uv.x * 3.0, t * 23.0, 2.0));
		if (e > 1.0 - tipcut - rag) {
			discard;
		}
		float barb = fract(e * 2.2 - t * 9.0 + cn_noise(vec3(uv * 5.0, 4.0)) * 0.6);
		float gaps = smoothstep(0.86, 0.95, barb) * smoothstep(0.35, 0.8, e);
		if (gaps > 0.5 && t > 0.2) {
			discard;                                    // split barbs: the feather frays
		}
		c = mix(bark_dark.rgb, bark_light.rgb * vec3(0.85, 0.85, 1.05), smoothstep(0.15, 0.95, e) * 0.7);
		c *= 0.85 + 0.25 * smoothstep(0.3, 0.7, barb);
		float shaft = 1.0 - smoothstep(0.02, 0.05, e);
		c = mix(c, gold.rgb * 0.9, shaft * (1.0 - t * 0.6));
		emit = gold.rgb * shaft * 0.18;
		c = mix(c, vec3(0.03, 0.02, 0.03), smoothstep(0.8, 0.92, e + rag));
	} else if (kind > 3.5) {
		// Bark strand: fibrous, twisted ridges along the length, a seam of dim gold deep in one groove.
		float tw = fract(uv.x * 2.0 + t * 6.0 + cn_noise(vec3(uv * 7.0, 8.0)) * 0.5);
		float ridge = smoothstep(0.1, 0.5, tw) * (1.0 - smoothstep(0.6, 0.95, tw));
		c = mix(bark_dark.rgb * 0.8, bark_light.rgb, ridge * 0.75);
		float groove = 1.0 - smoothstep(0.0, 0.05, abs(tw - 0.03));
		c = mix(c, gold.rgb * 0.7, groove * 0.5);
		emit = gold.rgb * groove * 0.1;
		if (e > 1.0 - 0.15 * t) {
			discard;
		}
		c = mix(c, vec3(0.03, 0.02, 0.03), smoothstep(0.75, 0.9, e));
	} else if (kind < 1.5) {
		// Eye: almond lid opening with grow; amber iris, black slit pupil, ink rim.
		vec2 q = vec2(uv.x - 0.5, (t - 0.5) * 2.0);
		float open = grow * 0.5;
		float lid = abs(q.y) * 0.5 - open * (1.0 - e * e);
		c = vec3(0.86, 0.78, 0.6);
		float r = length(vec2(q.x * 2.0, q.y));
		float iris = 1.0 - smoothstep(0.5, 0.55, r);
		c = mix(c, amber.rgb, iris);
		emit = amber.rgb * iris * eye_glow;
		float pupil = 1.0 - smoothstep(0.08, 0.12, abs(q.x * 2.0)) * 1.0;
		pupil *= 1.0 - smoothstep(0.38, 0.42, r);
		c = mix(c, vec3(0.02), pupil);
		emit *= 1.0 - pupil;
		if (lid > 0.0) {
			c = bark_dark.rgb;
			emit = vec3(0.0);
		}
		c = mix(c, vec3(0.03, 0.02, 0.03), smoothstep(0.8, 0.95, e) + step(-0.04, lid) * (1.0 - step(0.0, lid)));
	} else if (kind < 2.5) {
		// Maw: dark throat, two rows of bone teeth along the lips, ink rim.
		float lip = e;
		c = vec3(0.10, 0.02, 0.03);
		float row = fract(t * 11.0);
		float tooth = step(lip, 1.0) * step(0.55 + abs(row - 0.5) * 0.7, lip);
		c = mix(c, vec3(0.88, 0.82, 0.70), tooth);
		emit = vec3(0.25, 0.06, 0.03) * (1.0 - lip) * (1.0 - tooth);
		c = mix(c, vec3(0.03, 0.02, 0.03), smoothstep(0.93, 0.98, lip));
	} else {
		// Hair lock: dark brown, a little lighter at the tip, ink edge.
		c = mix(hair_col.rgb, hair_col.rgb * 1.7, t * 0.6);
		c = mix(c, vec3(0.03, 0.02, 0.03), smoothstep(0.85, 0.95, e));
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = emit;
}

void light() {
	DIFFUSE_LIGHT += cn_toon(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, 3.0, 0.35);
}
