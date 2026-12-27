class_name HubSortie
extends Control

# Where to set out, as a vista: the chosen chapter's painting is the whole
# screen, as if she stood at its gate, and it is a place: its fires flicker,
# the light at its way in swells and falls, mist drifts through it and motes
# float in its air (vista.gdshader; what lives where in each painting is
# PLACES). Turning to another chapter turns the head: one place slides off
# as the next comes in from the side turned to.
#
# The way in, at the right of every painting, is what the eye goes to, so
# all that is told stands at the lower left: the chapter's name; the way
# through it, a mark for each floor (those reached filled) with the boss at
# its end (a dark shape until met), and how far it has been taken in words;
# and the chapters as small views, each its painting seen through a stone
# window (vista_view.gdshader), the one turned to lit and larger, a star by
# the number of each one cleared, chains and a seal over those not open. At
# the lower right are the one action, a crest button (CrestButton), and what
# she carries under it. Once the ending has opened the difficulty steps,
# the step stands over the button with the echo it brings back and all it
# lays on her, a line each, the one it adds brightest.
#
# A sealed chapter is dark and still. It can be turned to, to read what
# opens it, and there is no button.
#
# Setting out is shown by the game's cover (SceneTransition), which takes
# the painting as it stands here (outlook()) and goes into its way in.
#
# Left and right (the d-pad, the left stick) and the wheel turn from chapter
# to chapter, Q / E (LB / RB) change the step, and Enter (A) sets out at
# once. The pointer chooses a chapter by its view, the step by its arrows,
# and sets out with the button.
#
# The page is one focusable control that draws itself in a design space of
# 1520x686 scaled to its rect, in the colours and faces of the theme's
# Vista type. The painting and its shades are drawn by a child that covers
# the whole screen, behind the hub's title and keys; the button is a node.
# The pointer acts through zones named while drawing, which also carry the
# tooltips (a chapter's name, the boss's, what she carries).

signal departure_requested(chapter: ChapterData)
# The chosen chapter, when it is open: the lobby shows it next.
signal chapter_chosen(chapter: ChapterData)
# Another chapter turned to, open or not.
signal turned
# The difficulty step chosen to set out at.
signal step_chosen(step: int)

