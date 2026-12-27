class_name EventView
extends CanvasLayer

# What a stop without a fight offers, laid straight on the place itself
# (EventScene, held on the route's page under this layer): the place's name
# at the right, and under it each trade on a row of its own, what she gains
# at the left and what she gives at the right (echo, health, a curse, or a
# boon with its rank), so every stop reads the same way. Under the rows, for
# the one chosen only: what giving or lifting it means in words, and the
# number it moves, before and after. A trade that cannot be made stays,
# dark, with the reason at its right end. Leaving stands apart below, and is
# Esc (B). One thing is chosen at a time: the pointer takes the focus with
# it. It only tells; RunDirector plays the choice.

signal chosen(id: StringName)

const LEAVE := &"leave"
# The column on the 1600x900 page: its left edge and width, where the name
# stands over a single row (each further row lifts it), and the steps down.
const COLUMN_X := 920.0
const COLUMN_WIDTH := 580.0
const NAME_LINE := 420.0
const ROW_LIFT := 34.0
const NAME_DROP := 50.0
const ROW_HEIGHT := 60.0
const ROW_STEP := 68.0
# From the last row to what the chosen one means, and on to leaving.
const TOLD_DROP := 30.0
const LEAVE_DROP := 126.0
const LEAVE_SIZE := Vector2(260.0, 54.0)
const KEYS_AT := Vector2(92.0, 816.0)
const GAP := 14.0
# Between a reason and the price beside it.
const REASON_GAP := 28.0
const EMBLEM := 42.0
const ECHO_RADIUS := 9.0
const TOLD_TIME := 0.12

var trades: Control
var title_label: Label
# How many of the trades can be made, where it is not each of them.
var limit_label: Label
var buttons: Array[Button] = []
# Each row's reason for being off (null for a row that can be taken).
var reasons: Array[Label] = []
var ids: Array[StringName] = []
# What the chosen trade means: a word for it, and the words.
var told_label: Label
var told_words: Label
# The number the chosen trade moves ({label, from, to, tone}, or empty).
var outcome := {}
var key_guide: KeyGuide
var _options: Array = []
var _outcome: Control
var _telling: Tween
var _boon_room := 0.0


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	trades = Control.new()
	trades.theme = preload("res://ui/theme/dungeon_theme.tres")
	trades.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(trades)
	title_label = _line(&"EventTitle")
	limit_label = _line(&"DescriptionLabel")
	told_label = _line(&"DescriptionLabel")
	told_words = _line(&"BodyLabel")
	told_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outcome = _drawn(trades, _draw_outcome)
	key_guide = KeyGuide.new()
	key_guide.position = KEYS_AT
	trades.add_child(key_guide)
	key_guide.add_hint("Enter", "A", tr("決定"))
	key_guide.add_hint("Esc", "B", tr("立ち去る"), func(): chosen.emit(LEAVE))
	hide()


func _line(role: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = role
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trades.add_child(label)
	return label


# A plain control that `ink` draws on, given the control.
func _drawn(parent: Control, ink: Callable) -> Control:
	var control := Control.new()
	control.theme_type_variation = &"EventTrade"
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)
	control.draw.connect(ink.bind(control))
	return control


