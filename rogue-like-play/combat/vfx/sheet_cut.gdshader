shader_type canvas_item;
render_mode blend_add, unshaded;

// A blade's cut played from a filmed sheet (SheetEffect.cut). The film shows
// the whole crescent at once and lets it thin away; this gives it the swing:
// the blade crosses the arc fast and eases out, uncovering the film behind
// it, and once it has passed the cut goes out from where it began. The
// film's brightness is taken as light and coloured with the game's tint.
// The node's origin is the arc's middle and its +x the way the blow faces.

uniform float age = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.7, 1.0);
// The painted arc: this many radians either side of the facing.
uniform float half_arc = 1.45;
// How far out its edge is (px of the film).
uniform float edge = 125.0;
// The share of its life the blade takes to cross (as long as a Vfx cut's).
uniform float sweep = 0.3;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 film = texture(TEXTURE, UV).rgb;
	float light = max(film.r, max(film.g, film.b));
	// 0 where the cut begins, 1 where it ends.
	float along = (atan(at.y, at.x) + half_arc) / (half_arc * 2.0);
	float crossed = 1.0 - pow(1.0 - clamp(age / sweep, 0.0, 1.0), 3.0);
	float head = crossed * 1.15;
	// Its outer edge runs ahead, so the cut grows from a point.
	float far = length(at) / edge;
	float lag = clamp(1.04 - far, 0.0, 0.3) * 0.9;
	float uncovered = smoothstep(head, head - 0.06, along + lag) * smoothstep(1.09, 1.05, far);
	float gone = clamp((age - sweep) / (1.0 - sweep), 0.0, 1.0) * 1.5;
	float kept = smoothstep(gone - 0.5, gone, along);
	// White at its brightest and at the blade itself; the tint elsewhere,
	// deeper toward where it began.
	float blade = smoothstep(0.22, 0.0, abs(along - head + 0.08)) * (1.0 - smoothstep(sweep * 0.9, sweep * 1.4, age));
	vec3 deep = tint.rgb * vec3(0.95, 0.6, 0.5);
	vec3 colour = mix(deep, tint.rgb, clamp(along * 0.7 + 0.3 - gone * 0.3, 0.0, 1.0));
	colour = mix(colour, vec3(1.0), smoothstep(0.8, 1.0, light) * mix(0.55, 1.0, blade));
	COLOR = vec4(colour, min(light, 0.92) * uncovered * kept * tint.a);
}