const DESIGN := Vector2(1520.0, 686.0)
# Where across each chapter's painting its small view looks: on the way in,
# the lit stair or gate each painting is drawn round.
const VIEW_FOCUS := {
	&"ash_corridor": 0.8,
	&"gale_woods": 0.84,
	&"amethyst_mausoleum": 0.73,
	&"abyss_of_echoes": 0.74,
}
# What lives in each chapter's painting, in the painting's UV: the way in
# (the gate, stair or door it is drawn round) with how far its light reaches
# and that light's colour, its fires (where each burns, and how far its
# light reaches as a share of the painting's height), its mist (the alpha is
# how thick), and the motes in its air (their colour, and the way they
# drift).
const PLACES := {
	&"ash_corridor": {
		way = Vector2(0.8, 0.46), reach = 0.17, light = Color(1.0, 0.72, 0.38),
		fires = [Vector3(0.755, 0.49, 0.06), Vector3(0.872, 0.49, 0.06), Vector3(0.807, 0.44, 0.045)],
		mist = Color(0.72, 0.76, 0.84, 0.2), motes = Color(0.94, 0.88, 0.72), drift = Vector2(0.25, -1.0),
	},
	&"gale_woods": {
		way = Vector2(0.855, 0.45), reach = 0.17, light = Color(1.0, 0.74, 0.4),
		fires = [Vector3(0.773, 0.49, 0.065), Vector3(0.912, 0.47, 0.065)],
		mist = Color(0.66, 0.8, 0.8, 0.22), motes = Color(0.8, 0.84, 0.5), drift = Vector2(-1.0, 0.45),
	},
	&"amethyst_mausoleum": {
		way = Vector2(0.735, 0.6), reach = 0.14, light = Color(0.6, 1.0, 0.8),
		fires = [Vector3(0.175, 0.4, 0.07), Vector3(0.068, 0.52, 0.05), Vector3(0.545, 0.17, 0.06), Vector3(0.95, 0.18, 0.05), Vector3(0.965, 0.46, 0.06), Vector3(0.89, 0.61, 0.05)],
		mist = Color(0.62, 0.56, 0.78, 0.18), motes = Color(0.8, 0.68, 1.0), drift = Vector2(0.0, -1.0),
	},
	&"abyss_of_echoes": {
		way = Vector2(0.775, 0.2), reach = 0.15, light = Color(1.0, 0.82, 0.45),
		fires = [],
		mist = Color(0.42, 0.36, 0.5, 0.16), motes = Color(1.0, 0.84, 0.48), drift = Vector2(0.1, -1.0),
	},
}
const FIRES := 6
const VISTA_SHADER := preload("res://ui/vista/vista.gdshader")
const VIEW_SHADER := preload("res://ui/vista/vista_view.gdshader")
const VIEW_FRAME: Texture2D = preload("res://art/hub/sortie/view_frame.png")
const VIEW_HOLE: Texture2D = preload("res://art/hub/sortie/view_hole.png")
const VIEW_SEAL: Texture2D = preload("res://art/hub/sortie/view_seal.png")
const MEDAL: Texture2D = preload("res://art/hub/lobby/icon_departure.png")
# A chapter's view: the stone window's size, how much of the painting's
# height is behind it, how much larger the one turned to stands, how bright
# the others and the sealed ones are, and how fast a view answers.
const VIEW := Vector2(150.0, 76.0)
const VIEW_GAP := 18.0
const VIEW_TOP := 556.0
const VIEW_CROP := 0.56
const VIEW_CHOSEN := 1.13
const VIEW_REST := 0.5
const VIEW_SEALED := 0.4
const VIEW_EASE := 14.0
const SEAL_SHARE := 0.66
# Where the words begin at the left, and the column at the right.
const EDGE := 56.0
const COLUMN := 1044.0
const COLUMN_WIDTH := 436.0
# The button's room: a crest button is 84 tall, its words in the middle.
const BUTTON := Rect2(COLUMN, 540.0, COLUMN_WIDTH, 84.0)
# The step's row, over the button, and how far apart its lines stand.
const STEP_ROW := Rect2(COLUMN + 14.0, 474.0, COLUMN_WIDTH - 26.0, 52.0)
const STEP_LINE := 30.0
# The way through a chapter: where it begins, how far apart its floors are,
# and the size of a floor's mark and of the boss's seat.
const WAY_START := Vector2(EDGE + 10.0, 486.0)
const WAY_GAP := 50.0
const WAY_MARK := 7.0
const WAY_SEAT := 27.0
const TITLE_ROOM := 900.0
const OUTLINE := 8
const TILE := 44.0
const TURN_TIME := 0.32
const DEPART_TIME := 0.9
const REFUSE_TIME := 0.3
# The painting runs this far past the screen's edges, to cover it as the
# page slides in.
const VISTA_MARGIN := 40.0

var meta: MetaProgress
var selected := 0
var step := 0
# What the page tells of the chosen chapter: {number, name, state, open,
# cleared, layers, reached, boss, opener, steps, step_echo, step_hint,
# constraints}.
var told := {}
# What she carries, [emblem key, name] each.
var gear: Array = []
var action_button: Button
var _vista: ColorRect
var _look: ShaderMaterial
var _motes: CPUParticles2D
# The chapters' views, their seals, and how far each is the one turned to.
var _views: Array[TextureRect] = []
var _seals: Array[TextureRect] = []
var _view_share: Array[float] = []
# The dark the step is read on.
var _fall: GradientTexture2D
# The chapter the cursor came from, and the one set out for (-1: none).
var _from := 0
var _departed := -1
var _clock := 0.0
var _kicks := {}
# [rect, id or null, tooltip] of every place the pointer can act on or ask about.
var _zones: Array = []
var _hover: Variant = null
var _origin := Vector2.ZERO
var _zoom := 1.0
var _quiet := true


