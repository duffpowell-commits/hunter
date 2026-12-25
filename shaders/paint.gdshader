// Hand-painted look (art direction, Dec 21 2026): the paint carries most of the form, light only
// decides lit or not, and shadows go to solid black. No outline. For models with a painted colour
// map, a normal map and a mask map (r = crevices, g = roughness, b = skin and eyes).
// scripts/paint.gd sets it up from a model's own textures.
shader_type spatial;
render_mode ambient_light_disabled;

#include "paint_body.gdshaderinc"
