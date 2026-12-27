class_name MetaUpgradePage
extends Control

# The lasting upgrades (MetaProgress.UPGRADES): the tree they form at the
# left, spreading from the lantern to all four sides and seen through a window
# that moves over it (UpgradeTree), and the chosen one in full at the right.
#
# The panel at the right is the chosen upgrade in full: what it teaches shown
# in use (a FightStage: the fight's own hero, foes and effects), or its emblem
# and gems; its name; its figure now, small, and next, large; what it does,
# unless that only says the figure again; and the one action, a crest button
# (CrestButton) with the price, that asks to buy (buy_requested; the hub
# saves, then calls present_purchase). Enter (A) asks the same. Where there is
# nothing to buy, the button's place says why: how much echo is missing, which
# upgrade comes first, or that it is held.
#
# The arrows go to the upgrade that lies that way (UpgradeTree.neighbour),
# Q/E (LB/RB) to the next branch round the lantern, C (Y) back to the lantern;
# the view goes with them. The pointer chooses an upgrade by clicking it or a
# branch by its name, and buys only by the button.
# Dragging the tree, the right stick or the wheel (up and down; sideways with
# Shift) looks round without choosing. The page opens on the upgrade nearest
# the lantern that the echo can buy.
#
# The page is one focusable control that draws the panel in a
# design space of 1520x686 scaled to its rect, in the theme's Loadout type,
# which it shares with the status page; its dark ground covers the whole
# screen, behind the hub's title and keys, and so does the tree's window up to
# the panel. The button is a node laid over the panel.

signal buy_requested(id: StringName)
# What Enter does has changed: another upgrade, or the echo held.
signal view_changed

const State = UpgradeTree.State
const MEDAL: Texture2D = preload("res://art/hub/lobby/icon_upgrade.png")
const DESIGN := Vector2(1520.0, 686.0)
# The ground runs this far past the screen's edges, to cover it as the page
# slides in.
const GROUND_MARGIN := 240.0
# The tree's window ends here, before the panel; how deep the dark lies over
# each of its edges (left, top, right, bottom), and how much of the top is
# wholly dark, under the hub's title.
const WINDOW_END := 1072.0
const DARK := [60.0, 116.0, 70.0, 116.0]
const DARK_TOP := 0.6
# How fast the right stick draws the view, and how far a turn of the wheel.
# The pointer has to move this far before it draws the tree and not a click.
const STICK_SPEED := 1100.0
const WHEEL_STEP := 130.0
const DRAG_START := 6.0
# A drag let go runs on for this long at its speed.
const DRAG_RUN := 0.12
# The gems of the ranks in the panel.
const PANEL_GEM := 26.0
const PANEL := Rect2(1080.0, 0.0, 432.0, 640.0)
# The window what an upgrade teaches is shown in use through, and how much
# less of the ground it shows than the status page's wide one.
const STAGE := Rect2(1080.0, 4.0, 432.0, 292.0)
const STAGE_SHARE := 0.8
const STAGE_LOOK := Vector2(0.0, -14.0)
# The cursor rests this long on an upgrade before it is shown, so a run across
# the tree builds no fight it will not show.
const WATCH_WAIT := 0.12
# In that window's place for one that raises a figure: its emblem, over its
# gems.
const EMBLEM := Vector2(1296.0, 136.0)
const EMBLEM_SIZE := 88.0
const NAME_LINE := 350.0
const FIGURE_LINE := 402.0
const NOTE_DROP := 44.0
const NOTE_STEP := 30.0
# The button's room: a crest button is 84 tall, its words in the middle.
const BUTTON := Rect2(1080.0, 536.0, 432.0, 84.0)
const MOMENT_TIME := UpgradeTree.MOMENT_TIME
const MOVE_TIME := UpgradeTree.MOVE_TIME
const REFUSE_TIME := 0.3

var meta: MetaProgress
var selected: StringName:
	get:
		return tree.selected
	set(id):
		tree.selected = id
# What the panel tells of the chosen upgrade: {id, name, part, rank, ranks,
# figure, note, waits, wanted, price, missing, state}. `wanted` is the first
# one missing on the way to one that waits, `waits` the words for it.
var told := {}
var buy_button: CrestButton
var stage: FightStage
var tree: UpgradeTree
var _ground: ColorRect
# What the stage shows ("thing/weapon"), and the wait before it does.
var _watched := ""
var _watch_wait := 0.0
var _act := ""
var _clock := 0.0
var _kicks := {}
var _origin := Vector2.ZERO
var _zoom := 1.0
var _quiet := true
# Where the pointer is on the page (INF off it).
var _pointer := Vector2.INF
# The tree held by the pointer: from where, whether it has been drawn from
# there, and how fast.
var _held := false
var _held_at := Vector2.ZERO
var _drawn := false
var _drag_speed := Vector2.ZERO


