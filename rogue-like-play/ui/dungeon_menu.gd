class_name DungeonMenu
extends CanvasLayer

# The run's menu (Esc, or Start on a gamepad), opened from a fight and from
# the route map alike. It has no window: the place she stopped in stays in
# view, only darkened towards both sides, and the words are laid on it. At the
# left, the ways on in one column, the way back lit first and always in the
# same place, leaving the run set apart in red; over them where the run stands
# (its chapter, layer and difficulty step) and each curse she carries with what
# it does. At the lower right, where the fight's HUD keeps them, the boons
# taken (BuildEmblems), one told only when it is turned to. Left and right move
# between the two; the pointer takes the focus with it, so one thing is chosen
# at a time. The fight waits while it is open, its HUD put away. The
# settings are the hub's own page (HubSettings) over the dimmed field, so a
# change made here is the same change, stored the same way, and takes effect
# at once. Leaving goes through the area's confirmation, which says what is
# kept. Esc (B) steps back one level: from the help to the settings, from
# the settings to the menu, from the menu to the fight.

signal resumed
signal abort_requested
signal settings_changed

# Where things stand on the 1600x900 page: the column's left edge, the run's
# place and the keys at its ends, and [middle, height] of each way on.
const COLUMN_X := 104.0
const COLUMN_WIDTH := 460.0
const KEYS_AT := Vector2(COLUMN_X - 12.0, 816.0)
# The lines of where the run stands: the first one's foot, the first curse's,
# the step between curses, and the room before what goes with a line.
const PLACE_LINE := 132.0
const CURSE_LINE := 176.0
const CURSE_STEP := 34.0
const AFTER_GAP := 24.0
const WAYS := [[406.0, 84.0], [482.0, 62.0], [544.0, 62.0], [630.0, 62.0]]
# The boons' lower left corner, [emblem size, step, to a row], and how long
# the lines telling one are.
const BOONS_AT := Vector2(1012.0, 846.0)
const BOON_GRID := [46.0, 62.0, 8]
const NOTE_WIDTH := 480.0
# The question leaving asks, the same from a fight and from the map: what is
# kept (the echo) and what is not (the run's levels and boons).
const ABANDON_TITLE := "探索を中断しますか？"
const ABANDON_BODY := "この探索で得た残響は持ち帰れます。\nこの探索中のレベルと強化は失われます。"
const ABANDON_ACCEPT := "探索を中断する"
const ABANDON_CANCEL := "探索を続ける"
const SHADE := Color(0.01, 0.02, 0.03, 0.5)
# The dark the words stand on: [its room, from its left or its right edge,
# how deep].
const SIDES := [[Rect2(0, 0, 900, 900), false, 0.88], [Rect2(800, 0, 800, 900), true, 0.8]]
# The settings read as a page of their own, as dark as the inventory's shade.
const SETTINGS_SHADE := Color(0.01, 0.02, 0.03, 0.94)
# The settings page stands where the hub puts it: rows from near the screen's
# left edge, between the title and the key guide.
const PAGE_RECT := Rect2(40, 110, 1480, 700)
const EDGE := Vector2(40, 22)

var settings: GameSettings
# The run whose build is shown beside the menu; none shows no build.
var run: RunState
var menu: Control
# The boons taken, at the lower right.
var boons: BuildEmblems
var resume_button: CrestButton
var controls_button: CrestButton
var settings_button: CrestButton
var abort_button: CrestButton
var guide: KeyGuide
# What the first button says: back to the fight, or to the map.
var resume_caption := tr("戦いに戻る")
# Where the run stands, over the buttons: its lines are made anew on opening.
var state_box: Control
# The help was opened straight from the menu's controls button, so the way
# back from it leads to the menu and not to the settings.
var _help_direct := false
var settings_view: Control
var settings_page: HubSettings
var settings_guide: KeyGuide
var settings_title: Label
var _root: Control
var _shade: ColorRect