# `options`: [{id, text, enabled, reason, short, price, told, outcome}],
# leaving added last. `short` is a reason that is a want of the price; `price`
# is {kind: echo, hp, curse or boon, words, emblem}, `told` [a word, words,
# whether it is a loss].
# `limit` stands beside the name.
func present(area: AreaData, options: Array, limit := "") -> void:
	_options = options
	# Its rows are made anew; the one pressed may still be sending its signal.
	for button in buttons:
		trades.remove_child(button)
		button.queue_free()
	buttons.clear()
	reasons.clear()
	ids.clear()
	# The boons asked for stand with their emblems in one column.
	_boon_room = 0.0
	for option: Dictionary in options:
		if option.get("price", {}).get("kind", &"") == &"boon":
			_boon_room = maxf(_boon_room, _wide(_outcome, option.price.words, &"font", &"words_size"))
	var foot := NAME_LINE - options.size() * ROW_LIFT
	_place(title_label, tr(area.display_name), COLUMN_X, foot)
	_place(limit_label, limit, COLUMN_X + title_label.size.x + GAP * 2.0, foot)
	var top := foot + NAME_DROP
	for option: Dictionary in options:
		_row(option, top)
		top += ROW_STEP
	told_label.position.y = top + TOLD_DROP
	_leave(top + LEAVE_DROP)
	for index in buttons.size():
		var button := buttons[index]
		button.focus_neighbor_top = buttons[posmod(index - 1, buttons.size())].get_path()
		button.focus_neighbor_bottom = buttons[posmod(index + 1, buttons.size())].get_path()
		button.focus_neighbor_left = button.get_path()
		button.focus_neighbor_right = button.get_path()
		button.focus_entered.connect(_tell.bind(index))
	var was_shown := visible
	show()
	UIMotion.bind_buttons(trades)
	if not was_shown:
		UIMotion.of(trades).appear(0.0, UIMotion.WINDOW_TIME)
	for button in buttons:
		if not button.disabled:
			button.grab_focus()
			break


# What a row asks of her ("" for nothing).
func price_words(row: int) -> String:
	return _options[row].get("price", {}).get("words", "") if row < _options.size() else ""


# One line of `words` standing on `foot`.
func _place(label: Label, words: String, x: float, foot: float) -> void:
	label.text = words
	label.size = BuildEmblems.extent(label)
	label.position = Vector2(x, foot - BuildEmblems.ascent(label))


func _way(id: StringName, words: String, role: StringName, top: float, room: Vector2) -> CrestButton:
	var way := CrestButton.new()
	way.paired = true
	way.flush = true
	way.text = words
	way.theme_type_variation = role
	way.custom_minimum_size.y = 0.0
	trades.add_child(way)
	way.position = Vector2(COLUMN_X, top)
	way.size = room
	way.pressed.connect(func(): chosen.emit(id))
	buttons.append(way)
	ids.append(id)
	return way


func _leave(top: float) -> void:
	_way(LEAVE, tr("立ち去る"), &"CrestLeave", top, LEAVE_SIZE)
	reasons.append(null)


func _row(option: Dictionary, top: float) -> void:
	var row := _way(option.id, option.text, &"CrestEntry", top, Vector2(COLUMN_WIDTH, ROW_HEIGHT))
	row.line_reach = COLUMN_WIDTH
	row.disabled = not option.get("enabled", true)
	var end := COLUMN_WIDTH
	if option.has("price"):
		var price := _drawn(row, _draw_price.bind(option.price, row))
		price.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.draw.connect(price.queue_redraw)
		end -= _price_width(price, option.price) + REASON_GAP
	# Why it is off, at the row's right end (a tooltip would show to the
	# mouse alone).
	var why: Label = null
	if row.disabled and not String(option.get("reason", "")).is_empty():
		why = Label.new()
		why.text = option.reason
		why.theme_type_variation = &"NegativeLabel" if option.get("short", false) else &"DescriptionLabel"
		why.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(why)
		why.size = BuildEmblems.extent(why)
		why.position = Vector2(end - why.size.x, _foot(row) - BuildEmblems.ascent(why))
	reasons.append(why)


# The line a row's words stand on.
static func _foot(row: Control) -> float:
	var font := row.get_theme_font(&"font")
	var pixels := row.get_theme_font_size(&"font_size")
	return row.size.y * 0.5 + (font.get_ascent(pixels) - font.get_descent(pixels)) * 0.5


