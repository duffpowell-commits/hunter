// Gold halo arcs / concentric "biblical" rings (HUNTER-RIG-001 prototype). Unshaded, thin, partial:
// `arc` is how much of the circle shows (grows with the form), `spin` turns it.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 gold : source_color = vec4(0.92, 0.70, 0.30, 1.0);
uniform float arc : hint_range(0.0, 1.0) = 1.0;
uniform float offset = 0.0;
uniform float glow = 1.0;

void fragment() {
	// TorusMesh UV.x runs around the ring.
	float a = fract(UV.x + offset);
	if (a > arc) {
		discard;
	}
	float tick = step(0.94, fract(UV.x * 24.0));
	ALBEDO = gold.rgb * (0.9 + 0.3 * tick) * glow;
}