func _ready() -> void:
	theme_type_variation = &"Vista"
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_look = ShaderMaterial.new()
	_look.shader = VISTA_SHADER
	_look.set_shader_parameter(&"shade", get_theme_color(&"shade"))
	_vista = ColorRect.new()
	_vista.name = "Vista"
	_vista.color = get_theme_color(&"night")
	_vista.material = _look
	_vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vista.show_behind_parent = true
	add_child(_vista)
	_build_motes()
	_build_views()
	_fall = _build_fall()
	# Setting out is this screen's moment: the crest with the departure's
	# medallion and its words large on the way in. The focus stays on the page, so Enter there and the button are one.
	var crest := CrestButton.new()
	crest.medal = MEDAL
	action_button = crest
	action_button.name = "SetOut"
	action_button.focus_mode = Control.FOCUS_NONE
	action_button.pressed.connect(set_out)
	add_child(action_button)
	UIMotion.bind_buttons(self)
	resized.connect(_fit)
	theme_changed.connect(_fit)
	visibility_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit.call_deferred)
	_fit()


# Places the design space in the rect, and the painting and the button with it.
func _fit() -> void:
	if _vista == null or size.x <= 0.0 or size.y <= 0.0:
		return
	_zoom = minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_origin = ((size - DESIGN * _zoom) * 0.5).round()
	# The painting covers the screen, wherever in it the page stands.
	var screen := Rect2(Vector2.ZERO, size)
	if is_inside_tree():
		screen = get_global_transform().affine_inverse() * get_viewport_rect()
	_vista.position = screen.position - Vector2.ONE * VISTA_MARGIN
	_vista.size = screen.size + Vector2.ONE * VISTA_MARGIN * 2.0
	action_button.position = _origin + BUTTON.position * _zoom
	action_button.size = BUTTON.size * _zoom
	_motes.position = _vista.size * 0.5
	_motes.emission_rect_extents = _vista.size * 0.5
	_place_views()
	queue_redraw()


# A soft dark, thickest in its middle.
func _build_fall() -> GradientTexture2D:
	var shade := get_theme_color(&"shade")
	var thins := Gradient.new()
	thins.set_color(0, Color(shade, 0.86))
	thins.set_color(1, Color(shade, 0.0))
	thins.add_point(0.55, Color(shade, 0.6))
	var fall := GradientTexture2D.new()
	fall.gradient = thins
	fall.fill = GradientTexture2D.FILL_RADIAL
	fall.fill_from = Vector2(0.5, 0.5)
	fall.fill_to = Vector2(1.0, 0.5)
	return fall


# Motes in the place's air: dust, leaves, sparks, by its chapter.
func _build_motes() -> void:
	_motes = CPUParticles2D.new()
	_motes.amount = 34
	_motes.lifetime = 8.0
	_motes.preprocess = 8.0
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes.spread = 34.0
	_motes.gravity = Vector2.ZERO
	_motes.initial_velocity_min = 8.0
	_motes.initial_velocity_max = 26.0
	_motes.scale_amount_min = 1.4
	_motes.scale_amount_max = 3.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 0.5))
	fade.add_point(0.75, Color(1, 1, 1, 0.5))
	_motes.color_ramp = fade
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_motes.material = additive
	_vista.add_child(_motes)


# A stone window for each chapter, its painting behind it and its seal over it.
func _build_views() -> void:
	for chapter in Chapters.ALL:
		var look := ShaderMaterial.new()
		look.shader = VIEW_SHADER
		look.set_shader_parameter(&"place", chapter.illustration)
		look.set_shader_parameter(&"hole", VIEW_HOLE)
		look.set_shader_parameter(&"glow_colour", get_theme_color(&"gold"))
		if chapter.illustration != null:
			var full := chapter.illustration.get_size()
			var part := Vector2(full.y * VIEW_CROP * VIEW.aspect(), full.y * VIEW_CROP)
			var from := (full - part) * Vector2(VIEW_FOCUS.get(chapter.id, 0.5), 0.5)
			look.set_shader_parameter(&"window", Vector4(from.x / full.x, from.y / full.y, part.x / full.x, part.y / full.y))
		var view := TextureRect.new()
		view.name = "View%d" % (_views.size() + 1)
		view.texture = VIEW_FRAME
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_SCALE
		view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		view.material = look
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(view)
		var seal := TextureRect.new()
		seal.name = "Seal"
		seal.texture = VIEW_SEAL
		seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		seal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.add_child(seal)
		_views.append(view)
		_seals.append(seal)
		_view_share.append(0.0)


