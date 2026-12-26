shader_type canvas_item;
render_mode blend_add, unshaded;

// Her sword's cut, played from a filmed sheet (SheetEffect). The film shows
// a whole crescent at once and lets it thin away; this bends it to the
// blow's arc and gives it the swing: the blade crosses the arc fast and
// eases out, uncovering the film behind it, and once it has passed the cut
// goes out from where it began. The film's brightness is taken as light and
// coloured with the game's tint. The node's origin is the arc's middle and
// its +x the way the blow faces.

uniform float age = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.7, 1.0);
// The blow's arc: this many radians either side of the facing.
uniform float half_arc = 1.05;
// 0: a light cut. 1: a heavy one: a broader band.
uniform float weight = 0.0;
// The crescent as painted (px of the film): its circle's middle in a cell
// and how far out its edge is.
uniform vec2 pivot = vec2(23.0, 126.0);
uniform float edge = 119.5;

const float CELL = 256.0;
// The angles it is painted over: about this one, so far to either side.
const float PAINTED_MIDDLE = 0.17;
const float PAINTED_HALF = 1.2;
// The share of its life the blade takes to cross (as long as a Vfx cut's).
const float SWEEP = 0.3;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float angle = atan(at.y, at.x);
	float far = length(at);
	// Where in the film this point of the blow's arc is painted.
	float from_angle = PAINTED_MIDDLE + angle * PAINTED_HALF / half_arc;
	float from_far = edge + (far - edge) / (far < edge ? 1.0 + 0.5 * weight : 1.0);
	vec2 from = from_far * vec2(cos(from_angle), sin(from_angle));
	vec2 in_cell = from + pivot;
	float held = step(0.5, min(in_cell.x, in_cell.y)) * step(max(in_cell.x, in_cell.y), CELL - 0.5) * step(abs(angle), half_arc * 1.2);
	vec3 film = textureLod(TEXTURE, UV + (from - at) * TEXTURE_PIXEL_SIZE, 0.0).rgb;
	float light = max(film.r, max(film.g, film.b)) * held;
	// 0 where the cut begins, 1 where it ends.
	float along = (angle + half_arc) / (half_arc * 2.0);
	float crossed = 1.0 - pow(1.0 - clamp(age / SWEEP, 0.0, 1.0), 3.0);
	float head = crossed * 1.4 - 0.1;
	// Its outer edge runs ahead, so the cut grows from a point.
	float lag = clamp(1.04 - from_far / edge, 0.0, 0.3) * 0.9;
	float uncovered = smoothstep(head, head - 0.06, along + lag) * smoothstep(1.13, 1.08, from_far / edge);
	float gone = clamp((age - SWEEP) / (1.0 - SWEEP), 0.0, 1.0) * 1.5;
	float kept = smoothstep(gone - 0.5, gone, along);
	// White at its brightest and at the blade itself; the tint elsewhere,
	// deeper toward where it began.
	float blade = smoothstep(0.22, 0.0, abs(along - head + 0.08)) * (1.0 - smoothstep(SWEEP * 0.9, SWEEP * 1.4, age));
	vec3 deep = tint.rgb * vec3(0.95, 0.6, 0.5);
	vec3 colour = mix(deep, tint.rgb, clamp(along * 0.7 + 0.3 - gone * 0.3, 0.0, 1.0));
	colour = mix(colour, vec3(1.0), smoothstep(0.8, 1.0, light) * mix(0.55, 1.0, blade));
	COLOR = vec4(colour, min(light, 0.92) * uncovered * kept * tint.a);
}
