class_name UpgradeTree
extends Control

# The lasting upgrades as a skill tree, seen through a window (this control)
# that moves over it: the tree is as large as the upgrades make it
# (UpgradeLayout), and grows by itself as they are added. MetaUpgradePage owns
# it, passes it the input and tells the chosen upgrade in full beside it.
#
# The lantern (the root) is in the middle, and the branches spread from it to
# all four sides over a dark stone floor, each named beside its first upgrade
# with the ranks held in it. A straight line joins an upgrade to each that
# grows from it: gold to one held, pale to one that can come next, dim beyond.
# A line never glows, and never tells ranks.
#
# Every upgrade is a round picture in a thin ring; only the lantern and the
# first of each branch are larger. One held is in colour and ringed in gold.
# The others are without colour: bright with a pale ring when the echo can
# buy it, duller when it falls short, dark when it waits on another. One with
# several ranks counts them at its corner. The upgrade chosen has a second ring
# and a warm light and stands larger, and while it waits on another, the
# first one missing on the way to it is lit too.
#
# The view follows the chosen upgrade and those joined to it, moving only as
# far as brings them well inside the window; it can also be drawn aside (pan)
# to look round, and comes back with the next move.
#
# Once an upgrade is bought, the gold runs along the line from the one before
# it, the picture takes on its colour and its ring the gold, and what it opens
# wakes.

enum State { FULL, BUY, SHORT, LOCKED }

const BRANCH_NAMES := {&"": "中央", &"body": "身体", &"growth": "成長", &"skill": "スキル", &"special": "必殺技", &"weapon": "武器"}
const GEM_EMPTY: Texture2D = preload("res://art/ui/upgrade/gem_empty.png")
const GEM_FULL: Texture2D = preload("res://art/ui/upgrade/gem_full.png")
const GEM_NEXT: Texture2D = preload("res://art/ui/upgrade/gem_next.png")
const GREY: Shader = preload("res://ui/upgrade_grey.gdshader")
# The floor's stones: a block of tiles that repeats, as the fight's ground has
# them in its atlas (AreaGround), and how large one stands here.
const STONES: Texture2D = preload("res://art/tiles/painted/slate_terrain.png")
const STONE := 160.0
# The light that lies on the floor round the lantern.
const FLOOR_LIGHT := 680.0
# Half of an upgrade, of the first of a branch, and of the lantern.
const HALF := 28.0
const FIRST_HALF := 36.0
const ROOT_HALF := 46.0
# How much of an emblem's picture is shown: all inside its own bronze rim.
const INSIDE := 0.35
const RINGS := {State.FULL: 3.5, State.BUY: 2.5, State.SHORT: 1.8, State.LOCKED: 1.5}
const CHOSEN_RING := 7.0
const LINE := 3.0
const LINE_HELD := 5.0
const LINE_FAR := 1.8
# The chosen upgrade stands this much larger, and the one it waits on.
const LIT_SCALE := 1.16
const WANTED_SCALE := 1.1
# The count of the ranks: where its middle is, as shares of the upgrade's
# half, and how thick the dark round its figures is.
const COUNT_AT := Vector2(0.88, 0.98)
const COUNT_EDGE := 12
# A branch's name keeps this far from everything on the tree, and from its
# first upgrade as far as the ring round a chosen one reaches.
const NAME_GAP := 3.0
# A purchase's moment: the gold runs to the upgrade for the first part of it,
# then its picture wakes.
const MOMENT_TIME := UIMotion.MOMENT_TIME + UIMotion.GOLD_TIME * 2.0
const RUN_SHARE := 0.42
const MOVE_TIME := UIMotion.SELECT_TIME
const BREATH := 3.0
# The part of the window the chosen upgrade and those joined to it are kept
# in, as shares of it, and how fast the view goes after them.
const KEPT := Rect2(0.07, 0.15, 0.86, 0.7)
const FOLLOW := 9.0

