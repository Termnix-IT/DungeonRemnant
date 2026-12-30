class_name HelpView
extends Control

# The help, for looking up what was forgotten: every topic in one column down
# the left, as the settings are (HubSettings), with the keys of the device in
# use at the end of its row. Only the row under the cursor is lit and large.
# The whole screen behind the column is what the topic is about: the fight
# itself doing it (a FightStage), or the place it belongs to. At the foot
# stand its numbers, read from the game's own data, and one line at the most.
#
# Up and down (and the wheel) go through the list; Q / E are not used to move,
# being keys the list tells of. Enter plays the fight shown again. The pointer
# chooses a row by resting on it or clicking. From the base, T (Y) goes to the
# practice ground for the moves. Closing is whoever shows the help's: its Esc
# (B), or a click on the close among the keys at the foot (close_requested).
#
# The view is one focusable control that fills the screen and draws itself in
# a design space of 1600x900 scaled to its rect, in the colours and faces of
# the theme's SettingsStage type. The keys at the foot are KeyGuides.

# The close among the keys was clicked.
signal close_requested
# The practice ground was asked for from one of the moves.
signal practice_requested

const DESIGN := Vector2(1600.0, 900.0)
const HERO := preload("res://data/hero/mio.tres")
# The topic it opens at.
const FIRST := &"move"
# The topics in order: [id, name, group, keys, a gamepad's buttons, the line
# told]. The id is also the scene of StageScenes that shows it, but for those
# in PLACES.
const TOPICS := [
	[&"move", "移動", 0, ["WASD"], ["左スティック"], ""],
	[&"strike", "攻撃と連撃", 0, ["左クリック"], ["X / RT"], "続けて押すと連撃になる。締めの一撃は、剣と槍が3段目、大槌が2段目"],
	[&"charge", "溜め攻撃", 0, ["左クリック長押し"], ["X / RT", "長押し"], "溜まるまで押し続け、離すと周囲をまとめて攻撃する"],
	[&"dash", "回避と反撃", 0, ["Space"], ["A / RB"], "攻撃が当たる直前にかわすと金の残像が出る。すぐに攻撃すると反撃になる"],
	[&"skill", "スキル", 0, ["Q", "E"], ["Y", "B"], "一度使うと、再び使えるまでしばらく時間がかかる"],
	[&"special", "必殺技", 0, ["R"], ["LB"], "攻撃を当てたり、敵を倒したり、傷を負ったりするとゲージが溜まる。満ちたら放てる"],
	[&"shock", "感電", 1, [], [], "敵を感電させる強化を持っていると、連鎖雷と放電が強化の候補に出る"],
	[&"burn", "燃焼", 1, [], [], "敵を燃やす強化を持っていると、燃え移りが強化の候補に出る"],
	[&"shards", "レベルアップ", 1, ["1 / 2 / 3"], ["◀ / ▶", "A"], "残響のかけらを集めるとレベルが上がり、強化を1つ選べる"],
	[&"elite", "精鋭の加護", 1, [], [], "エリアで最初の精鋭を倒すと、次の強化を1回だけ引き直せる"],
	[&"echo", "持ち帰るもの", 2, [], [], "残響は、踏破・敗北・中断のどれでもすべて持ち帰れる。レベルと強化は残らない"],
	[&"curse", "呪い", 2, [], [], "呪いは探索が終わるまで残るが、第4章の浄めの泉で解ける"],
	[&"steps", "難易度の段階", 2, [], [], "最後の章を踏破すると、最初の段階が開く"],
]
# The moves, which the practice ground is offered with.
const MOVES := 0
# The topics shown by a place: a painting, or (null) an event's own place.
const PLACES := {
	&"echo": preload("res://art/hub/lobby_hall.png"),
	&"curse": null,
	&"steps": preload("res://art/hub/gale_woods.png"),
}
# Where the event's object stands, clear of the column and the words.
const PLACE_X := 1240.0
# How many world px of the fight are seen across, and how far its middle is
# from the room's, so that it stands clear of the column.
const VIEW := 860.0
const LOOK := Vector2(-120.0, 40.0)
const DUSK := 0.35
# The stage runs this far past the screen, so that its soft edge is never seen.
const BLEED := 4.0
# What is behind the column waits for the cursor to rest this long, so that
# passing over a row builds nothing; and a place comes and goes in this long.
const WAIT := 0.12
const PLACE_TIME := 0.3
# The dark the column stands in: how much of the screen it covers whole, and
# how much more it takes to be gone; and the one the words at the foot stand
# in, from this height down.
const SHADE_WHOLE := 0.3
const SHADE_FALL := 0.24
const SHADE := 0.92
const FOOT_TOP := 0.6
const FOOT_SHADE := 0.96
# The title, the column, a row's height, the room between two groups, and the
# line the words stand on and the one under the row chosen (from its top).
const TITLE := Vector2(40.0, 57.0)
const LIST := Rect2(96.0, 122.0, 380.0, 660.0)
const ROW := 46.0
const GROUP_GAP := 28.0
const BASE := 31.0
const LINE := 43.0
# The words at the foot: where they start, how wide they run, the line the
# last of them stands on, and the room between two of the numbers.
const TOLD := Vector2(640.0, 806.0)
const TOLD_WIDTH := 900.0
const TOLD_LEADING := 30.0
const NUMBERS_OVER := 42.0
const NUMBER_GAP := 44.0
const UNIT_GAP := 6.0
const OUTLINE := 5
const OUTLINE_SHADE := 0.75
const GUIDE_EDGE := Vector2(40.0, 16.0)
const GUIDE_TALL := 44.0
const MOVE_TIME := UIMotion.SELECT_TIME

