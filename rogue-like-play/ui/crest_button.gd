class_name CrestButton
extends Button

# The one action of a screen that is a moment of its own (setting out on the
# departure, HubSortie; buying on the upgrades' tree, MetaUpgradePage): a
# painted bronze medallion (`medal`, one of the lobby's menu) and the words,
# large, laid straight on the picture behind without a plate, over a thin gold
# line that fades at both ends. What it costs can stand small after the words
# (`aside`). Chosen (the focus on it, or the pointer resting on it), the words
# and the medallion warm and the line runs further out; a press draws them in;
# disabled, all go dark. The whole of its rect takes the pointer, more than is
# drawn.
#
# The action never waits for the light: a press acts at once.
#
# The medallion, the words and the cost are drawn as one, centred, on a layer
# of their own; the button's own text is left clear by its type (CrestAction)
# and only names it.

const HEIGHT := 84.0
const MEDAL_RADIUS := 27.0
const MEDAL_PRESS := 0.93
# Between the medallion and the words, and the words and the cost.
const GAP := 18.0
# The line under the words: how far under the middle, how thick, and how far
# it runs to each side at rest and chosen.
const LINE_DROP := 31.0
const LINE_THICK := 2.0
const LINE_REST := 130.0
const LINE_LIT := 200.0
# The soft dark that holds the words off a bright picture.
const SHADE_SIZE := Vector2(460.0, 120.0)
# The dark edge round the words.
const EDGE := 8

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
# What it costs, small after the words ("" for nothing).
var aside := "":
	set(value):
		aside = value
		if _back != null:
			_back.queue_redraw()
var _back: Control
var _shade: GradientTexture2D
var _pointed := false


func _init() -> void:
	theme_type_variation = &"CrestAction"
	custom_minimum_size.y = HEIGHT
	_back = Control.new()
	_back.name = "Crest"
	_back.show_behind_parent = true
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.draw.connect(_draw_back)
	_back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var fall := Gradient.new()
	fall.set_color(0, Color.WHITE)
	fall.set_color(1, Color(1, 1, 1, 0))
	fall.add_point(0.45, Color(1, 1, 1, 0.6))
	_shade = GradientTexture2D.new()
	_shade.gradient = fall
	_shade.fill = GradientTexture2D.FILL_RADIAL
	_shade.fill_from = Vector2(0.5, 0.5)
	_shade.fill_to = Vector2(1.0, 0.5)
	focus_entered.connect(_kindle)
	focus_exited.connect(_kindle)
	mouse_entered.connect(func():
		_pointed = true
		_kindle())
	mouse_exited.connect(func():
		_pointed = false
		_kindle())
	# The button redraws on every change of state (pressed, disabled) and of
	# its words; the layer follows.
	draw.connect(_back.queue_redraw)


func _kindle() -> void:
	UIMotion.of(self).stand(has_focus() or _pointed)


func _aside_width() -> float:
	return get_theme_font(&"aside_font").get_string_size(aside, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"aside_size")).x


func _words_width() -> float:
	return get_theme_font(&"font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size")).x


# How wide the medallion, the words and the cost stand together.
func drawn_width() -> float:
	return MEDAL_RADIUS * 2.0 + GAP + _words_width() + (GAP + _aside_width() if not aside.is_empty() else 0.0)


func _draw_back() -> void:
	var weight := 0.0 if disabled else clampf(stand, 0.0, 1.0)
	var pressed := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var off := get_theme_color(&"emblem_off")
	var middle := _back.size * 0.5
	var left := middle.x - drawn_width() * 0.5
	_back.draw_texture_rect(_shade, Rect2(middle - SHADE_SIZE * 0.5, SHADE_SIZE), false, get_theme_color(&"shade"))
	var line := off if disabled else Color(get_theme_color(&"ring"), lerpf(0.6, 1.0, weight))
	_draw_line(middle + Vector2(0.0, LINE_DROP), lerpf(LINE_REST, LINE_LIT, 0.0 if pressed else weight), line)
	if medal != null:
		var radius := MEDAL_RADIUS * (MEDAL_PRESS if pressed else 1.0)
		var tint := off if disabled else get_theme_color(&"emblem_rest").lerp(get_theme_color(&"medal_lit"), weight)
		_back.draw_texture_rect(medal, Rect2(Vector2(left + MEDAL_RADIUS - radius, middle.y - radius), Vector2.ONE * radius * 2.0), false, tint)
	var font := get_theme_font(&"font")
	var pixels := get_theme_font_size(&"font_size")
	var at := Vector2(left + MEDAL_RADIUS * 2.0 + GAP, middle.y + (font.get_ascent(pixels) - font.get_descent(pixels)) * 0.5)
	var words := off if disabled else get_theme_color(&"words_rest").lerp(get_theme_color(&"words_lit"), weight)
	_back.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, EDGE, get_theme_color(&"edge"))
	_back.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, words)
	if not aside.is_empty():
		at.x = left + drawn_width() - _aside_width()
		_back.draw_string(get_theme_font(&"aside_font"), at, aside, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"aside_size"), off if disabled else get_theme_color(&"aside"))


# A line brightest in the middle that fades out to both sides.
func _draw_line(middle: Vector2, half: float, colour: Color) -> void:
	var clear := Color(colour, 0.0)
	var drop := Vector2(0.0, LINE_THICK)
	for side: float in [-1.0, 1.0]:
		var end := middle + Vector2(half * side, 0.0)
		_back.draw_polygon([middle, end, end + drop, middle + drop], [colour, clear, clear, colour])
