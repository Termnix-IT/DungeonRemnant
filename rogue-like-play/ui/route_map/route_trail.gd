class_name RouteTrail
extends Node2D

# The chapter's route over the hall of gates (RouteGates), written on the
# dark there without a frame, to be read at a glance: what the gate turned
# to leads on to, and how far the boss still is.
#
# The way walked is a dull gold line with a small round for every area
# taken, a glowing one where she is. From there a line runs to each area open now,
# and on from it to the areas beyond, each told by the sign of what it
# gives. The gate turned to lights its own way: its area ringed, its light
# running to it, and all that still lies beyond it bright; what it would
# put out of reach stays dark. An area already out of reach is not drawn.
# The boss is a red lozenge at the end. How dangerous an area further on is
# told only when it is read (RouteGates.read()).
#
# A way runs straight out of its area, slants, and runs straight into the
# next, so ways that part or meet do so at an area's side and are not
# mistaken for ways that merely cross.
#
# The page tells it nothing but when the route is shown anew and when the
# gate turned to changes; what each area is to her now it asks the page
# (mark, reach, veiled, light_of). It lies in the page's design space, its
# own place the space's corner.

# Its room on the page, how far down it hangs, and how far in from its ends
# the start and the boss lie.
const SIZE := Vector2(720.0, 95.0)
const TOP := 14.0
const INSET := 30.0
# The gap between a layer's areas, the room a layer may take in all, and
# how far a way runs straight out of an area.
const ROW := 34.0
const ROOM := 68.0
const STUB := 24.0
# How large an area's sign is: the one turned to, another open or further
# on, one taken, the round where she is, the boss; and the gap left round a
# sign by the ways that reach it.
const CHOSEN := 9.5
const AHEAD := 8.5
const TAKEN := 4.0
const HERE := 6.5
const BOSS := 13.0
const GAP := 6.0
# How brightly each shows: turned to, another gate's, beyond the gate turned
# to, beyond another gate alone, taken; and the ways between them.
const CHOSEN_LIGHT := 1.0
const OPEN_LIGHT := 0.55
const KEPT_LIGHT := 0.9
const LOST_LIGHT := 0.36
const TAKEN_LIGHT := 0.55
const OPEN_WAY := 0.3
const KEPT_WAY := 0.6
const LOST_WAY := 0.2
const WALKED_WAY := 0.42
# The dark it is written on, across the hall's top.
const SHADE := Vector2(1080.0, 270.0)
const SHADE_SHARE := 0.88
# How long the light takes to run to the area turned to, the route to come
# down as the page opens, and the way just walked to cool to gold.
const RUN_TIME := 0.26
const DROP_TIME := 0.5
const COOL_TIME := 1.1

var page: RouteGates
# Each area's place on the page (null: the start), light and reward.
var _spots: Dictionary = {}
var _tones: Dictionary = {}
var _rewards: Dictionary = {}
# How brightly each area's sign shows now and how large it is (eased), by area.
var _held: Dictionary = {}
var _sized: Dictionary = {}
var _clock := 0.0
var _opened := 0.0
var _turned := -100.0
var _shade: GradientTexture2D
# The spark a gate sends up to its area as it is turned to.
var _spark: CPUParticles2D
var _flight: Tween


func _init(owner_page: RouteGates) -> void:
	page = owner_page
	var fall := Gradient.new()
	fall.set_color(0, Color.WHITE)
	fall.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fall.add_point(0.55, Color(1.0, 1.0, 1.0, 0.72))
	_shade = GradientTexture2D.new()
	_shade.gradient = fall
	_shade.fill = GradientTexture2D.FILL_RADIAL
	_shade.fill_from = Vector2(0.5, 0.5)
	_shade.fill_to = Vector2(1.0, 0.5)
	_spark = CPUParticles2D.new()
	_spark.texture = RouteGateView.spark()
	var adding := CanvasItemMaterial.new()
	adding.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_spark.material = adding
	_spark.emitting = false
	_spark.amount = 26
	_spark.lifetime = 0.42
	_spark.local_coords = false
	_spark.direction = Vector2.ZERO
	_spark.spread = 180.0
	_spark.gravity = Vector2.ZERO
	_spark.initial_velocity_min = 0.0
	_spark.initial_velocity_max = 9.0
	_spark.scale_amount_min = 0.05
	_spark.scale_amount_max = 0.13
	var life := Gradient.new()
	life.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	life.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	_spark.color_ramp = life
	add_child(_spark)


