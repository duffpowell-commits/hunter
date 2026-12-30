// A soft ring of light on the floor (UV-centred quad): bright rim, faint middle, slow breathing.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.62, 0.22);
uniform float strength = 0.55;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = exp(-pow((r - 0.86) / 0.07, 2.0)) + 0.22 * smoothstep(1.0, 0.2, r) * smoothstep(0.0, 0.5, r);
	ALBEDO = color * ring * strength * (0.85 + 0.15 * sin(TIME * 2.4));
}