# The upgrades on the tree; it is laid out again when they are set.
var upgrades: Array[MetaUpgrade] = MetaProgress.UPGRADES:
	set(value):
		upgrades = value
		_lay_out()
var meta: MetaProgress
var selected: StringName = MetaProgress.ROOT
# The first upgrade missing on the way to a chosen one that waits.
var wanted: StringName = &""
# The upgrade under the pointer.
var hovered: StringName = &""
# Whether the keys are the tree's.
var lit := true
# The window's pixels to one of the tree's.
var zoom := 1.0:
	set(value):
		zoom = value
		_settle_view()
# Upgrade id -> its place on the tree.
var places := {}
# The tree's point in the middle of the window, and where that is going.
var view := Vector2.ZERO
var _aim := Vector2.ZERO
var _by_id := {}
# Upgrade id -> how many steps from the lantern.
var _depths := {}
# Branch -> its name's rect on the tree.
var names := {}
var _bounds := Rect2()
var _world: Node2D
var _floor: Node2D
var _joins: Node2D
var _lights: Node2D
var _greys: Node2D
var _seats: Node2D
# The upgrades whose lines are drawn as held.
var _joined := []
var _clock := 0.0
var _kicks := {}
# Where the light comes from as it moves, and the upgrade last bought.
var _from := Vector2.ZERO
var _bought: StringName = &""
# A light's picture: white, thinning out from its middle.
var _halo: GradientTexture2D


func _init() -> void:
	theme_type_variation = &"Loadout"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	_halo = GradientTexture2D.new()
	_halo.gradient = fade
	_halo.width = 128
	_halo.height = 128
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_world = Node2D.new()
	add_child(_world)
	_floor = _layer(_draw_floor)
	_joins = _layer(_draw_joins)
	_lights = _layer(_draw_lights)
	_greys = _layer(_draw_greys)
	var grey := ShaderMaterial.new()
	grey.shader = GREY
	_greys.material = grey
	_seats = _layer(_draw_seats)
	resized.connect(_settle_view)
	_lay_out()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_TRANSLATION_CHANGED) and _seats != null:
		_name_branches()


func _layer(drawing: Callable) -> Node2D:
	var layer := Node2D.new()
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	layer.draw.connect(drawing)
	_world.add_child(layer)
	return layer


# --- The tree ---

func _lay_out() -> void:
	places = UpgradeLayout.lay_out(upgrades)
	_by_id.clear()
	_depths.clear()
	for upgrade in upgrades:
		_by_id[upgrade.id] = upgrade
	_bounds = Rect2()
	for upgrade in upgrades:
		var steps := 0
		var at := upgrade
		while not at.parent.is_empty():
			at = _by_id[at.parent]
			steps += 1
		_depths[upgrade.id] = steps
		_bounds = _bounds.expand(places[upgrade.id])
	_name_branches()
	_joins.queue_redraw()
	_settle_view()


# Finds each branch's name a place beside its first upgrade, clear of
# everything else: further out at the left and right, and on its outer side
# above and below the lantern, where that is free.
func _name_branches() -> void:
	names.clear()
	var font := get_theme_font(&"title_font")
	var tall := get_theme_font_size(&"note_size")
	var sides := UpgradeLayout.sides(upgrades)
	for branch: StringName in sides:
		var first := first_of(branch)
		var at: Vector2 = places[first]
		var all := tally(branch)[1]
		var box := font.get_string_size(_name_with(branch, all, all), HORIZONTAL_ALIGNMENT_LEFT, -1.0, tall)
		var liked: Vector2 = sides[branch] if (sides[branch] as Vector2).y == 0.0 else Vector2(1.0 if at.x > 1.0 else -1.0, 0.0)
		var ways := range(16).map(func(index: int) -> Vector2: return Vector2.from_angle(TAU * index / 16.0))
		ways.sort_custom(func(one: Vector2, other: Vector2) -> bool: return one.dot(liked) > other.dot(liked) + 0.001)
		var room := Rect2(at - box * 0.5, box)
		for far in range(0, 200, 10):
			var found := false
			for way: Vector2 in ways:
				room.position = at + way * (radius_of(first) * LIT_SCALE + CHOSEN_RING + NAME_GAP + far) + way * box * 0.5 - box * 0.5
				found = _is_clear(room.grow(NAME_GAP))
				if found:
					break
			if found:
				break
		names[branch] = room