# Where a chapter's view stands in the design space.
func _view_rect(index: int) -> Rect2:
	return Rect2(Vector2(EDGE + index * (VIEW.x + VIEW_GAP), VIEW_TOP), VIEW)


# The views in their places: the one turned to larger and lit, the sealed
# ones dim under their chains.
func _place_views() -> void:
	for index in _views.size():
		var view := _views[index]
		var rect := _view_rect(index)
		var share := _view_share[index]
		var open := meta != null and meta.chapter_open(Chapters.ALL[index])
		view.position = _origin + rect.position * _zoom
		view.size = rect.size * _zoom
		view.pivot_offset = view.size * 0.5
		view.scale = Vector2.ONE * lerpf(1.0, VIEW_CHOSEN, share)
		var bright := lerpf(VIEW_REST, 1.0, maxf(share, 0.55 if _hovered(&"chapter", index) else 0.0))
		var look := view.material as ShaderMaterial
		look.set_shader_parameter(&"bright", bright * (1.0 if open else VIEW_SEALED))
		look.set_shader_parameter(&"glow", share)
		_seals[index].visible = not open
		_seals[index].size = view.size * SEAL_SHARE
		_seals[index].position = (view.size - _seals[index].size) * 0.5 + Vector2(0.0, view.size.y * 0.04)


# --- What it tells ---

func refresh(current: MetaProgress, chapter: ChapterData, at_step: int = 0) -> void:
	meta = current
	step = clampi(at_step, 0, meta.steps_open())
	selected = maxi(0, Chapters.ALL.find(chapter))
	_from = selected
	_departed = -1
	_tell()


func chosen() -> ChapterData:
	return Chapters.ALL[selected]


# How far a chapter has been taken, as its view says it: 封印中, 未踏 or its record.
func state_of(index: int) -> String:
	var chapter := Chapters.ALL[index]
	if meta == null or not meta.chapter_open(chapter):
		return tr("封印中")
	var record := Chapters.record(meta, chapter)
	return tr("未踏") if record == tr("なし") else record


# What the chosen chapter is, how far it has been taken, the step, and
# whether it can be set out for.
func _tell() -> void:
	if meta == null or action_button == null:
		return
	var chapter := chosen()
	var open := meta.chapter_open(chapter)
	var key := Chapters.find(chapter.unlocked_by)
	var cleared := meta.clears_of(chapter.id) > 0
	var boss := chapter.boss.boss if chapter.boss != null else null
	var most := meta.steps_open()
	var hint := ""
	if most > 0 and step >= most and most < DifficultySteps.MAX:
		hint = tr("段階%dで%sを踏破すると、段階%dが開く") % [most, Chapters.short_name(Chapters.ALL.back()), most + 1]
	told = {
		number = Chapters.short_name(chapter), name = Chapters.title(chapter), state = state_of(selected),
		open = open, cleared = cleared, layers = chapter.layers,
		reached = chapter.layers + 1 if cleared else meta.best_of(chapter.id), boss = boss,
		opener = tr("%sを踏破すると開く") % (Chapters.short_name(key) if key != null else tr("前の章")), steps = most,
		step_echo = "" if step == 0 else DifficultySteps.echo_text(step), step_hint = hint,
		constraints = DifficultySteps.constraints(step),
	}
	gear = []
	var weapon := MetaProgress.find_weapon(meta.weapon)
	if weapon != null:
		gear.append([weapon.emblem, tr(weapon.display_name)])
	for id in meta.loadout:
		var skill := MetaProgress.find_skill(id)
		if skill != null:
			gear.append([skill.emblem, tr(skill.display_name)])
	var move := MetaProgress.find_special(meta.special)
	if move != null:
		gear.append([move.emblem, tr(move.display_name)])
	action_button.visible = open
	action_button.disabled = not open
	action_button.text = tr("出撃")
	_tell_place()
	queue_redraw()