# The topic under the cursor, by its id and its place in the list.
var topic: StringName:
	get:
		return TOPICS[at][0]
var at := 0
# Whether the practice ground can be gone to from here (not in a run).
var allows_practice := true:
	set(value):
		allows_practice = value
		_tell_keys()
var stage: FightStage
# The places now seen, coming or going, by their topic.
var places: Dictionary[StringName, Control] = {}
var close_hint: Button
var practice_hint: Button
var _guide: KeyGuide
var _side: KeyGuide
# The topic that is behind the column now.
var _shown: StringName = &""
var _clock := 0.0
var _kicks := {}
var _hover := -1
# The row the pointer rests on and since when.
var _rest := -1
var _rest_since := 0.0
var _origin := Vector2.ZERO
var _zoom := 1.0
var _quiet := true


func _ready() -> void:
	theme_type_variation = &"SettingsStage"
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var night := ColorRect.new()
	night.color = _colour(&"veil")
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	night.show_behind_parent = true
	add_child(night)
	night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage = FightStage.new()
	stage.name = "Demo"
	stage.show_behind_parent = true
	stage.dissolves = true
	stage.hide()
	add_child(stage)
	stage.flood(DUSK)
	_guide = _add_guide()
	close_hint = _guide.add_hint("Esc", "B", "戻る", func(): close_requested.emit())
	_side = _add_guide()
	_side.alignment = BoxContainer.ALIGNMENT_END
	practice_hint = _side.add_hint("T", "Y", "練習場で試す", func(): practice_requested.emit())
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			_clear())
	resized.connect(_fit)
	theme_changed.connect(_fit)
	_fit()
	_tell_keys()


# A line of keys along the foot of the screen.
func _add_guide() -> KeyGuide:
	var guide := KeyGuide.new()
	add_child(guide)
	guide.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	guide.offset_left = GUIDE_EDGE.x
	guide.offset_right = -GUIDE_EDGE.x
	guide.offset_bottom = -GUIDE_EDGE.y
	guide.offset_top = -GUIDE_EDGE.y - GUIDE_TALL
	return guide


# Places the design space in the rect, and what is behind it over the screen.
func _fit() -> void:
	if stage == null or size.x <= 0.0 or size.y <= 0.0:
		return
	_zoom = minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_origin = ((size - DESIGN * _zoom) * 0.5).round()
	stage.position = -Vector2.ONE * BLEED
	stage.size = size + Vector2.ONE * BLEED * 2.0
	for id in places:
		_fit_place(places[id])
	queue_redraw()


