// The echo's fire (EchoFlame): the painted flame, its light and shade turned
// into cold fire - deep blue at its edges, white at its heart - and set
// moving: its tongues sway and climb, more the higher they are. `power` is
// how high it burns.
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform vec4 colour : source_color = vec4(0.55, 0.78, 1.0, 1.0);
uniform vec4 deep : source_color = vec4(0.06, 0.16, 0.6, 1.0);
uniform float power = 1.0;
uniform float clock = 0.0;

// The painting's foot, up from its lower edge.
const float FOOT = 0.13;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// How bright the painting is, `here` being what it holds `at` that place.
float painted(vec4 here, vec2 at) {
	float inside = step(0.0, at.x) * step(at.x, 1.0) * step(0.0, at.y) * step(at.y, 1.0);
	return dot(here.rgb, vec3(0.36, 0.5, 0.14)) * here.a * inside;
}

void fragment() {
	float up = 1.0 - UV.y;
	float grown = mix(0.35, 1.0, clamp(power, 0.0, 1.25));
	// Drawn smaller about its foot while it burns low.
	vec2 at = vec2((UV.x - 0.5) / mix(0.55, 1.0, grown) + 0.5, up / grown);
	float high = clamp(at.y - FOOT * 0.6, 0.0, 1.0);
	float sway = (noise(vec2(high * 2.4 - clock * 1.5, 1.7)) - 0.5) * 0.34 + (noise(vec2(high * 6.0 - clock * 3.4, at.x * 3.0)) - 0.5) * 0.14;
	float climb = (noise(vec2(at.x * 4.5, high * 3.0 - clock * 2.6)) - 0.5) * 0.24;
	vec2 drawn = vec2(at.x + sway * high, 1.0 - (at.y + climb * high));
	float fire = painted(texture(TEXTURE, drawn), drawn);
	// A second, slower tongue behind the first fills it out.
	vec2 behind = vec2(1.0 - at.x + sway * high * 0.7, 1.0 - (at.y * 1.16 - 0.02 - climb * high * 0.8));
	fire = max(fire, painted(texture(TEXTURE, behind), behind) * 0.55);
	// It thins and breaks where it climbs.
	fire *= mix(1.0, smoothstep(0.18, 0.5, noise(vec2(at.x * 5.0, high * 4.0 - clock * 2.2))), high * 0.6);
	vec3 cold = mix(deep.rgb, colour.rgb, smoothstep(0.2, 0.62, fire));
	cold = mix(cold, vec3(0.93, 0.98, 1.0), smoothstep(0.6, 0.95, fire));
	COLOR = vec4(cold * smoothstep(0.02, 0.4, fire) * smoothstep(0.0, 0.12, power) * COLOR.a, 1.0);
}
