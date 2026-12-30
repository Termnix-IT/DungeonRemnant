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
# The other way on beside it (trying again, on the run's result) is a `minor`
# one: smaller. While two stand side by side (`paired`) the line tells which
# is chosen: neither has it at rest. In a column of them (the fight's menu,
# the trades of a stop) each is `flush`: no medallion, the words from the left
# edge, the line running out from under them to the right (across the column
# with `line_reach`); only the focus lights it, and the pointer, as it moves,
# takes the focus with it. `focus_lights` keeps the light to the focus for
# others too (the answers of a ChoicePrompt).
#
# The action never waits for the light: a press acts at once.
#
# The medallion, the words and the cost are drawn as one, centred, on a layer
# of their own; the button's own text is left clear by its type (CrestAction)
# and only names it.

const HEIGHT := 84.0
const MEDAL_RADIUS := 27.0
const MINOR_RADIUS := 20.0
const MEDAL_PRESS := 0.93
# Between the medallion and the words, and the words and the cost.
const GAP := 18.0
# The line under the words: how far under the middle, how thick, and how far
# it runs to each side at rest and chosen (LINE_PAST beyond long words).
const LINE_DROP := 31.0
const LINE_THICK := 2.0
const LINE_REST := 130.0
const LINE_LIT := 200.0
const LINE_PAST := 24.0
# In a column: the line under the middle by this share of the words' size.
const FLUSH_DROP := 0.72
# The soft dark that holds the words off a bright picture.
const SHADE_SIZE := Vector2(460.0, 120.0)
const MINOR_SHARE := 0.65
# The dark edge round the words.
const EDGE := 8

# 0 rests, 1 kindled as the chosen action (UIMotion.stand()).
var stand := 0.0:
	set(value):
		stand = value
		if _back != null:
			_back.queue_redraw()
# The lesser of two ways on.
var minor := false:
	set(value):
		minor = value
		theme_type_variation = &"CrestMinor" if minor else &"CrestAction"
# One of two ways on side by side.
var paired := false:
	set(value):
		paired = value
		if _back != null:
			_back.queue_redraw()
# Its words stand at the left edge, one of a column.
var flush := false:
	set(value):
		flush = value
		if _back != null:
			_back.queue_redraw()
# Only the focus lights it, not the pointer resting on it.
var focus_lights := false
# How far the line of a `flush` one runs (0: a little past the words).
var line_reach := 0.0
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


func _gui_input(event: InputEvent) -> void:
	if flush and event is InputEventMouseMotion and not has_focus():
		grab_focus()


func _kindle() -> void:
	UIMotion.of(self).stand(has_focus() or (_pointed and not flush and not focus_lights))


func _aside_width() -> float:
	return get_theme_font(&"aside_font").get_string_size(aside, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"aside_size")).x


func _words_width() -> float:
	return get_theme_font(&"font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size")).x


func _radius() -> float:
	return MINOR_RADIUS if minor else MEDAL_RADIUS


func _before_words() -> float:
	return _radius() * 2.0 + GAP if medal != null else 0.0


# How wide the medallion, the words and the cost stand together.
func drawn_width() -> float:
	return _before_words() + _words_width() + (GAP + _aside_width() if not aside.is_empty() else 0.0)


func _draw_back() -> void:
	var weight := 0.0 if disabled else clampf(stand, 0.0, 1.0)
	var pressed := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var off := get_theme_color(&"emblem_off")
	var middle := _back.size * 0.5
	var left := 0.0 if flush else middle.x - drawn_width() * 0.5
	var part := MINOR_SHARE if minor else 1.0
	if not flush:
		_back.draw_texture_rect(_shade, Rect2(middle - SHADE_SIZE * 0.5 * part, SHADE_SIZE * part), false, get_theme_color(&"shade"))
	var line := off if disabled else Color(get_theme_color(&"ring"), lerpf(0.6, 1.0, weight))
	var lit := maxf(LINE_LIT * part, drawn_width() * 0.5 + LINE_PAST)
	if flush:
		var reach := lerpf(0.0, line_reach if line_reach > 0.0 else _words_width() + LINE_LIT, 0.0 if pressed else weight)
		_draw_line(Vector2(0.0, middle.y + get_theme_font_size(&"font_size") * FLUSH_DROP), reach, line, false)
	else:
		_draw_line(middle + Vector2(0.0, LINE_DROP), lerpf(0.0 if paired else LINE_REST, lit, 0.0 if pressed else weight), line)
	if medal != null:
		var radius := _radius() * (MEDAL_PRESS if pressed else 1.0)
		var tint := off if disabled else get_theme_color(&"emblem_rest").lerp(get_theme_color(&"medal_lit"), weight)
		_back.draw_texture_rect(medal, Rect2(Vector2(left + _radius() - radius, middle.y - radius), Vector2.ONE * radius * 2.0), false, tint)
	var font := get_theme_font(&"font")
	var pixels := get_theme_font_size(&"font_size")
	var at := Vector2(left + _before_words(), middle.y + (font.get_ascent(pixels) - font.get_descent(pixels)) * 0.5)
	var words := off if disabled else get_theme_color(&"words_rest").lerp(get_theme_color(&"words_lit"), weight)
	_back.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, EDGE, get_theme_color(&"edge"))
	_back.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, words)
	if not aside.is_empty():
		at.x = left + drawn_width() - _aside_width()
		_back.draw_string(get_theme_font(&"aside_font"), at, aside, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"aside_size"), off if disabled else get_theme_color(&"aside"))


# A line brightest at `middle` that fades out to both sides, or to the right.
func _draw_line(middle: Vector2, half: float, colour: Color, both := true) -> void:
	if half < 1.0:
		return
	var clear := Color(colour, 0.0)
	var drop := Vector2(0.0, LINE_THICK)
	for side: float in [-1.0, 1.0] if both else [1.0]:
		var end := middle + Vector2(half * side, 0.0)
		_back.draw_polygon([middle, end, end + drop, middle + drop], [colour, clear, clear, colour])