# --- The topics ---

static func index_of(id: StringName) -> int:
	for index in TOPICS.size():
		if TOPICS[index][0] == id:
			return index
	return 0


# Whether a topic is shown by the fight.
static func shows_fight(id: StringName) -> bool:
	return not PLACES.has(id)


# A topic's numbers, each [number, what it counts], as the game's data has
# them.
static func numbers_of(id: StringName) -> Array:
	match id:
		&"dash":
			return [["%.1f" % HERO.counter_window, "秒以内に攻撃"]]
		&"shock":
			return [["−%d" % roundi(Status.SHOCK_SLOW * 100.0), "%　歩く速さ"], ["%d" % roundi(Status.duration(Status.SHOCK)), "秒続く"]]
		&"burn":
			return [["%d" % roundi(Status.BURN_SHARE * 100.0), "%　燃やした一撃のダメージ、0.5秒ごと"], ["%d" % roundi(Status.duration(Status.BURN)), "秒続く"]]
		&"curse":
			return [["+%d" % roundi(RunState.CURSE_ECHO * 100.0), "%　呪い1つごとの残響"]]
		&"steps":
			return [["+%d" % roundi(DifficultySteps.ALL[0].echo * 100.0), "%　1段階ごとの残響"]]
	return []


# The keys a topic's row ends with, on the device in use.
func keys_of(index: int) -> String:
	var keys := PackedStringArray()
	for key: String in TOPICS[index][4 if _guide.pad else 3]:
		keys.append(tr(key))
	return "  ".join(keys)


# Opens the help at a topic, with the focus on it.
func open(id: StringName) -> void:
	at = index_of(id)
	_rest = -1
	_quiet = true
	_kick(&"open")
	_kick(&"move")
	grab_focus()
	_tell_keys()
	_put_on()


# Moves the cursor to a row.
func choose(index: int) -> void:
	var to := clampi(index, 0, TOPICS.size() - 1)
	if to == at:
		return
	at = to
	_kick(&"move")
	if not _quiet and is_visible_in_tree():
		GameAudio.play(self, &"ui_move", -22.0)
	_tell_keys()
	queue_redraw()


# Plays the fight shown again from its start.
func replay() -> void:
	if stage.playing() and _shown == topic:
		stage.replay()


# The keys that do something for the topic under the cursor.
func _tell_keys() -> void:
	if _guide == null:
		return
	_guide.clear_hints()
	if shows_fight(topic):
		_guide.add_hint("Enter", "A", "もう一度見る", replay)
	practice_hint.visible = _offers_practice()


func _offers_practice() -> bool:
	return allows_practice and TOPICS[at][2] == MOVES


# --- Behind the column ---

# What is behind the column follows the cursor once it rests, and stops with
# the page.
func _show_topic(delta: float) -> void:
	if _shown != topic and _since(&"move") >= WAIT:
		_put_on()
	# A place comes over what was there, which goes once it is covered; the
	# fight is there at once, under the place that goes.
	var front: Control = places.get(_shown)
	if front != null and front.modulate.a < 1.0:
		front.modulate.a = move_toward(front.modulate.a, 1.0, delta / PLACE_TIME)
		if front.modulate.a < 1.0:
			return
		stage.hide()
		stage.halt()
	for id: StringName in places.keys():
		if id == _shown:
			continue
		var place := places[id]
		place.modulate.a = 0.0 if front != null else move_toward(place.modulate.a, 0.0, delta / PLACE_TIME)
		if place.modulate.a <= 0.0:
			places.erase(id)
			place.queue_free()


func _put_on() -> void:
	if not is_visible_in_tree():
		return
	var opening := _shown == &""
	_shown = topic
	if shows_fight(topic):
		stage.show()
		stage.show_scene(StageScenes.scene(topic), 0, VIEW, LOOK)
		return
	if not places.has(topic):
		var place := _build_place(topic)
		place.modulate.a = 1.0 if opening else 0.0
		places[topic] = place
	# Over the other places, under the keys.
	move_child(places[topic], _guide.get_index() - 1)