func _ready() -> void:
	theme_type_variation = &"Loadout"
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ground = ColorRect.new()
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.show_behind_parent = true
	add_child(_ground)
	# Under the page's own drawing, over the ground.
	tree = UpgradeTree.new()
	tree.name = "Tree"
	tree.show_behind_parent = true
	add_child(tree)
	stage = FightStage.new()
	stage.name = "InUse"
	stage.show_behind_parent = true
	stage.hide()
	add_child(stage)
	# Buying is this screen's moment: the crest with the lobby's medallion for
	# it. The focus stays on the tree, so Enter there and the button are one.
	var button := CrestButton.new()
	button.name = "Buy"
	button.medal = MEDAL
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(request_buy)
	# It is what Enter does, so it stays lit with the focus on the tree.
	button.mouse_exited.connect(_light_button)
	add_child(button)
	buy_button = button
	UIMotion.bind_buttons(self)
	resized.connect(_fit)
	theme_changed.connect(_fit)
	visibility_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit.call_deferred)
	_fit()


# Places the design space in the rect, and the ground and the button with it.
func _fit() -> void:
	if _ground == null or size.x <= 0.0 or size.y <= 0.0:
		return
	_zoom = minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_origin = ((size - DESIGN * _zoom) * 0.5).round()
	stage.position = _origin + STAGE.position * _zoom
	stage.size = STAGE.size * _zoom
	# The ground covers the screen, wherever in it the page stands.
	var screen := Rect2(Vector2.ZERO, size)
	if is_inside_tree():
		screen = get_global_transform().affine_inverse() * get_viewport_rect()
	_ground.position = screen.position - Vector2.ONE * GROUND_MARGIN
	_ground.size = screen.size + Vector2.ONE * GROUND_MARGIN * 2.0
	_ground.color = get_theme_color(&"sky_deep")
	# The tree's window: the screen's whole height, up to the panel.
	tree.position = screen.position
	tree.size = Vector2(_origin.x + WINDOW_END * _zoom - screen.position.x, screen.size.y)
	tree.zoom = _zoom
	buy_button.position = _origin + BUTTON.position * _zoom
	buy_button.size = BUTTON.size * _zoom
	queue_redraw()


# --- The chosen upgrade ---

func branches() -> Array[StringName]:
	return UpgradeLayout.branches(tree.upgrades)


func refresh(current: MetaProgress) -> void:
	meta = current
	tree.refresh(meta)
	_tell()
	queue_redraw()


# The first upgrade missing on the way from the lantern to one that waits.
func wanted_for(id: StringName) -> StringName:
	var missing: StringName = &""
	var at := MetaProgress.find(MetaProgress.find(id).parent)
	while at != null and meta.rank(at.id) == 0:
		missing = at.id
		at = MetaProgress.find(at.parent)
	return missing


# The panel and the button for the chosen upgrade.
func _tell() -> void:
	var upgrade := MetaProgress.find(selected)
	if meta == null or upgrade == null or buy_button == null:
		return
	var rank := meta.rank(upgrade.id)
	var price := upgrade.price(rank)
	var wanted := wanted_for(upgrade.id)
	var taught := _taught(upgrade)
	var note := tr(taught.description) if taught != null else tr(upgrade.description)
	told = {
		id = upgrade.id, name = tr(upgrade.display_name), part = tr(UpgradeTree.BRANCH_NAMES.get(upgrade.branch, "")),
		rank = rank, ranks = upgrade.max_rank(), figure = upgrade.figure_parts(rank),
		# A description that only says the figure again is left off.
		note = "" if upgrade.description_restates_figure(rank) else note,
		waits = tr("先に「%s」を習得") % tr(MetaProgress.find(wanted).display_name) if not wanted.is_empty() else "", wanted = wanted,
		price = price, missing = maxi(0, price - meta.echo) if price >= 0 else 0,
		state = tree.state_of(upgrade.id),
	}
	tree.wanted = wanted
	var act := action()
	buy_button.visible = not act.is_empty()
	buy_button.disabled = act.is_empty()
	if not act.is_empty():
		buy_button.text = act
		buy_button.aside = tr("残響 %s") % UIFormat.amount(price)
	_light_button()
	_call_watch(upgrade, taught)
	if act != _act:
		_act = act
		view_changed.emit()