func _is_clear(room: Rect2) -> bool:
	for branch: StringName in names:
		if room.intersects(names[branch]):
			return false
	for upgrade in upgrades:
		var at: Vector2 = places[upgrade.id]
		if at.distance_to(at.clamp(room.position, room.end)) < radius_of(upgrade.id):
			return false
		if upgrade.max_rank() > 1 and room.intersects(_count_rect(upgrade.id, radius_of(upgrade.id))):
			return false
		if upgrade.parent.is_empty():
			continue
		var from: Vector2 = places[upgrade.parent]
		for corners: Array in [[room.position, room.end], [Vector2(room.position.x, room.end.y), Vector2(room.end.x, room.position.y)]]:
			if Geometry2D.segment_intersects_segment(from, at, corners[0], corners[1]) != null:
				return false
	return true


# [ranks held, ranks in all] of a branch.
func tally(branch: StringName) -> Array[int]:
	var held := 0
	var all := 0
	for upgrade in upgrades:
		if upgrade.branch == branch and not upgrade.parent.is_empty():
			held += meta.rank(upgrade.id) if meta != null else 0
			all += upgrade.max_rank()
	return [held, all]


func _name_with(branch: StringName, held: int, all: int) -> String:
	return "%s　%d / %d" % [tr(BRANCH_NAMES.get(branch, "")), held, all]


# The upgrade a branch grows from the lantern by, or none.
func first_of(branch: StringName) -> StringName:
	for upgrade in upgrades:
		if upgrade.parent == MetaProgress.ROOT and upgrade.branch == branch:
			return upgrade.id
	return &""


func state_of(id: StringName) -> State:
	if meta == null or not meta.unlocked(id):
		return State.LOCKED
	if MetaProgress.find(id).price(meta.rank(id)) < 0:
		return State.FULL
	return State.BUY if meta.can_buy(id) else State.SHORT


# The upgrade a direction leads to: the nearest that lies that way, the
# straighter the better, and those joined to the chosen one before others, the
# one before it first. So the arrows reach every upgrade.
func neighbour(direction: Vector2) -> StringName:
	var best: StringName = &""
	var least := INF
	for other in upgrades:
		var way: Vector2 = places[other.id] - places[selected]
		var along := way.dot(direction)
		var aside := absf(way.cross(direction))
		if other.id == selected or along <= 0.5:
			continue
		var cost := along + aside * 2.0
		var reach := 1.6
		if other.id == (_by_id[selected] as MetaUpgrade).parent:
			cost *= 0.35
			reach = 1.0
		elif other.parent == selected:
			cost *= 0.5
			reach = 1.15
		if aside <= along * reach and cost < least:
			least = cost
			best = other.id
	return best


func refresh(current: MetaProgress) -> void:
	meta = current
	_joins.queue_redraw()


# Moves the light, and the view as far as it must, to an upgrade.
func choose(id: StringName) -> void:
	_from = _cursor()
	selected = id
	_kick(&"move")
	follow()


func present_purchase(id: StringName) -> void:
	_bought = id
	_kick(&"buy")
	follow()


func play_entrance() -> void:
	_kick(&"open")


# --- The view ---

# Where a point of the tree is in the window, and the other way round.
func on_window(point: Vector2) -> Vector2:
	return (point - view) * zoom + size * 0.5


func on_tree(point: Vector2) -> Vector2:
	return (point - size * 0.5) / zoom + view


# The upgrade at a point of the window, or none.
func upgrade_at(point: Vector2) -> StringName:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return &""
	for id: StringName in places:
		if on_tree(point).distance_to(places[id]) <= radius_of(id):
			return id
	return &""


