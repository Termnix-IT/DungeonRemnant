// A foe in the place's light, for the look lab (look_lab.gd): lit as its
// foot is lit, so its parts never part in brightness. Struck, it goes white
// as every foe does (foe_look.gdshaderinc).
shader_type canvas_item;

#include "res://world/areas/area_light.gdshaderinc"
#include "res://actors/foes/foe_look.gdshaderinc"

// How much of the place's light it takes (0: none, drawn as it was painted),
// and how dim and how bright that light may make it (never darker than
// AreaGround.FAR_SHADE draws it without this shader; the light keeps its
// colour at either end).
uniform float held = 0.0;
uniform vec2 bounds = vec2(0.8, 1.35);
// How much of the colour of the place's dark is left out: a foe dyed by it
// goes the colour of the floor and is lost on it (the ash's red, the
// grove's green), so it takes its colour from fires, blows and her light.
uniform float plain = 1.0;

const vec3 WEIGH = vec3(0.3, 0.5, 0.2);

varying vec3 lit;
varying vec4 tint;

void vertex() {
	vec2 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	lit = vec3(1.0);
	if (held > 0.0) {
		vec3 dark = mix(ambient.rgb, vec3(0.86, 0.34, 0.3), dread * 0.45) * ambient.a * lift;
		vec3 light = light_on(foot) + (dot(dark, WEIGH) - dark) * plain;
		lit = mix(lit, light, held);
		float bright = max(dot(lit, WEIGH), 0.01);
		lit *= clamp(bright, bounds.x, bounds.y) / bright;
	}
	tint = COLOR;
}

void fragment() {
	vec4 px = texture(TEXTURE, UV);
	COLOR = vec4(struck_white(px.rgb * lit * tint.rgb, tint), px.a * tint.a);
}
