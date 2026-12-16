// Horn bend shared by cain_horn.gdshader and its ink outline (HUNTER-RIG-001 prototype).
// The mesh is a straight ridged tube: UV.y = 0 root .. 1 tip, cross-section in local XZ, radius 1.
// The shader grows it and winds it: tight ram curl (transition) -> long back sweep (true demon).
// scripts/proto/cain_rig.gd horn_point() is the CPU copy of this curve (the clipping check uses it).
uniform float grow : hint_range(0.0, 1.0) = 1.0;     // 0 hidden in the hair .. 1 full
uniform float sweep : hint_range(0.0, 1.0) = 0.0;    // 0 ram curl .. 1 demon back sweep
uniform float scale_len = 1.0;                       // length multiplier (TUNE)
uniform float side = 1.0;                            // +1 his left, -1 his right

const int HORN_STEPS = 10;

float horn_len() { return mix(0.30, 0.62, sweep) * scale_len; }
float horn_turn() { return mix(4.4, 2.5, sweep); }   // radians wound over the full length
float horn_rad() { return mix(0.045, 0.06, sweep); }

// Angle of the tangent at u (0..1 of the full length): winds faster toward the tip (spiral).
float horn_theta(float u) { return horn_turn() * (0.55 * u + 0.45 * u * u); }

void horn_bend(inout vec3 v, inout vec3 n, float t) {
	float u = t * grow;
	float L = horn_len();
	vec3 p = vec3(0.0);
	float du = u / float(HORN_STEPS);
	for (int i = 0; i < HORN_STEPS; i++) {
		float th = horn_theta((float(i) + 0.5) * du);
		p += vec3(side * mix(0.30, 0.18, sweep), cos(th), -sin(th)) * du * L;
	}
	float th = horn_theta(u);
	vec3 nn = vec3(0.0, sin(th), cos(th));
	vec3 bb = vec3(side, 0.0, 0.0);
	float ridge = 1.0 + 0.10 * sin(t * 70.0) * (1.0 - t);
	float r = horn_rad() * mix(1.0, 0.06, t) * ridge * sqrt(grow);
	v = p + (v.x * bb + v.z * nn) * r;
	n = normalize(n.x * bb + n.z * nn);
}
