class_name BuildEmblems
extends Control

# The boons a run holds, each its emblem in a round socket (EquipSocket) with
# its rank, past the first, at the lower right: in the fight's menu
# (DungeonMenu) and on the run's result (RunEndView). Nothing is told until
# one is turned to (the pointer on it, or the focus): then its name, its rank
# and what it does stand over the grid, and no longer once it is left.
#
# The node stands at the grid's lower left corner and the rows rise from it.
# One side of the grid leads to the screen's ways on (`exit_side`, `home`),
# and they lead back to the boon told last (`ways`).

const TOLD_TIME := 0.12
# From the grid up to the account, and from the account up to the name's line.
const TOLD_GAP := 8.0
const NAME_GAP := 6.0
const RANK_GAP := 16.0

var cells: Array[EquipSocket] = []
var title: Label
var rank_label: Label
var note: Label
# How far a boon is told, 0 to 1.
var told := 0.0
var exit_side := SIDE_BOTTOM
var home: Control:
	set(value):
		home = value
		_link()
var ways: Array[Control] = []
# The pointer, as it moves, takes the focus with it, so a screen has one
# thing chosen at a time; else it tells a boon without taking the focus.
var pointer_chooses := false
var _build: BuildState
var _columns := 1
var _height := 0.0
var _last: EquipSocket
var _pointed: EquipSocket
var _focused: EquipSocket
var _telling: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	title = _line(&"ResultPlace")
	rank_label = _line(&"DescriptionLabel")
	note = _line(&"DescriptionLabel")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_told(0.0)


func _line(role: StringName) -> Label:
	var label := HubUI.label(self, "", role)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# The boons of `entries` ([boon, rank] each) laid out as `grid` says ([emblem
# size, step, to a row]), told in lines `width` long. With the run's `build`,
# a boon that evolves tells with whom, and into what.
func lay(entries: Array, grid: Array, width: float, build: BuildState = null) -> void:
	for cell in cells:
		cell.free()
	cells.clear()
	_pointed = null
	_focused = null
	_last = null
	_build = build
	_columns = grid[2]
	note.size.x = width
	if _telling != null:
		_telling.kill()
	_set_told(0.0)
	var step: float = grid[1]
	_height = ceilf(float(entries.size()) / _columns) * step
	for entry: Array in entries:
		var boon: BoonData = entry[0]
		var cell := EquipSocket.new(float(grid[0]))
		cell.emblem = EmblemIcons.texture(boon.emblem)
		cell.custom_minimum_size = Vector2.ONE * step
		add_child(cell)
		cell.size = Vector2.ONE * step
		cell.position = Vector2(cells.size() % _columns, cells.size() / _columns) * step - Vector2(0.0, _height)
		if boon.max_level > 1 and entry[1] > 1:
			var digit := HubUI.label(cell, str(entry[1]), &"RankDigit")
			digit.autowrap_mode = TextServer.AUTOWRAP_OFF
			digit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			digit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			digit.grow_vertical = Control.GROW_DIRECTION_BEGIN
		cell.focus_entered.connect(turn_to.bind(cell, true, true))
		cell.focus_exited.connect(turn_to.bind(cell, true, false))
		if pointer_chooses:
			cell.gui_input.connect(_follow.bind(cell))
		else:
			cell.mouse_entered.connect(turn_to.bind(cell, false, true))
			cell.mouse_exited.connect(turn_to.bind(cell, false, false))
		cell.set_meta(&"boon", entry)
		cells.append(cell)
	_link()


# The room the emblems take, in the parent's px.
func room() -> Rect2:
	var all := Rect2(position, Vector2.ZERO)
	for cell in cells:
		all = all.merge(Rect2(position + cell.position, cell.size))
	return all


# One of them has the focus.
func focused() -> bool:
	return cells.any(func(cell: EquipSocket) -> bool: return cell.has_focus())


# The ways of the focus: along the grid, out of it by one side, and back to
# the boon told last.
func _link() -> void:
	if not is_inside_tree():
		return
	var last := cells.size() - 1
	for index in cells.size():
		var cell := cells[index]
		var column := index % _columns
		var out := (home if home != null else cell).get_path()
		var here := cell.get_path()
		cell.focus_neighbor_left = cells[index - 1].get_path() if column > 0 else (out if exit_side == SIDE_LEFT else here)
		cell.focus_neighbor_right = cells[index + 1].get_path() if column < _columns - 1 and index < last else here
		cell.focus_neighbor_top = cells[index - _columns].get_path() if index >= _columns else here
		# Down from a row over a shorter last row lands on its last boon.
		var below := index + _columns
		if below > last and index / _columns < last / _columns:
			below = last
		cell.focus_neighbor_bottom = cells[below].get_path() if below <= last else (out if exit_side == SIDE_BOTTOM else here)
	var back := _last if _last != null else (cells[0] if last >= 0 else null)
	for way in ways:
		way.set_focus_neighbor(SIDE_RIGHT if exit_side == SIDE_LEFT else SIDE_TOP, (back if back != null else way).get_path())


func _follow(event: InputEvent, cell: EquipSocket) -> void:
	if event is InputEventMouseMotion and not cell.has_focus():
		cell.grab_focus()


# The pointer or the focus comes to a boon's socket, or leaves it.
func turn_to(cell: EquipSocket, by_focus: bool, comes: bool) -> void:
	if by_focus:
		_focused = cell if comes else null
		if comes:
			_pointed = null
	elif comes:
		_pointed = cell
	elif _pointed == cell:
		_pointed = null
	var now := _pointed if _pointed != null else _focused
	if now != null:
		_last = now
		_tell(now.get_meta(&"boon")[0], now.get_meta(&"boon")[1])
		_link()
	if _telling != null:
		_telling.kill()
	_telling = create_tween().set_ignore_time_scale(true)
	_telling.tween_method(_set_told, told, 1.0 if now != null else 0.0, TOLD_TIME)


func _tell(boon: BoonData, rank: int) -> void:
	title.text = tr(boon.display_name)
	rank_label.text = "" if boon.max_level == 1 else "Lv %d / %d" % [rank, boon.max_level]
	note.text = boon.effect_description(rank)
	var partner := _build.partner(boon.id) if _build != null else &""
	if not partner.is_empty():
		var becomes := tr(_build.evolution(boon.id))
		note.text += "\n" + (tr("進化済み：%s") % becomes if _build.rank(partner) > 0 else tr("%sと組むと進化：%s") % [tr(_build.find(partner).display_name), becomes])
	# The account ends just over the grid, the name over it.
	var tall := note.get_line_count() * (note.get_line_height() + note.get_theme_constant(&"line_spacing"))
	note.size.y = tall
	note.position = Vector2(8.0, -_height - TOLD_GAP - tall)
	title.size = extent(title)
	rank_label.size = extent(rank_label)
	title.position = Vector2(8.0, note.position.y - NAME_GAP - title.size.y)
	rank_label.position = Vector2(8.0 + title.size.x + RANK_GAP, title.position.y + ascent(title) - ascent(rank_label))


# How large a label's one line is, told by its font: a label still hidden
# does not know its own size yet.
static func extent(label: Label) -> Vector2:
	return label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).ceil()


static func ascent(label: Label) -> float:
	return label.get_theme_font(&"font").get_ascent(label.get_theme_font_size(&"font_size"))


func _set_told(value: float) -> void:
	told = value
	for label: Label in [title, rank_label, note]:
		label.modulate.a = value