# What lives in the chosen chapter's painting, told to the vista.
func _tell_place() -> void:
	var chapter := chosen()
	var place: Dictionary = PLACES.get(chapter.id, {})
	var fires := PackedVector3Array()
	for fire: Vector3 in place.get(&"fires", []):
		fires.append(fire)
	fires.resize(FIRES)
	_look.set_shader_parameter(&"fires", fires)
	_look.set_shader_parameter(&"way", place.get(&"way", Vector2(0.5, 0.5)))
	_look.set_shader_parameter(&"way_reach", place.get(&"reach", 0.16))
	_look.set_shader_parameter(&"way_colour", place.get(&"light", Color.WHITE))
	_look.set_shader_parameter(&"mist_colour", place.get(&"mist", Color(1, 1, 1, 0)))
	_look.set_shader_parameter(&"still", 0.0 if meta.chapter_open(chapter) else 1.0)
	_motes.color = place.get(&"motes", Color.WHITE)
	_motes.direction = place.get(&"drift", Vector2.UP)
	_motes.emitting = meta.chapter_open(chapter) and is_visible_in_tree()


# What setting out is shown leaving from: the painting as it stands on the
# screen now (the part of it seen), where its way in is and that light's
# colour, all in the painting's UV.
func outlook() -> Dictionary:
	var chapter := chosen()
	var place: Dictionary = PLACES.get(chapter.id, {})
	var seen := _window(selected)
	# The vista runs past the screen's edges; the screen sees its middle.
	var whole := _vista.size
	var edge := Vector2.ONE * VISTA_MARGIN / whole
	var screen := Vector4(seen.x + seen.z * edge.x, seen.y + seen.w * edge.y, seen.z * (1.0 - edge.x * 2.0), seen.w * (1.0 - edge.y * 2.0))
	return {&"chapter": chapter, &"window": screen, &"way": place.get(&"way", Vector2(0.5, 0.5)), &"light": place.get(&"light", Color.WHITE)}


# Turns to a chapter.
func choose(index: int) -> void:
	var to := clampi(index, 0, Chapters.ALL.size() - 1)
	if to == selected:
		return
	_from = selected
	selected = to
	_tell()
	_kick(&"move")
	_sound(&"ui_move")
	turned.emit()
	if meta != null and meta.chapter_open(chosen()):
		chapter_chosen.emit(chosen())


# Enter (A) and the button: sets out for the chosen chapter, unless sealed.
func set_out() -> void:
	if meta == null or not meta.chapter_open(chosen()):
		_kick(&"refuse")
		GameAudio.play(self, &"ui_deny", -18.0)
		return
	_departed = selected
	_kick(&"depart")
	departure_requested.emit(chosen())


# A difficulty step chosen (Q / E, LB / RB or the arrows), kept within those open.
func choose_step(level: int) -> void:
	if meta == null:
		return
	var chosen_step := clampi(level, 0, meta.steps_open())
	if chosen_step == step:
		return
	step = chosen_step
	GameAudio.play(self, &"ui_move", -18.0)
	step_chosen.emit(step)
	_tell()
	_kick(&"step")


func focus_selected() -> void:
	grab_focus()


# Opening the page: the name rises into place.
func play_entrance() -> void:
	_from = selected
	_kick(&"move")


# How far through the moment of setting out the page is (0 to 1; 1 once over).
func moment() -> float:
	if _departed < 0:
		return 1.0
	return clampf(_since(&"depart") / DEPART_TIME, 0.0, 1.0)


func _sound(cue: StringName) -> void:
	if not _quiet and is_visible_in_tree():
		GameAudio.play(self, cue, -22.0)


# --- Clock ---

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_quiet = false
	_clock += delta
	for index in _view_share.size():
		_view_share[index] = lerpf(_view_share[index], 1.0 if index == selected else 0.0, 1.0 - exp(-delta * VIEW_EASE))
	_place_views()
	_show_vista()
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
		_hover = _zone_at(event.position)
		return
	if event is InputEventMouseButton:
		if not event.pressed:
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				grab_focus()
				var zone: Variant = _zone_at(event.position)
				if zone != null and (zone as Array)[1] != null:
					_press((zone as Array)[1])
				accept_event()
			MOUSE_BUTTON_WHEEL_UP:
				choose(selected - 1)
				accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				choose(selected + 1)
				accept_event()
		return
	var handled := true
	if event.is_action_pressed(&"ui_left", true):
		choose(selected - 1)
	elif event.is_action_pressed(&"ui_right", true):
		choose(selected + 1)
	elif event.is_action(&"ui_accept"):
		# Enter held on the lobby opened this page: its repeats must not set out.
		if event.is_pressed() and not event.is_echo():
			set_out()
	elif _pressed(event, KEY_Q, JOY_BUTTON_LEFT_SHOULDER):
		choose_step(step - 1)
	elif _pressed(event, KEY_E, JOY_BUTTON_RIGHT_SHOULDER):
		choose_step(step + 1)
	else:
		handled = false
	if handled:
		accept_event()


