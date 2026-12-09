// Ink outline for the bent horns: same bend as cain_horn.gdshader, then the house inverted hull
// (shaders/outline.gdshader) in clip space, so the line stays 3 px at any distance.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;
#include "res://shaders/proto/cain_horn.gdshaderinc"

uniform vec4 color : source_color = vec4(0.04, 0.03, 0.05, 1.0);
uniform float width_px = 3.0;

void vertex() {
	horn_bend(VERTEX, NORMAL, UV.y);
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n_view = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 n_clip = (PROJECTION_MATRIX * vec4(n_view, 0.0)).xy;
	if (length(n_clip) > 0.0001) {
		clip.xy += normalize(n_clip) * width_px * 2.0 / VIEWPORT_SIZE * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = color.rgb;
}