# The branch whose name is at a point of the window, or none.
func branch_at(point: Vector2) -> StringName:
	for branch: StringName in names:
		if (names[branch] as Rect2).grow(NAME_GAP).has_point(on_tree(point)):
			return branch
	return &""


# Draws the view aside by so much of the window.
func pan(by: Vector2) -> void:
	_aim = _kept_in(_aim + by / zoom)


# Has the view go to the chosen upgrade and those joined to it, no further than
# brings them well inside the window; at once when the page opens, from the
# lantern in its middle.
func follow(at_once := false) -> void:
	if at_once:
		_aim = Vector2.ZERO
	var span := size / zoom
	var inside := Rect2(_aim + (KEPT.position - Vector2(0.5, 0.5)) * span, KEPT.size * span)
	var at: Vector2 = places[selected]
	var group := Rect2(at, Vector2.ZERO)
	for upgrade in upgrades:
		if upgrade.parent == selected or upgrade.id == (_by_id[selected] as MetaUpgrade).parent:
			group = group.expand(places[upgrade.id])
	for axis in 2:
		# Those joined to it that do not all fit are left out.
		var from := group.position[axis] if group.size[axis] <= inside.size[axis] else at[axis]
		var to := group.end[axis] if group.size[axis] <= inside.size[axis] else at[axis]
		_aim[axis] += minf(0.0, from - inside.position[axis]) + maxf(0.0, to - inside.end[axis])
	_aim = _kept_in(_aim)
	if at_once:
		view = _aim
		_place_world()


# Back to the lantern, in the window's middle.
func centre() -> void:
	_aim = Vector2.ZERO


# The nearest to a view whose middle is still on the tree.
func _kept_in(at: Vector2) -> Vector2:
	return at.clamp(_bounds.position, _bounds.end)


# The window or the tree has another size: framed anew.
func _settle_view() -> void:
	if _world != null and places.has(selected):
		_floor.queue_redraw()
		follow(true)


func _place_world() -> void:
	_world.position = (size * 0.5 - view * zoom).round()
	_world.scale = Vector2.ONE * zoom


# --- Clock ---

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	view = view.lerp(_aim, 1.0 - exp(-delta * FOLLOW))
	if view.distance_to(_aim) < 0.3:
		view = _aim
	_place_world()
	var joined := _held()
	if joined != _joined:
		_joined = joined
		_joins.queue_redraw()
	for layer: Node2D in [_lights, _greys, _seats]:
		layer.queue_redraw()


func _kick(what: StringName) -> void:
	_kicks[what] = _clock


func _since(what: StringName) -> float:
	return _clock - float(_kicks.get(what, -1000.0))


func _eased(what: StringName, time: float) -> float:
	var share := clampf(_since(what) / time, 0.0, 1.0)
	return 1.0 - pow(1.0 - share, 3.0)


# Where the light is now, on its way to the chosen upgrade.
func _cursor() -> Vector2:
	return _from.lerp(places[selected], _eased(&"move", MOVE_TIME))


# How far through its moment an upgrade just bought is (0 to 1; 1 once over,
# and for every other one).
func moment(id: StringName) -> float:
	return clampf(_since(&"buy") / MOMENT_TIME, 0.0, 1.0) if id == _bought else 1.0


# The ranks of an upgrade to be seen: one just bought waits for the gold to
# reach it.
func shown_rank(id: StringName) -> int:
	return meta.rank(id) - (1 if moment(id) < RUN_SHARE else 0) if meta != null else 0


# How far the rank just bought has settled (1 for every other upgrade).
func settled(id: StringName) -> float:
	return clampf((moment(id) - RUN_SHARE) / (1.0 - RUN_SHARE), 0.0, 1.0)


# Every upgrade seen as held.
func _held() -> Array:
	return places.keys().filter(func(id: StringName) -> bool: return shown_rank(id) > 0)


func _breath() -> float:
	return 0.5 + 0.5 * sin(_clock * BREATH)


# --- Drawing ---

func _colour(item: StringName, share := 1.0) -> Color:
	var colour := get_theme_color(item)
	return Color(colour, colour.a * share)