func _pressed(event: InputEvent, key: Key, button: int) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and event.keycode == key
	return event is InputEventJoypadButton and event.pressed and event.button_index == button


func _press(id: Variant) -> void:
	var what: Array = id
	match what[0]:
		&"chapter":
			choose(what[1])
		&"step":
			choose_step(what[1])


func _zone(rect: Rect2, id: Variant, tip := "") -> void:
	_zones.append([rect, id, tip])


func _zone_at(point: Vector2) -> Variant:
	var at := (point - _origin) / _zoom
	for index in range(_zones.size() - 1, -1, -1):
		if (_zones[index][0] as Rect2).has_point(at):
			return _zones[index]
	return null


func _get_tooltip(at_position: Vector2) -> String:
	var zone: Variant = _zone_at(at_position)
	return (zone as Array)[2] if zone != null else ""


func _hovered(kind: StringName, what: int) -> bool:
	if not _hover is Array or not (_hover as Array)[1] is Array:
		return false
	var id: Array = (_hover as Array)[1]
	return id[0] == kind and id[1] == what


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = null


# --- The painting ---

func _colour(item: StringName, share := 1.0) -> Color:
	var colour := get_theme_color(item)
	return Color(colour, colour.a * share)


# The part of a chapter's painting the vista sees (x, y, width, height of
# its UV): the painting covers the vista and drifts slowly within it.
func _window(index: int) -> Vector4:
	var art := Chapters.ALL[index].illustration
	if art == null or _vista.size.x <= 0.0:
		return Vector4(0.0, 0.0, 1.0, 1.0)
	var room := _vista.size
	var full := art.get_size()
	var part := room / (maxf(room.x / full.x, room.y / full.y) * 1.04)
	var drift := Vector2(0.5 + 0.06 * sin(_clock * 0.11 + index), 0.5 + 0.05 * cos(_clock * 0.09))
	var from := (full - part) * drift
	return Vector4(from.x / full.x, from.y / full.y, part.x / full.x, part.y / full.y)


# The vista as it stands this frame: the place turned to, the one turned
# from under it while the head still turns, each in its own light.
func _show_vista() -> void:
	if meta == null:
		return
	var to := Chapters.ALL[selected]
	var from := Chapters.ALL[_from]
	_look.set_shader_parameter(&"place", to.illustration)
	_look.set_shader_parameter(&"place_from", from.illustration)
	_look.set_shader_parameter(&"window", _window(selected))
	_look.set_shader_parameter(&"window_from", _window(_from))
	_look.set_shader_parameter(&"tint", _colour(&"art_open" if meta.chapter_open(to) else &"art_locked"))
	_look.set_shader_parameter(&"tint_from", _colour(&"art_open" if meta.chapter_open(from) else &"art_locked"))
	_look.set_shader_parameter(&"turn", _eased(&"move", TURN_TIME) if _from != selected else 1.0)
	_look.set_shader_parameter(&"side", 1.0 if selected >= _from else -1.0)
	_look.set_shader_parameter(&"clock", _clock)
	if to.illustration != null:
		_look.set_shader_parameter(&"aspect", to.illustration.get_size().aspect())


# --- Drawing ---

func _face(item: StringName) -> Font:
	return get_theme_font(item)


func _size(item: StringName) -> int:
	return get_theme_font_size(item)


# Words over the painting, with a soft dark round them where it may be light.
func _words(at: Vector2, words: String, face: StringName, size: StringName, colour: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string_outline(_face(face), at, words, align, width, _size(size), OUTLINE, _colour(&"shade", 0.5 * colour.a))
	draw_string(_face(face), at, words, align, width, _size(size), colour)


func _width(words: String, face: StringName, size: StringName) -> float:
	return _face(face).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(size)).x