func _light_button() -> void:
	UIMotion.of(buy_button).stand(buy_button.visible)


# What Enter does to the chosen upgrade ("" where it does nothing).
func action() -> String:
	if told.is_empty() or told.state != State.BUY:
		return ""
	return tr("習得") if told.rank == 0 else tr("強化")


# What an upgrade teaches: a Moveset, a SkillData or a SpecialData, or null
# for one that raises a figure.
func _taught(upgrade: MetaUpgrade) -> Resource:
	if upgrade.grants.is_empty():
		return null
	var weapon := MetaProgress.find_weapon(upgrade.grants)
	if weapon != null:
		return weapon
	var skill := MetaProgress.find_skill(upgrade.grants)
	return skill if skill != null else MetaProgress.find_special(upgrade.grants)


# Whether she carries what an upgrade teaches.
func _carried(upgrade: MetaUpgrade) -> bool:
	return upgrade.grants in [meta.equipped_weapon().id, meta.special] or meta.slot_of(upgrade.grants) >= 0


# Has the stage show what the chosen upgrade teaches, once the cursor rests.
func _call_watch(upgrade: MetaUpgrade, taught: Resource) -> void:
	var wanted := "%s/%s" % [upgrade.grants, meta.weapon] if taught != null else ""
	if wanted == _watched:
		return
	_watched = wanted
	if wanted.is_empty():
		stage.halt()
		stage.hide()
		return
	_watch_wait = WATCH_WAIT


func _watch() -> void:
	var shown := StageScenes.gear(MetaProgress.find(selected).grants, meta.equipped_weapon())
	stage.show()
	stage.show_scene(shown[0], 0, shown[1] * STAGE_SHARE, STAGE_LOOK)
	_kick(&"watch")


# Moves the cursor to an upgrade.
func choose(id: StringName) -> void:
	if not tree.places.has(id) or id == selected:
		return
	tree.choose(id)
	_tell()
	_kick(&"move")
	_sound(&"ui_move")
	queue_redraw()


func step(direction: Vector2) -> void:
	choose(tree.neighbour(direction))


# Goes to the next branch's first upgrade (the previous with -1).
func turn(by: int) -> void:
	var order := branches()
	var at := order.find(MetaProgress.find(selected).branch)
	choose(tree.first_of(order[posmod(at + by, order.size()) if at >= 0 else (0 if by > 0 else order.size() - 1)]))


# C (Y): back to the lantern.
func return_to_root() -> void:
	choose(MetaProgress.ROOT)
	tree.centre()


# Enter (A) and the button: asks to buy the chosen upgrade's next rank.
func request_buy() -> void:
	if meta != null and meta.can_buy(selected):
		buy_requested.emit(selected)
	else:
		_kick(&"refuse")
		GameAudio.play(self, &"ui_deny", -18.0)


# After a purchase has been saved: the upgrade's moment.
func present_purchase(id: StringName) -> void:
	if tree.places.has(id):
		tree.present_purchase(id)


# Opening the page: on the upgrade nearest the lantern that the echo can buy,
# or where the cursor was, when it can buy none.
func focus_first() -> void:
	_quiet = true
	var nearest: StringName = &""
	for upgrade in MetaProgress.UPGRADES:
		if tree.state_of(upgrade.id) == State.BUY and (nearest.is_empty() or (tree.places[upgrade.id] as Vector2).length() < (tree.places[nearest] as Vector2).length() - 0.5):
			nearest = upgrade.id
	if not nearest.is_empty():
		choose(nearest)
	tree.follow(true)
	grab_focus()


# The upgrades come out from the lantern outward.
func play_entrance() -> void:
	tree.play_entrance()


func _sound(cue: StringName) -> void:
	if not _quiet and is_visible_in_tree():
		GameAudio.play(self, cue, -22.0)


# --- Clock ---

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_quiet = false
	_clock += delta
	if _watch_wait > 0.0:
		_watch_wait -= delta
		if _watch_wait <= 0.0 and not _watched.is_empty():
			_watch()
	tree.lit = has_focus()
	tree.hovered = tree.upgrade_at(_pointer - tree.position) if not _held else &""
	var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
	if stick != Vector2.ZERO and has_focus():
		tree.pan(stick * STICK_SPEED * _zoom * delta)
	stage.modulate.a = _eased(&"watch", UIMotion.ENTER_TIME)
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
		_point(event)
		return
	if event is InputEventMouseButton:
		_click(event)
		return
	var handled := true
	if event.is_action_pressed(&"ui_left", true):
		step(Vector2.LEFT)
	elif event.is_action_pressed(&"ui_right", true):
		step(Vector2.RIGHT)
	elif event.is_action_pressed(&"ui_up", true):
		step(Vector2.UP)
	elif event.is_action_pressed(&"ui_down", true):
		step(Vector2.DOWN)
	elif event.is_action_pressed(&"ui_accept"):
		request_buy()
	elif _pressed(event, KEY_Q, JOY_BUTTON_LEFT_SHOULDER):
		turn(-1)
	elif _pressed(event, KEY_E, JOY_BUTTON_RIGHT_SHOULDER):
		turn(1)
	elif _pressed(event, KEY_C, JOY_BUTTON_Y):
		return_to_root()
	else:
		handled = false
	if handled:
		accept_event()


