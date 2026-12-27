shader_type canvas_item;
// The pictures of the upgrades not held yet (UpgradeTree): without colour.

void fragment() {
	COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)));
}