func _init() -> void:
	layer = 9


func _ready() -> void:
	_root = Control.new()
	_root.theme = preload("res://ui/theme/dungeon_theme.tres")
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_shade = ColorRect.new()
	_shade.color = SHADE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_shade)
	_build_menu()
	_build_settings()
	hide()


func _build_menu() -> void:
	menu = Control.new()
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(menu)
	for side: Array in SIDES:
		var fade := Gradient.new()
		fade.set_color(0, Color(SHADE, side[2]))
		fade.set_color(1, Color(SHADE, 0.0))
		var dark := GradientTexture2D.new()
		dark.gradient = fade
		dark.fill_from = Vector2.RIGHT if side[1] else Vector2.ZERO
		dark.fill_to = Vector2.ZERO if side[1] else Vector2.RIGHT
		var veil := TextureRect.new()
		veil.texture = dark
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		menu.add_child(veil)
		veil.position = side[0].position
		veil.size = side[0].size
	state_box = Control.new()
	state_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(state_box)
	resume_button = _way(resume_caption, resume, &"CrestReturn")
	controls_button = _way(tr("操作"), open_controls, &"CrestEntry")
	settings_button = _way(tr("設定"), open_settings, &"CrestEntry")
	abort_button = _way(tr("探索を中断する"), func(): abort_requested.emit(), &"CrestDanger")
	var ways: Array[Control] = [resume_button, controls_button, settings_button, abort_button]
	boons = BuildEmblems.new()
	boons.position = BOONS_AT
	boons.exit_side = SIDE_LEFT
	boons.pointer_chooses = true
	menu.add_child(boons)
	boons.home = resume_button
	boons.ways = ways
	for index in ways.size():
		var way := ways[index]
		way.position = Vector2(COLUMN_X, WAYS[index][0] - WAYS[index][1] * 0.5)
		way.size = Vector2(COLUMN_WIDTH, WAYS[index][1])
		way.focus_neighbor_top = ways[(index + ways.size() - 1) % ways.size()].get_path()
		way.focus_neighbor_bottom = ways[(index + 1) % ways.size()].get_path()
		way.focus_neighbor_left = way.get_path()
		# Left from the boons comes back to the way she left.
		way.focus_entered.connect(func():
			boons.home = way
			_show_keys())
	guide = KeyGuide.new()
	guide.position = KEYS_AT
	menu.add_child(guide)
	UIMotion.bind_buttons(menu)


# One of the ways on, its words laid straight on the picture.
func _way(words: String, action: Callable, role: StringName) -> CrestButton:
	var way := CrestButton.new()
	way.paired = true
	way.flush = true
	way.text = words
	way.theme_type_variation = role
	way.custom_minimum_size.y = 0.0
	way.pressed.connect(action)
	menu.add_child(way)
	return way


# The keys that work where the focus is.
func _show_keys() -> void:
	guide.clear_hints(0)
	if boons.focused():
		guide.add_hint("←", "◀", tr("メニューへ"))
	else:
		guide.add_hint("Enter", "A", tr("決定"))
		if not boons.cells.is_empty():
			guide.add_hint("→", "▶", tr("取った強化へ"))
	guide.add_hint("Esc", "B", resume_caption, back)


# Where the run stands: the chapter and the layer, the difficulty step, and
# every curse carried with what it does (the map names them only).
func _show_state() -> void:
	for child in state_box.get_children():
		child.free()
	if run == null or run.route == null:
		return
	var place := tr(run.route.chapter.display_name)
	place += tr("　ボス") if run.layer >= run.route.size() - 1 else tr("　第%d層") % (run.layer + 1)
	_state_line(PLACE_LINE, place, &"ResultPlace", tr("段階%d") % run.step if run.step > 0 else "", &"DescriptionLabel")
	for index in run.curses.size():
		var curse: Array = RunState.CURSES[run.curses[index]]
		_state_line(CURSE_LINE + index * CURSE_STEP, tr("呪い「%s」") % tr(curse[0]), &"NegativeLabel", tr(curse[1]), &"BodyLabel")