# A soft round light: one picture for them all, so that many lights are
# drawn at once.
func glow(on: CanvasItem, centre: Vector2, radius: float, colour: Color) -> void:
	on.draw_texture_rect(_halo, Rect2(centre - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, colour)


# The stone floor, as far as the window can be drawn, and the light on it.
func _draw_floor() -> void:
	var room := _bounds.grow(STONE).merge(Rect2(_bounds.position - size / zoom * 0.5, _bounds.size + size / zoom))
	var side := STONES.get_width() / float(AreaGround.COLUMNS)
	var tint := _colour(&"veil", 0.6)
	for row in range(floori(room.position.y / STONE), ceili(room.end.y / STONE)):
		for column in range(floori(room.position.x / STONE), ceili(room.end.x / STONE)):
			var tile := AreaGround.FLOOR_START + posmod(row, AreaGround.FLOOR_PERIOD) * AreaGround.FLOOR_PERIOD + posmod(column, AreaGround.FLOOR_PERIOD)
			_floor.draw_texture_rect_region(STONES, Rect2(column * STONE, row * STONE, STONE, STONE), Rect2(tile % AreaGround.COLUMNS * side, tile / AreaGround.COLUMNS * side, side, side), tint)
	glow(_floor, Vector2.ZERO, FLOOR_LIGHT, _colour(&"sky_haze").lightened(0.08))


# The lines, those that lead on from what is held over the dim ones, and the
# gold ones over both.
func _draw_joins() -> void:
	var rows := [[], [], []]
	for upgrade in upgrades:
		if not upgrade.parent.is_empty():
			rows[2 if _joined.has(upgrade.id) else (1 if _joined.has(upgrade.parent) else 0)].append(upgrade)
	var colours := [_colour(&"dim", 0.4), _colour(&"pale", 0.62), _colour(&"gold")]
	for row in 3:
		for upgrade: MetaUpgrade in rows[row]:
			_joins.draw_line(places[upgrade.parent], places[upgrade.id], colours[row], [LINE_FAR, LINE, LINE_HELD][row], true)


# Under the upgrades: the gold on its way to the one just bought, the lights,
# and the dark each picture lies on.
func _draw_lights() -> void:
	if meta == null:
		return
	if moment(_bought) < RUN_SHARE and not _joined.has(_bought) and not (_by_id[_bought] as MetaUpgrade).parent.is_empty():
		var from: Vector2 = places[(_by_id[_bought] as MetaUpgrade).parent]
		_lights.draw_line(from, from.lerp(places[_bought], smoothstep(0.0, 1.0, moment(_bought) / RUN_SHARE)), _colour(&"gold"), LINE_HELD, true)
	# The warm light on the chosen upgrade, on its way from the last one.
	glow(_lights, _cursor(), radius_of(selected) * 2.4, _colour(&"lamp", 0.8 if lit else 0.35))
	for upgrade in _seen():
		var id := upgrade.id
		var at: Vector2 = places[id]
		var half := _shown_half(id)
		if id == wanted:
			glow(_lights, at, half * 2.1, _colour(&"pale", 0.24 + 0.1 * _breath()))
		elif id == hovered and id != selected:
			glow(_lights, at, half * 1.9, _colour(&"pale", 0.4))
		if settled(id) < 1.0 and shown_rank(id) > 0:
			glow(_lights, at, half * (2.0 + settled(id)), _colour(&"gold", 0.9 * (1.0 - settled(id))))
		_lights.draw_circle(at, half, _colour(&"void"))


# The pictures of those not held, without colour.
func _draw_greys() -> void:
	if meta == null:
		return
	for upgrade in _seen():
		if shown_rank(upgrade.id) == 0 or _waking(upgrade.id) < 1.0:
			_draw_picture(_greys, upgrade, _woken(upgrade, {State.BUY: _colour(&"pale"), State.SHORT: _colour(&"soft"), State.LOCKED: _colour(&"dim").darkened(0.55)}))


# The pictures of those held, and every one's ring and count; the branches'
# names.
func _draw_seats() -> void:
	if meta == null:
		return
	var rings := {State.FULL: _colour(&"gold"), State.BUY: _colour(&"pale"), State.SHORT: _colour(&"soft", 0.8), State.LOCKED: _colour(&"dim", 0.4)}
	for upgrade in _seen():
		var id := upgrade.id
		var held := shown_rank(id) > 0
		var half := _shown_half(id)
		var share := _come_out(id)
		if held:
			_draw_picture(_seats, upgrade, Color(1.0, 1.0, 1.0, _waking(id)))
		var ring := _colour(&"gold") if held else _woken(upgrade, rings)
		_seats.draw_arc(places[id], half, 0.0, TAU, 49, Color(ring, ring.a * share), RINGS[State.FULL if held else state_of(id)], true)
		if id == selected:
			_seats.draw_arc(places[id], half + CHOSEN_RING, 0.0, TAU, 49, _colour(&"pale", _eased(&"move", MOVE_TIME) * (1.0 if lit else 0.5)), 3.0, true)
		if upgrade.max_rank() > 1:
			_draw_count(upgrade, half, _colour(&"pale") if held or id == selected else _woken(upgrade, {State.BUY: _colour(&"pale"), State.SHORT: _colour(&"soft"), State.LOCKED: _colour(&"dim")}), share)
	var chosen: StringName = (_by_id[selected] as MetaUpgrade).branch
	var font := get_theme_font(&"title_font")
	var tall := get_theme_font_size(&"note_size")
	for branch: StringName in names:
		var count := tally(branch)
		var room: Rect2 = names[branch]
		_seats.draw_string(font, room.position + Vector2(0.0, font.get_ascent(tall)), _name_with(branch, count[0], count[1]), HORIZONTAL_ALIGNMENT_CENTER, room.size.x + 2.0, tall, _colour(&"pale" if branch == chosen else &"soft", 1.0 if branch == chosen else 0.85))


# The upgrades in the window.
func _seen() -> Array[MetaUpgrade]:
	var room := Rect2(on_tree(Vector2.ZERO), size / zoom).grow(ROOT_HALF * 2.0)
	return upgrades.filter(func(upgrade: MetaUpgrade) -> bool: return room.has_point(places[upgrade.id]))


func radius_of(id: StringName) -> float:
	return [ROOT_HALF, FIRST_HALF, HALF][mini(_depths[id], 2)]


# How far an upgrade has come out: from the lantern outward as the page opens.
func _come_out(id: StringName) -> float:
	var share := clampf((_since(&"open") - 0.05 * _depths[id]) / UIMotion.ENTER_TIME, 0.0, 1.0)
	return 1.0 - pow(1.0 - share, 3.0)


# How large an upgrade stands now: the chosen one grows as the light reaches
# it, one just bought swells.
func _shown_half(id: StringName) -> float:
	var share := 0.7 + 0.3 * _come_out(id)
	if id == selected:
		share *= lerpf(1.0, LIT_SCALE, _eased(&"move", MOVE_TIME))
	elif id == wanted:
		share *= lerpf(1.0, WANTED_SCALE, _eased(&"move", MOVE_TIME))
	if settled(id) < 1.0 and shown_rank(id) > 0:
		share *= 1.0 + 0.14 * sin(minf(1.0, settled(id) * 2.0) * PI)
	return radius_of(id) * share


# How far the colour has come into a picture: at once, but for a first rank
# just bought.
func _waking(id: StringName) -> float:
	return minf(1.0, settled(id) * 2.5) if meta.rank(id) == 1 else 1.0


# The colour, of those by state, of one not held: what a purchase opens wakes
# once that has settled.
func _woken(upgrade: MetaUpgrade, colours: Dictionary) -> Color:
	var state := state_of(upgrade.id)
	if state == State.FULL:
		state = State.BUY
	var opened := settled(upgrade.parent) if not upgrade.parent.is_empty() and meta.rank(upgrade.parent) == 1 else 1.0
	return (colours[State.LOCKED] as Color).lerp(colours[state], opened)


# An emblem's picture without its own bronze rim, as a disc.
func _draw_picture(on: CanvasItem, upgrade: MetaUpgrade, tint: Color) -> void:
	var picture := EmblemIcons.texture(upgrade.emblem)
	if picture == null:
		return
	var half := _shown_half(upgrade.id) - 1.0
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for index in 48:
		var way := Vector2.from_angle(TAU * index / 48.0)
		points.append(places[upgrade.id] + way * half)
		uvs.append(Vector2(0.5, 0.5) + way * INSIDE)
	on.draw_polygon(points, PackedColorArray([Color(tint, tint.a * _come_out(upgrade.id))]), uvs, picture)


# Where the count of an upgrade's ranks lies, at its lower right.
func _count_rect(id: StringName, half: float) -> Rect2:
	var box := get_theme_font(&"font").get_string_size("0/0", HORIZONTAL_ALIGNMENT_LEFT, -1.0, get_theme_font_size(&"count_size"))
	return Rect2(places[id] + COUNT_AT * half - box * 0.5, box)


# The ranks held and in all; a new one lands large.
func _draw_count(upgrade: MetaUpgrade, half: float, colour: Color, share: float) -> void:
	var room := _count_rect(upgrade.id, half)
	var font := get_theme_font(&"font")
	var tall := get_theme_font_size(&"count_size")
	var landing := 1.0 + 0.7 * (1.0 - minf(1.0, settled(upgrade.id) * 3.0)) if shown_rank(upgrade.id) > 0 else 1.0
	_seats.draw_set_transform(room.get_center(), 0.0, Vector2.ONE * landing)
	var at := Vector2(-room.size.x * 0.5, -room.size.y * 0.5 + font.get_ascent(tall))
	var words := "%d/%d" % [shown_rank(upgrade.id), upgrade.max_rank()]
	_seats.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, room.size.x, tall, COUNT_EDGE, _colour(&"void", share))
	_seats.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, room.size.x, tall, Color(colour, colour.a * share))
	_seats.draw_set_transform(Vector2.ZERO)


