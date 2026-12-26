class_name GoalTrack
extends Range

# How far an area's goal has come, on the fight's HUD: a short plain line
# under the goal's figure, the way gone bright on the way ahead. A length is
# read from the corner of the eye where a figure is not. It is thinner and
# paler than the echo bar over it, so the two are never taken for each other.
# Colours are the theme's (BossGaugeValue for the way gone, HudCaption for the way
# ahead).

const LINE := 4.0
const RIM := 2.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	min_value = 0.0
	max_value = 100.0
	step = 0.01
	value_changed.connect(func(_now: float): queue_redraw())


func _draw() -> void:
	var share := clampf((value - min_value) / maxf(max_value - min_value, 0.001), 0.0, 1.0)
	var line := Rect2(0.0, (size.y - LINE) * 0.5, size.x, LINE)
	draw_rect(line.grow(RIM), get_theme_color(&"font_outline_color", &"HudValue"))
	draw_rect(line, Color(get_theme_color(&"font_color", &"HudCaption"), 0.35))
	draw_rect(Rect2(line.position, Vector2(line.size.x * share, LINE)), get_theme_color(&"font_color", &"BossGaugeValue"))