# The room it takes on the page.
func rect() -> Rect2:
	return Rect2((RouteGates.DESIGN.x - SIZE.x) * 0.5, TOP, SIZE.x, SIZE.y)


# Where an area lies, on the page (null: the start).
func spot(point: RouteMap.Waypoint) -> Vector2:
	return _spots.get(point, rect().get_center())


# The way from one area to another: straight out of the one, aslant, and
# straight into the other.
func way(from: RouteMap.Waypoint, to: RouteMap.Waypoint) -> PackedVector2Array:
	var a := spot(from)
	var b := spot(to)
	return PackedVector2Array([a, a + Vector2(STUB, 0.0), b - Vector2(STUB, 0.0), b])


# The first `share` of a line.
static func part(points: PackedVector2Array, share: float) -> PackedVector2Array:
	var whole := 0.0
	for index in points.size() - 1:
		whole += points[index].distance_to(points[index + 1])
	var left := clampf(share, 0.0, 1.0) * whole
	var cut := PackedVector2Array([points[0]])
	for index in points.size() - 1:
		var length := points[index].distance_to(points[index + 1])
		cut.append(points[index].lerp(points[index + 1], minf(1.0, left / maxf(length, 0.001))))
		left -= length
		if left <= 0.0:
			break
	return cut


# A place a share of the way along from one area to another.
func along(from: RouteMap.Waypoint, to: RouteMap.Waypoint, share: float) -> Vector2:
	var walked := part(way(from, to), share)
	return walked[walked.size() - 1]


# The route is shown anew: its areas are given their places.
func present() -> void:
	_spots.clear()
	_tones.clear()
	_rewards.clear()
	_held.clear()
	_sized.clear()
	var route := page.route
	var room := rect()
	var from := room.position.x + INSET
	var gap := (room.size.x - INSET * 2.0) / route.size()
	var middle := room.get_center().y
	_spots[null] = Vector2(from, middle)
	for layer in route.size():
		var points := route.nodes(layer)
		var row := minf(ROW, ROOM / maxf(1.0, points.size() - 1.0))
		for index in points.size():
			var point: RouteMap.Waypoint = points[index]
			_spots[point] = Vector2(from + gap * (layer + 1), middle + (index - (points.size() - 1) * 0.5) * row)
			var told := page.tell(point)
			_tones[point] = page.light_of(told)
			_rewards[point] = told.reward
	_opened = _clock
	_turned = _clock
	_spark.emitting = false
	step(0.0)


# The gate turned to has changed: its light runs to its area anew.
func turn() -> void:
	_turned = _clock