# A picture kept whole and centred in a rect.
func _fit_picture(rect: Rect2, art: Texture2D, tint := Color.WHITE) -> void:
	if art == null:
		return
	var full := art.get_size()
	var held := full * minf(rect.size.x / full.x, rect.size.y / full.y)
	draw_texture_rect(art, Rect2(rect.get_center() - held * 0.5, held), false, tint)


func _draw() -> void:
	_zones.clear()
	if meta == null or told.is_empty():
		return
	draw_set_transform(_origin, 0.0, Vector2.ONE * _zoom)
	var share := _eased(&"move", TURN_TIME)
	_draw_name(share)
	if told.open:
		_draw_way(share)
	_draw_views()
	if told.open:
		_draw_gear()
		_draw_step()
	draw_set_transform(Vector2.ZERO)


# The chosen chapter's name, and under one that is sealed what opens it.
func _draw_name(share: float) -> void:
	var rise := 14.0 * (1.0 - share)
	# A long name (in a script written with spaces) is set smaller to fit.
	var title: String = told.name
	var size := _size(&"title_size")
	var wide := _face(&"title_font").get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if wide > TITLE_ROOM:
		size = int(size * TITLE_ROOM / wide)
	draw_string(_face(&"title_font"), Vector2(EDGE - 4.0, 420.0 + rise), title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, _colour(&"pale" if told.open else &"dim", share))
	if not told.open:
		_words(Vector2(EDGE, WAY_START.y + 9.0 + rise), told.opener, &"title_font", &"state_size", _colour(&"warn", share))


# The way through the chosen chapter: a mark for each floor, those reached
# filled, and the boss at its end; gold once it has been cleared. How far it
# has been taken is said after it.
func _draw_way(share: float) -> void:
	var layers: int = told.layers
	var reached: int = told.reached
	var tint := _colour(&"gold" if told.cleared else &"pale", share)
	var faint := _colour(&"dim", 0.85 * share)
	var start := WAY_START + Vector2(0.0, 14.0 * (1.0 - share))
	var seat := start + Vector2(layers * WAY_GAP + WAY_SEAT * 0.5, 0.0)
	for index in layers:
		var from := start + Vector2(index * WAY_GAP, 0.0)
		draw_line(from, from + Vector2(WAY_GAP, 0.0), tint if index + 1 < reached else faint, 2.0, true)
	for index in layers:
		var spot := start + Vector2(index * WAY_GAP, 0.0)
		draw_circle(spot, WAY_MARK, tint if index < reached else _colour(&"night", share), true, -1.0, true)
		if index >= reached:
			draw_arc(spot, WAY_MARK - 1.0, 0.0, TAU, 24, faint, 1.5, true)
	draw_circle(seat, WAY_SEAT, _colour(&"slate", share), true, -1.0, true)
	var boss: FoeData = told.boss
	if boss != null:
		var met := meta.has_met(boss.id)
		_fit_picture(Rect2(seat - Vector2.ONE * (WAY_SEAT - 4.0), Vector2.ONE * (WAY_SEAT - 4.0) * 2.0), HubCodex.tile_picture(boss.visual_id, met, boss.tint), Color(1.0, 1.0, 1.0, share))
		_zone(Rect2(seat - Vector2.ONE * WAY_SEAT, Vector2.ONE * WAY_SEAT * 2.0), null, tr(boss.display_name) if met else "")
	draw_arc(seat, WAY_SEAT, 0.0, TAU, 48, tint if reached > layers else faint, 2.0, true)
	_words(seat + Vector2(WAY_SEAT + 18.0, 9.0), told.state, &"title_font", &"state_size", tint)