# An upgrade's ranks as gems in a row, on the page's panel: gold for those
# held, the next one blue where the echo can set it; one just bought drops
# into its socket. A single rank needs none: its ring says whether it is
# held.
func draw_gems(on: CanvasItem, centre: Vector2, upgrade: MetaUpgrade, tall: float, share := 1.0) -> void:
	var ranks := upgrade.max_rank()
	if ranks < 2:
		return
	var held := shown_rank(upgrade.id)
	var state := state_of(upgrade.id)
	var set_in := settled(upgrade.id)
	var gem := Vector2(tall * GEM_FULL.get_width() / GEM_FULL.get_height(), tall)
	for index in ranks:
		var at := centre + Vector2((index - (ranks - 1) * 0.5) * gem.x * 0.98, 0.0)
		on.draw_texture_rect(GEM_EMPTY, Rect2(at - gem * 0.5, gem), false, Color(_colour(&"dark") if state == State.LOCKED else Color.WHITE, share))
		if index < held:
			var drop := 1.0 - minf(1.0, set_in * 3.0) if index == held - 1 else 0.0
			on.draw_texture_rect(GEM_FULL, Rect2(at - gem * (0.5 + 0.7 * drop), gem * (1.0 + 1.4 * drop)), false, Color(1.0, 1.0, 1.0, share * (1.0 - drop * 0.7)))
			if index == held - 1 and set_in < 1.0:
				glow(on, at, gem.x * 1.3, _colour(&"lamp", 1.0 - set_in))
		elif index == held and state == State.BUY and set_in >= 1.0 and settled(upgrade.parent) >= 1.0:
			on.draw_texture_rect(GEM_NEXT, Rect2(at - gem * 0.5, gem), false, Color(1.0, 1.0, 1.0, share * (0.7 + 0.3 * _breath())))