# A spark flies from a gate's keystone (`from`, on the page) to its area.
func send_spark(from: Vector2, point: RouteMap.Waypoint, colour: Color) -> void:
	if not _spots.has(point):
		return
	if _flight != null:
		_flight.kill()
	var to := spot(point)
	var over := (from + to) * 0.5 + Vector2((to.x - from.x) * 0.1, -34.0)
	_spark.color = colour.lerp(Color.WHITE, 0.45)
	_spark.position = from
	_spark.restart()
	_spark.emitting = true
	_flight = create_tween()
	_flight.tween_method(func(share: float) -> void:
		_spark.position = from.lerp(over, share).lerp(over.lerp(to, share), share), 0.0, 1.0, RUN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_flight.tween_callback(func() -> void: _spark.emitting = false)


# One frame: how it hangs, and how brightly each area shows.
func step(delta: float) -> void:
	_clock += delta
	if page.route == null:
		return
	var come := _come()
	position = Vector2(0.0, -(1.0 - come) * 30.0) + page.toll_shake() * 0.6
	modulate.a = come * (1.0 - page.leaving())
	var kept := _kept()
	for layer in page.route.size():
		for point: RouteMap.Waypoint in page.route.nodes(layer):
			var want := _want(point, kept)
			var held: float = _held.get(point, want.x)
			_held[point] = want.x if delta <= 0.0 else move_toward(held, want.x, delta * (3.0 + absf(want.x - held) * 9.0))
			_sized[point] = want.y if delta <= 0.0 else move_toward(float(_sized.get(point, want.y)), want.y, delta * 26.0)
	queue_redraw()


# What the gate turned to still leads to.
func _kept() -> Dictionary:
	var chosen := page.selected()
	return page.reach_from([chosen]) if chosen != null else {}


# How brightly an area shows and how large its sign is (0: not drawn).
func _want(point: RouteMap.Waypoint, kept: Dictionary) -> Vector2:
	if point.area.boss != null:
		if page.veiled(point):
			return Vector2(0.72 + 0.1 * sin(_clock * TAU / RouteGates.BOSS_BEAT), BOSS)
		return Vector2(CHOSEN_LIGHT, BOSS)
	match page.mark(point):
		RouteGates.Mark.TAKEN:
			return Vector2(TAKEN_LIGHT, TAKEN)
		RouteGates.Mark.OPEN:
			if point == page.selected():
				return Vector2(CHOSEN_LIGHT, CHOSEN)
			# It goes out as its gate's grille comes down.
			return Vector2(lerpf(OPEN_LIGHT, 0.06, page.grille_of(point)), AHEAD)
		RouteGates.Mark.AHEAD:
			return Vector2(KEPT_LIGHT if kept.has(point) else LOST_LIGHT, AHEAD)
	return Vector2(0.0, AHEAD)


# How far it has come down as the page opened.
func _come() -> float:
	var share := clampf((_clock - _opened) / DROP_TIME, 0.0, 1.0)
	return 1.0 - pow(1.0 - share, 3.0)


# How far the light has run to the area turned to.
func _run() -> float:
	var share := clampf((_clock - _turned) / RUN_TIME, 0.0, 1.0)
	return share * share * (3.0 - 2.0 * share)


# A line of `colour`, as bright as `light` over the dark. It covers what it
# crosses, so ways that share a stretch do not add up there; one all but out
# is not drawn, or it would show as a dark line before a lit gate.
func _stroke(points: PackedVector2Array, colour: Color, light: float, wide: float) -> void:
	draw_polyline(points, Color(page.theme_colour(&"night").lerp(colour, light), clampf(light / LOST_WAY, 0.0, 1.0)), wide, true)


# How far from its middle the ways to an area stop.
func _clear(point: RouteMap.Waypoint) -> float:
	if point == null or point == page.here():
		return 0.0
	return 0.0 if page.mark(point) == RouteGates.Mark.TAKEN else float(_sized.get(point, AHEAD)) + GAP


# The way between two areas as it is drawn: short of either's sign.
func _between(from: RouteMap.Waypoint, to: RouteMap.Waypoint) -> PackedVector2Array:
	var line := way(from, to)
	line[0].x += _clear(from)
	line[3].x -= _clear(to)
	return line


func _draw() -> void:
	if page == null or page.route == null:
		return
	var middle := rect().get_center()
	draw_texture_rect(_shade, Rect2(middle - SHADE * 0.5, SHADE), false, Color(page.theme_colour(&"night"), SHADE_SHARE))
	_draw_ways()
	for layer in page.route.size():
		for point: RouteMap.Waypoint in page.route.nodes(layer):
			_draw_area(point)
	# Where she is, walking the way as she goes.
	var gold := page.theme_colour(&"boon")
	var here := spot(page.here())
	if page.selected() != null and page.going() > 0.0:
		here = along(page.here(), page.selected(), page.going())
	_glow(here, 26.0, Color(gold, 0.55))
	draw_circle(here, HERE, gold.lerp(Color.WHITE, 0.55), true, -1.0, true)
	var reading := page.read()
	if reading != null and _spots.has(reading):
		var pale := page.theme_colour(&"pale")
		_glow(spot(reading), 40.0, Color(pale, 0.3))
		draw_arc(spot(reading), float(_sized.get(reading, AHEAD)) + GAP + 2.0, 0.0, TAU, 48, pale, 2.0, true)


func _glow(centre: Vector2, radius: float, colour: Color) -> void:
	draw_texture_rect(_shade, Rect2(centre - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, colour)


# The ways, the faintest first.
func _draw_ways() -> void:
	var chosen := page.selected()
	var here := page.here()
	var pale := page.theme_colour(&"dim")
	var gold := page.theme_colour(&"boon")
	var colour: Color = _tones.get(chosen, pale)
	var kept := _kept()
	for bright: bool in [false, true]:
		for from: RouteMap.Waypoint in page.reach:
			if kept.has(from) != bright:
				continue
			for to: RouteMap.Waypoint in from.next:
				if bright:
					_stroke(_between(from, to), colour, KEPT_WAY * _run(), 2.0)
				else:
					_stroke(_between(from, to), pale, LOST_WAY * (1.0 - page.grille_of(from)), 1.5)
	for point: RouteMap.Waypoint in page.open:
		if point != chosen:
			_stroke(_between(here, point), pale, OPEN_WAY * (1.0 - 0.85 * page.asking()), 1.5)
	# The way walked, the last of it still cooling from white.
	var last: RouteMap.Waypoint = null
	var walked := page.run.taken.slice(0, page.route_layer)
	for index in walked.size():
		var fresh := 1.0 - clampf((_clock - _opened) / COOL_TIME, 0.0, 1.0) if index == walked.size() - 1 else 0.0
		_stroke(way(last, walked[index]), gold.lerp(Color.WHITE, 0.6 * fresh), lerpf(WALKED_WAY, 1.0, fresh), 2.0)
		last = walked[index]
	if here != null:
		draw_circle(spot(null), TAKEN, page.theme_colour(&"night").lerp(gold, TAKEN_LIGHT), true, -1.0, true)
	if chosen == null:
		return
	# The way to the gate turned to: its light running along it, and turning
	# to gold behind her as she goes.
	var line := _between(here, chosen)
	_stroke(part(line, maxf(_run(), page.going())), colour, 1.0, 3.5)
	if page.going() > 0.0:
		_stroke(part(line, page.going()), gold, 1.0, 3.5)
	else:
		for index in 2:
			var bead := part(line, fposmod(_clock * 0.45 + index * 0.5, 1.0) * _run())
			draw_circle(bead[bead.size() - 1], 2.6, colour.lerp(Color.WHITE, 0.7), true, -1.0, true)


# An area by its sign.
func _draw_area(point: RouteMap.Waypoint) -> void:
	var state := page.mark(point)
	if state == RouteGates.Mark.PASSED or state == RouteGates.Mark.SHUT or point == page.here():
		return
	var night := page.theme_colour(&"night")
	var at := spot(point)
	var light: float = _held.get(point, 0.0)
	var radius: float = _sized.get(point, AHEAD)
	var tone: Color = _tones.get(point, page.theme_colour(&"pale"))
	if state == RouteGates.Mark.TAKEN:
		draw_circle(at, radius, night.lerp(page.theme_colour(&"boon"), light), true, -1.0, true)
		return
	if point == page.selected():
		_glow(at, 34.0, Color(tone, 0.5 * _run()))
		# The ring goes to an area read further on.
		if page.shown() == point:
			draw_arc(at, radius + GAP, 0.0, TAU, 48, tone, 2.0, true)
	if point.area.boss != null:
		RouteSigns.lozenge(self, at, radius, Color(tone, light))
	else:
		RouteSigns.reward(self, at, radius, _rewards.get(point, -1), Color(tone, light))
