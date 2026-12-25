// A foe as it is painted, white where a blow has just met it.
shader_type canvas_item;

#include "res://actors/foes/foe_look.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR.rgb = struck_white(COLOR.rgb, tint);
}