func _clear() -> void:
	_shown = &""
	stage.hide()
	stage.halt()
	for id: StringName in places:
		places[id].queue_free()
	places.clear()


func _build_place(id: StringName) -> Control:
	var painting: Texture2D = PLACES[id]
	var place: Control
	if painting == null:
		# An event's place is drawn in a space of its own.
		place = Control.new()
		place.add_child(EventScene.new(id, PLACE_X))
	else:
		var picture := TextureRect.new()
		picture.texture = painting
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		place = picture
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.show_behind_parent = true
	add_child(place)
	_fit_place(place)
	return place


func _fit_place(place: Control) -> void:
	if place is TextureRect:
		place.size = size
		return
	place.scale = Vector2.ONE * maxf(size.x / DESIGN.x, size.y / DESIGN.y)
	place.position = (size - DESIGN * place.scale) * 0.5


# --- Clock ---

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_quiet = false
	_clock += delta
	# As in the lobby and the settings, resting the pointer on a row chooses it.
	if _rest >= 0 and _rest != at and _clock - _rest_since >= HubLobby.HOVER_INTENT:
		choose(_rest)
	_show_topic(delta)
	queue_redraw()


func _kick(what: StringName) -> void:
	_kicks[what] = _clock


func _since(what: StringName) -> float:
	return _clock - float(_kicks.get(what, -1000.0))


func _eased(what: StringName, time: float) -> float:
	var share := clampf(_since(what) / time, 0.0, 1.0)
	return 1.0 - pow(1.0 - share, 3.0)


# --- Input ---

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = row_at(event.position)
		if _hover != _rest:
			_rest = _hover
			_rest_since = _clock
		return
	if event is InputEventMouseButton:
		if not event.pressed:
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				grab_focus()
				var row := row_at(event.position)
				if row == at:
					replay()
				elif row >= 0:
					choose(row)
			MOUSE_BUTTON_WHEEL_UP:
				choose(at - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				choose(at + 1)
			_:
				return
		accept_event()
		return
	var handled := true
	if event.is_action_pressed(&"ui_up", true):
		choose(at - 1)
	elif event.is_action_pressed(&"ui_down", true):
		choose(at + 1)
	elif event.is_action_pressed(&"ui_accept"):
		replay()
	elif event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true):
		# Nothing lies beside the list: the focus stays on it.
		pass
	elif _pressed(event, KEY_T, JOY_BUTTON_Y):
		if _offers_practice():
			practice_requested.emit()
	else:
		handled = false
	if handled:
		accept_event()


func _pressed(event: InputEvent, key: Key, button: int) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and event.keycode == key
	return event is InputEventJoypadButton and event.pressed and event.button_index == button


# The row at a point of the view (-1 for none).
func row_at(point: Vector2) -> int:
	var spot := (point - _origin) / _zoom
	for index in TOPICS.size():
		if row_rect(index).has_point(spot):
			return index
	return -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = -1
		_rest = -1


# --- Layout ---

static func row_rect(index: int) -> Rect2:
	return Rect2(LIST.position.x, LIST.position.y + index * ROW + int(TOPICS[index][2]) * GROUP_GAP, LIST.size.x, ROW)


func _colour(item: StringName, share := 1.0) -> Color:
	var colour := get_theme_color(item)
	return Color(colour, colour.a * share)


func _face(item: StringName) -> Font:
	return get_theme_font(item)


func _size(item: StringName) -> int:
	return get_theme_font_size(item)


func _width(words: String, face: StringName, size: StringName) -> float:
	return _face(face).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(size)).x


# A topic's line, broken to the room it has.
func lines_of(index: int) -> PackedStringArray:
	var lines := PackedStringArray()
	var words: String = TOPICS[index][5]
	if words.is_empty():
		return lines
	var told := TextParagraph.new()
	told.width = TOLD_WIDTH
	told.break_flags = TextServer.BREAK_MANDATORY | (TextServer.BREAK_GRAPHEME_BOUND if TranslationServer.get_locale().begins_with("ja") else TextServer.BREAK_WORD_BOUND)
	words = tr(words)
	told.add_string(words, _face(&"font"), _size(&"row_size"))
	for line in told.get_line_count():
		var span := told.get_line_range(line)
		lines.append(words.substr(span.x, span.y - span.x).strip_edges())
	return lines


