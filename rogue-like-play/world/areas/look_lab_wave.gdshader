// A shock through the air, for the look lab (look_lab.gd): a ring that
// spreads from where a great blow landed and bends the picture of the world
// under it, then is gone. It adds no light of its own. Drawn over the world
// and under the HUD, one at a time (a second would not see the first).
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
// Where it started (a share of the screen), the screen's width over its
// height, and how far it goes and how far it bends the picture (both in
// screen heights).
uniform vec2 at = vec2(0.5);
uniform float aspect = 1.7778;
uniform float reach = 0.5;
uniform float bend = 0.012;
// How far through its life it is (0 to 1).
uniform float age = 0.0;

const float WIDTH = 0.075;

void fragment() {
	vec2 from = (SCREEN_UV - at) * vec2(aspect, 1.0);
	float far = length(from);
	float front = reach * (1.0 - (1.0 - age) * (1.0 - age));
	float off = (far - front) / WIDTH;
	if (abs(off) >= 1.0) {
		discard;
	}
	float band = (1.0 - off * off) * (1.0 - off * off) * (1.0 - age);
	vec2 away = from / max(far, 0.001) / vec2(aspect, 1.0);
	COLOR = vec4(texture(screen, SCREEN_UV - away * band * bend).rgb, 1.0);
}