# What is written under the chapters' views (the views themselves are the
# stone windows, _place_views()): each one's number, and a star beside the
# number of one cleared.
func _draw_views() -> void:
	for index in Chapters.ALL.size():
		var chapter := Chapters.ALL[index]
		var rect := _view_rect(index)
		var number := Chapters.short_name(chapter)
		_words(Vector2(rect.position.x, rect.end.y + 30.0), number, &"font", &"body_size", _colour(&"gold") if index == selected else _colour(&"pale", 0.8 if meta.chapter_open(chapter) else 0.62), HORIZONTAL_ALIGNMENT_CENTER, VIEW.x)
		if meta.clears_of(chapter.id) > 0:
			HubUI.mark(self, Vector2(rect.get_center().x + _width(number, &"font", &"body_size") * 0.5 + 12.0, rect.end.y + 24.0), 5.0, _colour(&"gold"))
		_zone(rect.grow_individual(0.0, 0.0, 0.0, 38.0), [&"chapter", index], "%s　%s" % [Chapters.title(chapter), state_of(index)])


# What she carries, under the button.
func _draw_gear() -> void:
	var left := BUTTON.get_center().x - (gear.size() * (TILE + 10.0) - 10.0) * 0.5
	for index in gear.size():
		var rect := Rect2(Vector2(left + index * (TILE + 10.0), BUTTON.end.y + 10.0), Vector2.ONE * TILE)
		_fit_picture(rect, EmblemIcons.texture(gear[index][0]))
		_zone(rect, null, gear[index][1])


# The difficulty step, over the button: its arrows round the number and the
# echo it brings back; above them all it lays on her, the one it adds
# brightest, and how the next step opens. Nothing before the steps open.
func _draw_step() -> void:
	var most: int = told.steps
	if most == 0:
		return
	var lines: Array[Array] = []
	if not (told.step_hint as String).is_empty():
		lines.append([told.step_hint, _colour(&"dim"), &"font"])
	for constraint: String in told.constraints:
		lines.append([constraint, _colour(&"pale", 0.8), &"font"])
	if step == 0:
		lines.append([tr("制約なし"), _colour(&"dim"), &"font"])
	else:
		# What this step adds stands out by its weight as well as its light.
		lines.back()[1] = _colour(&"pale")
		lines.back()[2] = &"bold_font"
	var tall := STEP_ROW.size.y + lines.size() * STEP_LINE
	draw_texture_rect(_fall, Rect2(STEP_ROW.position.x - 170.0, STEP_ROW.end.y - tall * 1.5 - 60.0, STEP_ROW.size.x + 320.0, tall * 1.8 + 100.0), false)
	var y := STEP_ROW.position.y - 18.0
	for index in lines.size():
		# How the next one opens stands a little off from what this one lays on.
		var off := STEP_LINE * 0.4 if index == 0 and not (told.step_hint as String).is_empty() else 0.0
		_words(Vector2(STEP_ROW.position.x, y - (lines.size() - 1 - index) * STEP_LINE - off), lines[index][0], lines[index][2], &"body_size", lines[index][1])
	var base := STEP_ROW.position.y + 34.0
	var word := tr("段階")
	_words(Vector2(STEP_ROW.position.x, base), word, &"font", &"body_size", _colour(&"dim"))
	var x := STEP_ROW.position.x + _width(word, &"font", &"body_size") + 8.0
	for side: int in [-1, 1]:
		var to := step + side
		var there := to >= 0 and to <= most
		var arrow := Rect2(Vector2(x if side < 0 else x + 84.0, STEP_ROW.position.y + 6.0), Vector2(40.0, 40.0))
		_words(Vector2(arrow.position.x, base + 2.0), "◀" if side < 0 else "▶", &"font", &"state_size", _colour(&"pale", (1.0 if _hovered(&"step", to) else 0.8) if there else 0.35), HORIZONTAL_ALIGNMENT_CENTER, arrow.size.x)
		if there:
			_zone(arrow, [&"step", to])
	var pop := 1.0 + 0.25 * (1.0 - _eased(&"step", UIMotion.GOLD_TIME))
	draw_string(_face(&"title_font"), Vector2(x + 36.0, base + 6.0), str(step), HORIZONTAL_ALIGNMENT_CENTER, 52.0, int(_size(&"step_size") * pop), _colour(&"gold"))
	_words(Vector2(STEP_ROW.position.x, base), told.step_echo, &"bold_font", &"state_size", _colour(&"blue"), HORIZONTAL_ALIGNMENT_RIGHT, STEP_ROW.size.x)
