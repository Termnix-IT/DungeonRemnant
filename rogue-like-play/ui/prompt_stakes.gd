class_name PromptStakes
extends Control

# What a run stands to keep and to lose by an answer (ChoicePrompt), shown
# rather than told: the echo as the blue fire it is kept as (EchoFlame) with
# its number, and beside it the emblems of the boons held. While the way
# ahead is the one chosen (`lost`), what it loses goes grey, and the fire of
# an echo that is lost burns out. What there is none of is not shown.
#
# The node stands at the middle of the screen's width; all is laid out from
# there, the fire and the first row of emblems on one line (y 0).

const FLAME := Vector2(98.0, 108.0)
# How far the fire's foot, the number's line and the words' line are under
# the middle.
const FLAME_FOOT := 38.0
const NUMBER_BASE := 18.0
const WORDS_BASE := 54.0
# From the fire's left edge to its number, and between the two parts.
const NUMBER_LEFT := 100.0
const PART_GAP := 70.0
const EMBLEM := 46.0
const STEP := 54.0
const COLUMNS := 10
const EDGE := 7
const TURN_TIME := UIMotion.GOLD_TIME
# A fire that has gone out.
const COLD := Color(0.5, 0.5, 0.54, 0.42)
const ASH_SHADER := """
shader_type canvas_item;
uniform float ash : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float grey = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(mix(COLOR.rgb, vec3(grey * 0.85), ash), COLOR.a * mix(1.0, 0.9, ash));
}
"""

# How far what is lost has gone, 0 to 1.
var lost := 0.0:
	set(value):
		lost = value
		_ash.set_shader_parameter(&"ash", lost)
		_flame.modulate = Color.WHITE if keeps_echo else Color.WHITE.lerp(COLD, lost)
var keeps_echo := false
var echo := 0
var emblems: Array[Texture2D] = []
# What is lost besides the echo, in words ("" for nothing).
var losses := ""
var _flame: EchoFlame
var _row: Control
var _ash := ShaderMaterial.new()
var _turning: Tween


func _init() -> void:
	theme_type_variation = &"PromptStakes"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flame = EchoFlame.new()
	_flame.size = FLAME
	add_child(_flame)
	_row = Control.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ash.shader = Shader.new()
	_ash.shader.code = ASH_SHADER
	_row.material = _ash
	_row.draw.connect(_draw_emblems)
	add_child(_row)


# What `run` holds now; null for a question with nothing at stake.
func lay(run: RunState, keeps: bool) -> void:
	keeps_echo = keeps
	echo = run.echo if run != null else 0
	emblems.clear()
	losses = ""
	if run != null:
		for boon in run.build.owned():
			emblems.append(EmblemIcons.texture(boon.emblem))
		if run.progression.level > 1:
			losses = (tr("失う　Lv %d") if emblems.is_empty() else tr("失う　Lv %d と強化")) % run.progression.level
		elif not emblems.is_empty():
			losses = tr("失う　強化")
	visible = echo > 0 or not losses.is_empty()
	if _turning != null:
		_turning.kill()
	lost = 0.0
	_flame.visible = echo > 0
	if not visible:
		return
	_flame.position = Vector2(_left(), FLAME_FOOT - FLAME.y)
	_flame.ink = get_theme_color(&"kept")
	_flame.ready_for(echo, Vector2.ZERO, Vector2.ZERO)
	_flame.fill()
	_row.queue_redraw()
	queue_redraw()


# What is lost goes, or comes back.
func turn(gone: bool) -> void:
	if _turning != null:
		_turning.kill()
	_turning = create_tween()
	_turning.tween_property(self, "lost", 1.0 if gone else 0.0, TURN_TIME)


# How much further down it runs than with one row of emblems.
func extra() -> float:
	return maxf(0.0, ceilf(emblems.size() / float(COLUMNS)) - 1.0) * STEP


func _wide(words: String, face: StringName, pixels: StringName) -> float:
	return get_theme_font(face).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(pixels)).x


func echo_words() -> String:
	return tr("持ち帰る") if keeps_echo else tr("失う")


func _echo_width() -> float:
	return NUMBER_LEFT + maxf(_wide(str(echo), &"title_font", &"number_size"), _wide(echo_words(), &"font", &"words_size")) if echo > 0 else 0.0


func _losses_width() -> float:
	return maxf(minf(emblems.size(), COLUMNS) * STEP - (STEP - EMBLEM), _wide(losses, &"font", &"words_size")) if not losses.is_empty() else 0.0


# How wide the two parts stand together.
func width() -> float:
	return _echo_width() + _losses_width() + (PART_GAP if echo > 0 and not losses.is_empty() else 0.0)


func _left() -> float:
	return -width() * 0.5


func _losses_left() -> float:
	return -_left() - _losses_width()


func _draw() -> void:
	var red := get_theme_color(&"lost")
	if echo > 0:
		var ink := get_theme_color(&"kept") if keeps_echo else red
		_tell(Vector2(_left() + NUMBER_LEFT, NUMBER_BASE), str(echo), &"title_font", &"number_size", ink)
		_tell(Vector2(_left() + NUMBER_LEFT, WORDS_BASE), echo_words(), &"font", &"words_size", ink)
	if not losses.is_empty():
		_tell(Vector2(_losses_left(), WORDS_BASE + extra() if not emblems.is_empty() else NUMBER_BASE), losses, &"font", &"words_size", red)


func _tell(at: Vector2, words: String, face: StringName, pixels: StringName, ink: Color) -> void:
	draw_string_outline(get_theme_font(face), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(pixels), EDGE, get_theme_color(&"edge"))
	draw_string(get_theme_font(face), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(pixels), ink)


func _draw_emblems() -> void:
	for index in emblems.size():
		if emblems[index] == null:
			continue
		@warning_ignore("integer_division")
		var cell := Vector2(index % COLUMNS, index / COLUMNS)
		_row.draw_texture_rect(emblems[index], Rect2(Vector2(_losses_left(), -EMBLEM * 0.5) + cell * STEP, Vector2.ONE * EMBLEM), false)
