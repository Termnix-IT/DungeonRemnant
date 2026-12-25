// The paving's relief, for the look lab (look_lab.gd): area_floor.gdshader
// takes this in only when it is compiled with RELIEF defined, which the
// shipped floor never is.
//
// The stone's own picture is read as heights (a bright edge stands up, a
// crack lies low), so each face turns toward a light or away from it. A flat
// face takes exactly the light light_on() gives, so the places keep their
// moods; only the edges gain and lose. Needs `stone` and
// area_light.gdshaderinc before it.

// How steep the heights are read (0: flat).
uniform float relief = 0.0;

// How high over the floor each light hangs (world px): the lower, the
// longer it rakes.
const float HERO_RISE = 130.0;
const float LAMP_RISE = 80.0;
const float FLASH_RISE = 60.0;

float relief_height(vec2 uv) {
	return dot(texture(stone, uv).rgb, vec3(0.3, 0.5, 0.2));
}

// How much of a light a face takes against a flat floor (1: the same).
float relief_lean(vec3 face_way, vec2 to_light, float rise) {
	vec3 way = normalize(vec3(to_light, rise));
	return clamp(dot(face_way, way) / max(way.z, 0.35), 0.15, 2.4);
}

// light_on(), each light weighed by the way the stone faces.
vec3 relief_light(vec2 at, vec2 uv) {
	float step_uv = 2.0 / float(textureSize(stone, 0).x);
	float here = relief_height(uv);
	vec2 slope = vec2(relief_height(uv + vec2(step_uv, 0.0)), relief_height(uv + vec2(0.0, step_uv))) - here;
	vec3 face_way = normalize(vec3(-slope * relief, 1.0));
	vec3 dark = mix(ambient.rgb, vec3(0.86, 0.34, 0.3), dread * 0.45);
	vec3 lit = dark * ambient.a * lift;
	lit += hero_colour.rgb * hero_colour.a * light_fall(distance(at, hero), hero_reach) * relief_lean(face_way, hero - at, HERO_RISE);
	for (int i = 0; i < LAMPS; i++) {
		if (lamps[i].z <= 0.0) {
			continue;
		}
		float seed = float(i) * 13.7;
		float flick = 0.86 + 0.16 * light_noise(vec2(clock * 3.2 + seed, seed)) + 0.05 * sin(clock * 10.0 + seed);
		lit += lamp_colour.rgb * lamp_colour.a * light_fall(distance(at, lamps[i].xy), lamps[i].z) * flick * relief_lean(face_way, lamps[i].xy - at, LAMP_RISE);
	}
	for (int i = 0; i < FLASHES; i++) {
		if (flashes[i].w <= 0.0) {
			continue;
		}
		lit += flash_colours[i].rgb * flashes[i].w * light_fall(distance(at, flashes[i].xy), flashes[i].z) * relief_lean(face_way, flashes[i].xy - at, FLASH_RISE);
	}
	return lit;
}
