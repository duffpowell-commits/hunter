// The painted look for anything tall enough to stand between the camera and a fight: walls, pillars, hives.
// It opens a soft hole in front of each person in `see` (scripts/painted_room.gd fills it every frame).
// Why (Dec 24 2026): Vig's play of build 176, a quarry wall and a pillar hid the fight and Rook's warning.
shader_type spatial;
render_mode ambient_light_disabled;

#define SEE_THROUGH
uniform vec4 see[8];
uniform int see_n = 0;
#include "paint_body.gdshaderinc"