# A line of the run's state, and what goes with it after it, on one foot.
func _state_line(foot: float, words: String, role: StringName, after: String, after_role: StringName) -> void:
	var x := COLUMN_X
	for part: Array in [[words, role], [after, after_role]]:
		var label := Label.new()
		label.text = part[0]
		label.theme_type_variation = part[1]
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		state_box.add_child(label)
		label.size = BuildEmblems.extent(label)
		label.position = Vector2(x, foot - BuildEmblems.ascent(label))
		x += label.size.x + AFTER_GAP


func _show_boons() -> void:
	var entries: Array = []
	if run != null:
		for boon in run.build.owned():
			entries.append([boon, run.build.rank(boon.id)])
	boons.lay(entries, BOON_GRID, NOTE_WIDTH, run.build if run != null else null)
	for cell in boons.cells:
		cell.focus_entered.connect(_show_keys)


func _build_settings() -> void:
	settings_view = Control.new()
	settings_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(settings_view)
	settings_title = HubUI.label(settings_view, tr("設定"), &"TitleLabel")
	settings_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	settings_title.position = EDGE
	settings_page = HubSettings.new()
	settings_page.in_run = true
	settings_page.position = PAGE_RECT.position
	settings_page.size = PAGE_RECT.size
	settings_view.add_child(settings_page)
	settings_page.changed.connect(func(): settings_changed.emit())
	settings_page.help_opened.connect(_settings_hints)
	settings_page.help_close_requested.connect(back)
	settings_guide = KeyGuide.new()
	settings_view.add_child(settings_guide)
	settings_guide.position = Vector2(EDGE.x, 900 - EDGE.y - 40)
	_settings_hints()
	settings_view.hide()


func open() -> void:
	_shade.color = SHADE
	settings_view.hide()
	_help_direct = false
	_show_boons()
	_show_state()
	menu.show()
	show()
	resume_button.grab_focus()
	UIMotion.of(menu).appear(0.0, UIMotion.WINDOW_TIME)


func resume() -> void:
	settings_page.release_focus()
	hide()
	resumed.emit()


# The controls: the help's own page of them, straight from the menu.
func open_controls() -> void:
	open_settings()
	_help_direct = true
	settings_page.open_help(HubSettings.TOPIC_CONTROLS)
	_settings_hints()


func open_settings() -> void:
	_help_direct = false
	_shade.color = SETTINGS_SHADE
	menu.hide()
	settings_view.show()
	settings_page.refresh(settings)
	settings_page.focus_first()
	settings_page.play_entrance()
	_settings_hints()


func showing_settings() -> bool:
	return visible and settings_view.visible


# One level back: the help, then the settings, then the menu itself.
func back() -> void:
	if not visible:
		return
	if settings_view.visible:
		if settings_page.help_shown:
			settings_page.close_help()
			_settings_hints()
			if not _help_direct:
				return
		settings_view.hide()
		_shade.color = SHADE
		menu.show()
		(controls_button if _help_direct else settings_button).grab_focus()
		_help_direct = false
		return
	resume()


# Esc (B) and the menu's own key (Esc, Start) step back a level, as the keys
# under the menu say. A question open over the menu (leaving the game)
# answers first.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back()


# The hub's settings keys, behind the way back.
func _settings_hints() -> void:
	settings_title.text = tr("ヘルプ") if settings_page.help_shown else tr("設定")
	settings_guide.clear_hints(0)
	settings_guide.add_hint("Esc", "B", tr("戻る"), back)
	settings_guide.add_hint("↑ / ↓", "▲ / ▼", tr("項目"))
	if not settings_page.help_shown:
		settings_guide.add_hint("← / →", "◀ / ▶", tr("変更"))
		settings_guide.add_hint("Q / E", "LB / RB", tr("分類"))