func _pressed(event: InputEvent, key: Key, button: int) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and event.keycode == key
	return event is InputEventJoypadButton and event.pressed and event.button_index == button


func _point(event: InputEventMouseMotion) -> void:
	_pointer = event.position
	if _held:
		if not _drawn and event.position.distance_to(_held_at) >= DRAG_START:
			_drawn = true
			mouse_default_cursor_shape = Control.CURSOR_DRAG
		if _drawn:
			tree.pan(-event.relative)
			_drag_speed = event.velocity


# A press takes hold of the tree; let go where it was, it was a click.
func _click(event: InputEventMouseButton) -> void:
	var onward := 1.0 if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT] else -1.0
	match event.button_index:
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				grab_focus()
				_held = true
				_held_at = event.position
				_drawn = false
				_drag_speed = Vector2.ZERO
			elif _held:
				_let_go()
				if not _drawn and event.button_index == MOUSE_BUTTON_LEFT:
					_press(event.position)
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				tree.pan((Vector2.RIGHT if event.shift_pressed else Vector2.DOWN) * onward * WHEEL_STEP * _zoom)
		MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT:
			if event.pressed:
				tree.pan(Vector2.RIGHT * onward * WHEEL_STEP * _zoom)
		_:
			return
	accept_event()


func _let_go() -> void:
	_held = false
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	if _drawn:
		tree.pan(-_drag_speed * DRAG_RUN)


# A click: a branch's name goes to its first upgrade, an upgrade is chosen.
func _press(at: Vector2) -> void:
	var branch := tree.branch_at(at - tree.position)
	choose(tree.first_of(branch) if not branch.is_empty() else tree.upgrade_at(at - tree.position))


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_pointer = Vector2.INF
	elif what == NOTIFICATION_VISIBILITY_CHANGED and _held:
		_held = false
		mouse_default_cursor_shape = Control.CURSOR_ARROW


# --- Drawing ---

func _colour(item: StringName, share := 1.0) -> Color:
	var colour := get_theme_color(item)
	return Color(colour, colour.a * share)


func _face(item: StringName) -> Font:
	return get_theme_font(item)


func _size(item: StringName) -> int:
	return get_theme_font_size(item)


func _words(at: Vector2, words: String, face: StringName, size: StringName, colour: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(_face(face), at, words, align, width, _size(size), colour)


func _width(words: String, face: StringName, size: StringName) -> float:
	return _face(face).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(size)).x


func _draw() -> void:
	if meta == null or told.is_empty():
		return
	_draw_dark()
	draw_set_transform(_origin, 0.0, Vector2.ONE * _zoom)
	_draw_panel()
	draw_set_transform(Vector2.ZERO)


# The dark over the edges of the tree's window: the tree goes on into it.
func _draw_dark() -> void:
	var whole := _ground.color
	var clear := Color(whole, 0.0)
	var room := Rect2(tree.position, tree.size)
	var deep := DARK.map(func(depth: float) -> float: return depth * _zoom)
	var top: float = deep[1] * DARK_TOP
	draw_rect(Rect2(room.position, Vector2(room.size.x, top)), whole)
	_fade(Rect2(room.position + Vector2(0.0, top), Vector2(room.size.x, deep[1] - top)), [whole, whole, clear, clear])
	_fade(Rect2(room.position.x, room.end.y - deep[3], room.size.x, deep[3]), [clear, clear, whole, whole])
	_fade(Rect2(room.position, Vector2(deep[0], room.size.y)), [whole, clear, clear, whole])
	_fade(Rect2(room.end.x - deep[2], room.position.y, deep[2], room.size.y), [clear, whole, whole, clear])


# A colour at each corner, from the top left round.
func _fade(room: Rect2, corners: Array) -> void:
	draw_polygon([room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y)], PackedColorArray(corners))