# How wide a topic's numbers run with what they count.
func numbers_width(index: int) -> float:
	var wide := 0.0
	for number: Array in numbers_of(TOPICS[index][0]):
		wide += _width(number[0], &"title_font", &"number_size") + UNIT_GAP + _width(tr(number[1]), &"font", &"row_size") + NUMBER_GAP
	return maxf(0.0, wide - NUMBER_GAP)


# --- Drawing ---

func _words(spot: Vector2, words: String, face: StringName, size: StringName, colour: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(_face(face), spot, words, align, width, _size(size), colour)


# Words over the picture itself, with a thin dark round them.
func _told(spot: Vector2, words: String, face: StringName, size: StringName, colour: Color) -> void:
	draw_string_outline(_face(face), spot, words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size(size), OUTLINE, _colour(&"veil", OUTLINE_SHADE * colour.a))
	_words(spot, words, face, size, colour)


func _draw() -> void:
	var dark := _colour(&"veil", SHADE)
	var clear := _colour(&"veil", 0.0)
	var whole := size.x * SHADE_WHOLE
	draw_rect(Rect2(0.0, 0.0, whole, size.y), dark)
	HubUI.fall(self, Rect2(whole, 0.0, size.x * SHADE_FALL, size.y), dark, clear)
	HubUI.fall(self, Rect2(0.0, size.y * FOOT_TOP, size.x, size.y * (1.0 - FOOT_TOP)), clear, _colour(&"veil", FOOT_SHADE), true)
	draw_set_transform(_origin, 0.0, Vector2.ONE * _zoom)
	_words(TITLE, tr("ヘルプ"), &"title_font", &"title_size", _colour(&"pale"))
	for index in TOPICS.size():
		# The rows arrive top first as the page opens.
		var arrived := clampf((_since(&"open") - UIMotion.ROW_STAGGER * index) / UIMotion.ROW_TIME, 0.0, 1.0)
		_draw_row(index, row_rect(index), 1.0 - pow(1.0 - arrived, 3.0))
	_draw_told(_eased(&"move", UIMotion.GOLD_TIME))
	draw_set_transform(Vector2.ZERO)


func _draw_row(index: int, rect: Rect2, come: float) -> void:
	var lit := index == at
	var ink := _colour(&"pale" if _hover == index else &"dim", come)
	if lit:
		ink = ink.lerp(_colour(&"gold", come), _eased(&"move", MOVE_TIME))
	var base := rect.position.y + BASE
	_words(Vector2(rect.position.x, base), tr(TOPICS[index][1]), &"title_font" if lit else &"font", &"lit_size" if lit else &"row_size", ink)
	_words(Vector2(rect.position.x, base), keys_of(index), &"font", &"row_size", ink, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x)
	if lit:
		var line := rect.position.y + LINE
		HubUI.trail(self, Vector2(rect.position.x, line), Vector2(rect.position.x + rect.size.x * _eased(&"move", MOVE_TIME), line), Color(ink, ink.a * 0.9))


# The topic's numbers, and its line under them.
func _draw_told(come: float) -> void:
	var lines := lines_of(at)
	var y := TOLD.y - TOLD_LEADING * maxi(0, lines.size() - 1)
	var x := TOLD.x
	for number: Array in numbers_of(topic):
		var spot := Vector2(x, y - NUMBERS_OVER)
		_told(spot, number[0], &"title_font", &"number_size", _colour(&"pale", come))
		spot.x += _width(number[0], &"title_font", &"number_size") + UNIT_GAP
		_told(spot, tr(number[1]), &"font", &"row_size", _colour(&"dim", come))
		x = spot.x + _width(tr(number[1]), &"font", &"row_size") + NUMBER_GAP
	for line in lines:
		_told(Vector2(TOLD.x, y), line, &"font", &"row_size", _colour(&"pale", come))
		y += TOLD_LEADING
