// A struck foe's body goes white, so the eye finds at once which foe a blow
// met. Every foe of a kind shares one material: what differs from foe to foe
// comes in its modulate (FoeView.FLASH, the tint of its status).

// How white a struck body goes (0: only brighter). Set in foe_look.tres and
// great_foe_look.tres.
uniform float core : hint_range(0.0, 1.0) = 0.0;

// `painted` is the body as drawn, `tint` the modulate over it. A blow
// brightens every channel past 1; a status's tint (Status.TINT) brightens one
// and darkens another, so it is never taken for a blow.
vec3 struck_white(vec3 painted, vec4 tint) {
	float struck = clamp(min(tint.r, min(tint.g, tint.b)) - 1.0, 0.0, 1.0);
	return mix(painted, vec3(1.0), struck * core);
}