# What the trade turned to means, and the number it moves.
func _tell(index: int) -> void:
	var option: Dictionary = _options[index] if index < _options.size() else {}
	var told: Array = option.get("told", ["", ""])
	outcome = option.get("outcome", {})
	var top := told_label.position.y
	told_label.text = told[0]
	told_label.theme_type_variation = &"NegativeLabel" if told.size() > 2 and told[2] else &"DescriptionLabel"
	told_label.size = BuildEmblems.extent(told_label)
	told_label.position = Vector2(COLUMN_X, top)
	var indent := told_label.size.x + GAP if not String(told[0]).is_empty() else 0.0
	told_words.text = told[1]
	told_words.position = Vector2(COLUMN_X + indent, top)
	told_words.size = Vector2(COLUMN_WIDTH - indent, 0.0)
	var used: float = 0.0 if String(told[1]).is_empty() else told_words.get_line_count() * (told_words.get_line_height() + told_words.get_theme_constant(&"line_spacing"))
	_outcome.position = Vector2(COLUMN_X, top + used)
	_outcome.size = Vector2(COLUMN_WIDTH, 48.0)
	_outcome.queue_redraw()
	if _telling != null:
		_telling.kill()
	_telling = create_tween().set_parallel().set_ignore_time_scale(true)
	for part: Control in [told_label, told_words, _outcome]:
		part.modulate.a = 0.0
		_telling.tween_property(part, "modulate:a", 1.0, TOLD_TIME)


# Words on `foot`, dark-edged; from `x` on, or ending there. How wide they are.
static func _ink(on: Control, x: float, foot: float, words: String, face: StringName, pixels: StringName, colour: Color, ends := false) -> float:
	var font := on.get_theme_font(face)
	var tall := on.get_theme_font_size(pixels)
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	var at := Vector2(x - wide if ends else x, foot)
	on.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 6, on.get_theme_color(&"edge"))
	on.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, colour)
	return wide


static func _wide(on: Control, words: String, face: StringName, pixels: StringName) -> float:
	return on.get_theme_font(face).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, on.get_theme_font_size(pixels)).x


func _price_width(on: Control, price: Dictionary) -> float:
	match price.kind:
		&"echo":
			return _wide(on, price.words, &"figure_font", &"figure_size") + ECHO_RADIUS * 2.0 + GAP
		&"hp":
			return _wide(on, price.words, &"figure_font", &"figure_size") + _wide(on, "HP", &"font", &"unit_size") + GAP
		&"boon":
			return _boon_room + EMBLEM + GAP
	return _wide(on, price.words, &"font", &"words_size")


# What a row asks of her, ending at its right.
func _draw_price(on: Control, price: Dictionary, row: Button) -> void:
	var foot := _foot(row)
	var end := on.size.x
	var colour := on.get_theme_color(&"off") if row.disabled else on.get_theme_color(price.kind)
	match price.kind:
		&"echo":
			var wide := _ink(on, end, foot, price.words, &"figure_font", &"figure_size", colour, true)
			RouteSigns.reward(on, Vector2(end - wide - GAP - ECHO_RADIUS, foot - on.get_theme_font_size(&"figure_size") * 0.36), ECHO_RADIUS, AreaData.Reward.ECHO, colour)
		&"hp":
			var wide := _ink(on, end, foot, price.words, &"figure_font", &"figure_size", colour, true)
			_ink(on, end - wide - GAP * 0.6, foot, "HP", &"font", &"unit_size", colour, true)
		&"boon":
			_ink(on, end - _boon_room, foot, price.words, &"font", &"words_size", colour)
			var emblem: Texture2D = price.emblem
			if emblem != null:
				on.draw_texture_rect(emblem, Rect2(end - _boon_room - GAP * 0.8 - EMBLEM, on.size.y * 0.5 - EMBLEM * 0.5, EMBLEM, EMBLEM), false, on.get_theme_color(&"off") if row.disabled else Color.WHITE)
		_:
			_ink(on, end, foot, price.words, &"font", &"words_size", colour, true)


# "HP 62 → 100": what was, small, and what it comes to, large.
func _draw_outcome(on: Control) -> void:
	if outcome.is_empty():
		return
	var foot := 34.0
	var dim := on.get_theme_color(&"before")
	var x := _ink(on, 0.0, foot, outcome.label, &"unit_font", &"unit_size", dim) + GAP
	if outcome.has("from"):
		x += _ink(on, x, foot, outcome.from, &"figure_font", &"words_size", dim) + GAP * 0.8
		x += _ink(on, x, foot, "→", &"unit_font", &"unit_size", dim) + GAP * 0.8
	_ink(on, x, foot, outcome.to, &"figure_font", &"figure_size", on.get_theme_color(outcome.tone))


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		chosen.emit(LEAVE)
