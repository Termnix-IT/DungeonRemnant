class_name CrestButton
extends Button

# The one action of a screen that is a moment of its own (setting out on the
# departure, HubSortie; buying on the upgrades' tree, MetaUpgradePage): a
# painted bronze medallion (`medal`, one of the lobby's menu) at the left,
# over a forged gold plate with the words (button_gold.png and its lit and
# pressed states). Chosen (the focus on it, or the pointer resting on it), the
# plate turns to its lit state, the medallion brightens and swells a little
# and a warm light spreads behind it; a press sets both down; disabled, both
# go dark.
#
# The action never waits for the light: a press acts at once.
#
# The plate and medallion are drawn on a layer behind the button's words
# (show_behind_parent); the button's styles only make room for the medallion
# (CrestAction).

const CREST_RADIUS := 38.0
# Room between the medallion and the button's left edge, for its light.
const CREST_INSET := 4.0
# The plate's three states, how much of each end is kept whole as its middle
# stretches, how tall it stands, the medallion's size and how much it swells
# when chosen, and how wide the light behind it spreads.
const PLATES := {
	&"rest": preload("res://art/ui/button_gold.png"),
	&"lit": preload("res://art/ui/button_gold_hover.png"),
	&"pressed": preload("res://art/ui/button_gold_pressed.png"),
}
const PLATE_ENDS := Vector2(19.0, 21.0)
const PLATE_HEIGHT := 60.0
const MEDAL_RADIUS := 42.0
const MEDAL_SWELL := 0.08
const MEDAL_PRESS := 0.95
const MEDAL_LIGHT := 170.0

# 0 rests, 1 kindled as the chosen action (UIMotion.stand()).
var stand := 0.0:
	set(value):
		stand = value
		if _back != null:
			_back.queue_redraw()
# The painted medallion.
var medal: Texture2D:
	set(value):
		medal = value
		if _back != null:
			_back.queue_redraw()
var _back: Control
var _boxes := {}
var _light: GradientTexture2D
var _pointed := false


func _init() -> void:
	theme_type_variation = &"CrestAction"
	custom_minimum_size.y = (CREST_RADIUS + CREST_INSET) * 2.0
	_back = Control.new()
	_back.name = "Plate"
	_back.show_behind_parent = true
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.draw.connect(_draw_back)
	_back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	focus_entered.connect(_kindle)
	focus_exited.connect(_kindle)
	mouse_entered.connect(func():
		_pointed = true
		_kindle())
	mouse_exited.connect(func():
		_pointed = false
		_kindle())
	# The button redraws on every change of state (pressed, disabled); its
	# plate follows.
	draw.connect(_back.queue_redraw)


func _kindle() -> void:
	UIMotion.of(self).stand(has_focus() or _pointed)


func _crest_centre() -> Vector2:
	return Vector2(CREST_INSET + CREST_RADIUS, _back.size.y * 0.5)


# One of the plate's states as a box whose ends keep their size.
func _plate_box(state: StringName) -> StyleBoxTexture:
	if not _boxes.has(state):
		var box := StyleBoxTexture.new()
		box.texture = PLATES[state]
		box.texture_margin_left = PLATE_ENDS.x
		box.texture_margin_right = PLATE_ENDS.x
		box.texture_margin_top = PLATE_ENDS.y
		box.texture_margin_bottom = PLATE_ENDS.y
		_boxes[state] = box
	return _boxes[state]


func _draw_back() -> void:
	var weight := 0.0 if disabled else clampf(stand, 0.0, 1.0)
	var centre := _crest_centre()
	var pressed := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var off := get_theme_color(&"emblem_off")
	var plate := Rect2(centre.x - 4.0, centre.y - PLATE_HEIGHT * 0.5, _back.size.x - centre.x + 4.0, PLATE_HEIGHT)
	# The plate at rest, its lit state coming over it as it is chosen.
	var rest := _plate_box(&"pressed" if pressed else &"rest")
	rest.modulate_color = off if disabled else Color.WHITE
	_back.draw_style_box(rest, plate)
	if weight > 0.0 and not pressed:
		var lit := _plate_box(&"lit")
		lit.modulate_color = Color(1.0, 1.0, 1.0, weight)
		_back.draw_style_box(lit, plate)
	# The light behind the medallion, and the medallion.
	if _light == null:
		var fall := Gradient.new()
		fall.set_color(0, Color.WHITE)
		fall.set_color(1, Color(1, 1, 1, 0))
		fall.add_point(0.5, Color(1, 1, 1, 0.3))
		_light = GradientTexture2D.new()
		_light.gradient = fall
		_light.fill = GradientTexture2D.FILL_RADIAL
		_light.fill_from = Vector2(0.5, 0.5)
		_light.fill_to = Vector2(1.0, 0.5)
		_light.changed.connect(_back.queue_redraw)
	if weight > 0.0:
		_back.draw_texture_rect(_light, Rect2(centre - Vector2.ONE * MEDAL_LIGHT * 0.5, Vector2.ONE * MEDAL_LIGHT), false, Color(get_theme_color(&"ring"), 0.55 * weight))
	var radius := MEDAL_RADIUS * (1.0 + MEDAL_SWELL * weight) * (MEDAL_PRESS if pressed else 1.0)
	var tint := off if disabled else get_theme_color(&"emblem_rest").lerp(get_theme_color(&"medal_lit"), weight)
	_back.draw_texture_rect(medal, Rect2(centre - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, tint)