# The chosen upgrade in full, on the panel's middle line. The button lies over
# its foot.
func _draw_panel() -> void:
	var upgrade := MetaProgress.find(told.id)
	var state: State = told.state
	var fade := 0.35 + 0.65 * _eased(&"move", MOVE_TIME)
	if upgrade.grants.is_empty():
		var emblem := EmblemIcons.texture(upgrade.emblem)
		if emblem != null:
			var tint := _colour(&"veil") if state == State.LOCKED else Color.WHITE
			draw_texture_rect(emblem, Rect2(EMBLEM - Vector2.ONE * EMBLEM_SIZE, Vector2.ONE * EMBLEM_SIZE * 2.0), false, Color(tint, tint.a * fade))
		tree.draw_gems(self, EMBLEM + Vector2(0.0, EMBLEM_SIZE + PANEL_GEM), upgrade, PANEL_GEM, fade)
	_words(Vector2(PANEL.position.x, NAME_LINE), told.name, &"title_font", name_size(told.name), _colour(&"pale", fade), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)
	var y := FIGURE_LINE
	if not (told.figure as Dictionary).is_empty():
		_draw_row(y, figure_row(told.figure, state == State.FULL), fade)
		y += NOTE_DROP
	for line: String in note_lines(told.note):
		_words(Vector2(PANEL.position.x, y), line, &"font", &"body_size", _colour(&"soft", fade), HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x)
		y += NOTE_STEP
	if state != State.BUY:
		var refused := clampf(_since(&"refuse") / REFUSE_TIME, 0.0, 1.0)
		_draw_row(BUTTON.get_center().y + 8.0, standing_row(upgrade), fade, sin(refused * TAU * 2.0) * 5.0 * (1.0 - refused))


func name_size(name: String) -> StringName:
	return &"name_size" if _width(name, &"title_font", &"name_size") <= PANEL.size.x else &"figure_size"


# What it does, in the panel's lines.
func note_lines(note: String) -> PackedStringArray:
	if note.is_empty():
		return []
	var words := TextWrap.balanced(note, _face(&"font"), _size(&"body_size"), PANEL.size.x)
	if words.contains("\n") or _width(words, &"font", &"body_size") <= PANEL.size.x:
		return words.split("\n")
	# Longer than two lines (the English): broken as the width runs out.
	var paragraph := TextParagraph.new()
	paragraph.width = PANEL.size.x
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	paragraph.add_string(note, _face(&"font"), _size(&"body_size"))
	var lines := PackedStringArray()
	for index in paragraph.get_line_count():
		var span := paragraph.get_line_range(index)
		lines.append(note.substr(span.x, span.y - span.x).strip_edges())
	return lines


# A line of words in several sizes: [words, face, size, colour] each. The
# figure: what it is, its value now, small, and the next, large; or, with
# every rank held, the value alone in gold.
func figure_row(figure: Dictionary, full: bool) -> Array:
	var row := []
	if not figure.lead.is_empty():
		row.append([figure.lead + " ", &"font", &"note_size", &"soft"])
	if not figure.before.is_empty():
		row.append(["%s → " % figure.before, &"font", &"note_size", &"dim"])
	row.append([figure.after, &"bold_font", &"figure_size", &"gold" if full else &"pale"])
	row.append([figure.unit, &"font", &"note_size", &"soft"])
	return row


# What stands in the button's place where there is nothing to buy: how much
# echo is missing, which upgrade comes first, or that this one is held.
func standing_row(upgrade: MetaUpgrade) -> Array:
	match told.state:
		State.SHORT:
			var parts := tr("残響があと%s必要").split("%s")
			return [[parts[0], &"font", &"body_size", &"soft"], [UIFormat.amount(told.missing), &"bold_font", &"figure_size", &"blue"], [parts[1], &"font", &"body_size", &"soft"]]
		State.LOCKED:
			return [[told.waits, &"font", &"body_size", &"soft"]]
	var words := tr("習得済み")
	if not upgrade.grants.is_empty():
		words = tr("装備中") if _carried(upgrade) else tr("ステータスで装備できる")
	return [[words, &"font", &"body_size", &"dim"]]


func row_width(row: Array) -> float:
	var wide := 0.0
	for part: Array in row:
		wide += _width(part[0], part[1], part[2])
	return wide


func _draw_row(y: float, row: Array, fade: float, aside := 0.0) -> void:
	var x := PANEL.get_center().x - row_width(row) * 0.5 + aside
	for part: Array in row:
		_words(Vector2(x, y), part[0], part[1], part[2], _colour(part[3], fade))
		x += _width(part[0], part[1], part[2])
