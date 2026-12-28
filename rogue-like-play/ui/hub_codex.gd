class_name HubCodex
extends Control

# The bestiary: one foe at a time, standing large in the place it is met in.
# The painting of its chapter is the whole screen (vista.gdshader, darkened),
# and the foe stands at its left in that place's light. At the right are its
# name, how it behaves and its few figures, and under them the ways it can
# be seen: its painting first, then the foe alive (a FightStage): hunting
# her, standing beside her, and each of its attacks. Choosing one of those
# puts the real fight where the painting stood, melting into the place at
# its edges, with the attack's figures at its foot.
#
# Along the foot every foe there is stands as a small face, the crowd, the
# elites and the bosses, each kind with its tally; the one shown is larger,
# in a ring, and a dot marks those met and not looked up since. A foe not
# met is a black shape against the light, its kind and nothing else told.
#
# Left and right go from foe to foe, up and down along the ways it can be
# seen, Q / E (LB / RB) from kind to kind, and Z (X) brings the fight nearer.
# The pointer chooses a face, a way or a kind.
#
# The page is one focusable control that draws itself in a design space of
# 1520x686 scaled to its rect, in the theme's Bestiary type (the departure's
# Vista with this page's sizes). What lies behind its words are children
# drawn under it, in this order: the place, the light, the foe, the fight,
# and the dark the words stand on. The pointer acts through zones named
# while drawing.

const VISTA_SHADER := preload("res://ui/vista/vista.gdshader")
const FLAT := preload("res://ui/flat_shape.gdshader")
# The shade of a foe not met where its picture is drawn small (tile_picture).
const SHADOW := Color(0.0, 0.0, 0.0, 0.85)
const DESIGN := Vector2(1520.0, 686.0)
# The whole screen in the design space, with a margin for the page's slide.
const SCREEN := Rect2(-80.0, -153.0, 1680.0, 980.0)
# Which part of its chapter's painting is seen (its UV): one of negative
# width is seen mirrored, so that its open side lies behind the words.
const SEEN := {
	&"ash_corridor": Vector4(0.95, 0.24, -0.73, 0.73),
	&"gale_woods": Vector4(0.95, 0.24, -0.73, 0.73),
	&"amethyst_mausoleum": Vector4(0.19, 0.265, 0.73, 0.73),
	&"abyss_of_echoes": Vector4(0.95, 0.265, -0.73, 0.73),
}
# How bright the place is behind the foe, and behind one not met.
const DUSK := Color(0.42, 0.42, 0.46)
const DUSK_UNMET := Color(0.36, 0.36, 0.4)
# Where the foe's feet are, the most room it has, and the share of that room
# each kind takes.
const FOOT := Vector2(430.0, 577.0)
const ROOM := Vector2(640.0, 540.0)
const KIND_SHARE: Array[float] = [0.86, 0.94, 1.0]
# The fight: it runs off the screen at the left and the top, and melts into
# the place at the right and the foot.
const WATCH := Rect2(-100.0, -173.0, 1130.0, 800.0)
const WATCH_MELT := Vector4(0.0, 0.0, 0.2, 0.2)
# World px across in its close view, and when the two only stand.
const CLOSE_VIEW := 460.0
const STILL_VIEW := 540.0
# World px across for each px of the reach of a blow all round.
const RING_VIEW := 3.8
# The words at the right.
const COLUMN := 960.0
const COLUMN_WIDTH := 540.0
const NAME_LINE := 32.0
const EPITHET_DROP := 36.0
const ACCOUNT_DROP := 44.0
const ACCOUNT_STEP := 29.0
const FIGURES_DROP := 44.0
const WAYS_DROP := 54.0
const WAY_STEP := 42.0
const WAYS_FOOT := 578.0
# How far the line under the chosen way runs: past its words, short of the
# column, so it does not read as a rule under a heading.
const WAY_LINE := 300.0
const FIGURE_GAP := 30.0
# The attack's figures, at the fight's foot.
const ATTACK_LINE := 572.0
# Every foe's face, along the foot of the page.
const FACES := Rect2(10.0, 634.0, 1500.0, 60.0)
const FACES_HEAD := 620.0
const KIND_GAP := 36.0
const CHOSEN_FACE := 30.0
# How far the faces beside the chosen one stand aside for it.
const ASIDE := 15.0
const OUTLINE := 6
const TURN_TIME := UIMotion.ENTER_TIME
const PLACE_TIME := 0.5
# The foe breathes: its height swells by this share, a breath lasting
# BREATH_TIME seconds.
const BREATH := 0.012
const BREATH_TIME := 3.2

# Pages newly opened were noted on the progress (it is to be saved).
signal noted
# What the page's keys do has changed: a foe met or not, a fight or not.
signal view_changed

var meta: MetaProgress
# The foe shown (an index in FoeCatalog.FOES), the way it is seen (an index
# in motions_of(); 0 is its painting), and whether from close by.
var place := 0
var motion := 0
var close := false
var stage: FightStage
# What is told of it: {foe, known, name, epithet, kind, stats, account,
# fresh} (stats: [key, name, value] each).
var told := {}
var _motions: Array = []
var _noted_any := false
var _vista: ColorRect
var _look: ShaderMaterial
var _light: Control
var _figure: Node2D
var _portrait: Sprite2D
var _shade: Sprite2D
var _flat: ShaderMaterial
var _veil: Control
var _soft: GradientTexture2D
# Every foe's face, and its shape alone, as FoeCatalog.FOES lists them.
var _icons: Array[Texture2D] = []
var _shapes: Array[Texture2D] = []
# The chapters whose places are shown and turned from.
var _home: ChapterData
var _home_from: ChapterData
# Where the row of faces is opened, following the chosen one.
var _spot := 0.0
var _clock := 0.0
var _kicks := {}
var _way := 0.0
var _zones: Array = []
var _hover: Variant = null
var _origin := Vector2.ZERO
var _zoom := 1.0
var _fade := 1.0
var _slide := 0.0
var _quiet := true


func _ready() -> void:
	theme_type_variation = &"Bestiary"
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_soft = _build_soft()
	for foe in FoeCatalog.FOES:
		_icons.append(EnemySprites.codex_icon(foe.visual_id))
		_shapes.append(EnemySprites.codex_icon(foe.visual_id, false))
	_look = ShaderMaterial.new()
	_look.shader = VISTA_SHADER
	# Its words stand at the right: the page lays its own dark (_draw_veil).
	_look.set_shader_parameter(&"falls", Vector3.ZERO)
	_vista = ColorRect.new()
	_vista.name = "Vista"
	_vista.material = _look
	_behind(_vista)
	_light = Control.new()
	_light.name = "Light"
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = additive
	_light.draw.connect(_draw_light)
	_behind(_light)
	_figure = Node2D.new()
	_figure.name = "Figure"
	_figure.show_behind_parent = true
	add_child(_figure)
	_shade = Sprite2D.new()
	_shade.name = "Shade"
	_shade.texture = _soft
	_figure.add_child(_shade)
	_portrait = Sprite2D.new()
	_portrait.name = "Portrait"
	_portrait.centered = false
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_figure.add_child(_portrait)
	_flat = ShaderMaterial.new()
	_flat.shader = FLAT
	stage = FightStage.new()
	stage.name = "Watch"
	stage.hide()
	_behind(stage)
	stage.melt(WATCH_MELT)
	_veil = Control.new()
	_veil.name = "Veil"
	_veil.draw.connect(_draw_veil)
	_behind(_veil)
	visibility_changed.connect(_on_page_shown)
	resized.connect(_fit)
	theme_changed.connect(_fit)
	_fit()


# A child drawn under the page's own drawing.
func _behind(child: Control) -> void:
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	child.show_behind_parent = true
	add_child(child)


# A soft round spot, for the lights and the shadow under the foe.
func _build_soft() -> GradientTexture2D:
	var thins := Gradient.new()
	thins.set_color(0, Color.WHITE)
	thins.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	thins.add_point(0.45, Color(1.0, 1.0, 1.0, 0.35))
	var spot := GradientTexture2D.new()
	spot.gradient = thins
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	return spot


# Places the design space in the rect, and what lies behind it.
func _fit() -> void:
	if _veil == null or size.x <= 0.0 or size.y <= 0.0:
		return
	_zoom = minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_origin = ((size - DESIGN * _zoom) * 0.5).round()
	_vista.position = _origin + SCREEN.position * _zoom
	_vista.size = SCREEN.size * _zoom
	stage.position = _origin + WATCH.position * _zoom
	stage.size = WATCH.size * _zoom
	_shade.modulate = _colour(&"shade", 0.95)
	_place_figure()
	_light.queue_redraw()
	_veil.queue_redraw()
	queue_redraw()


func refresh(current: MetaProgress) -> void:
	meta = current
	_quiet = true
	_tell()
	_quiet = false
	queue_redraw()


# --- What it tells ---

func known(foe: FoeData) -> bool:
	return meta != null and meta.has_met(foe.id)


# [met, all] of a kind.
func tally(kind: int) -> Array[int]:
	var met := 0
	var all := 0
	for foe in FoeCatalog.FOES:
		if FoeCatalog.kind_of(foe) == kind:
			all += 1
			met += 1 if known(foe) else 0
	return [met, all]


func _tell() -> void:
	if meta == null:
		told = {}
		return
	var foe := FoeCatalog.FOES[place]
	var met := known(foe)
	told = {
		foe = foe, known = met, kind = FoeCatalog.kind_name(foe),
		name = tr(foe.display_name) if met else "",
		epithet = tr(foe.epithet) if met and not foe.epithet.is_empty() else "",
		account = tr(foe.description).get_slice("\n", 0) if met else "",
		stats = [["hp", "HP", foe.max_hp], ["contact", tr("ぶつかる力"), foe.contact_damage], ["speed", tr("速さ"), roundi(foe.speed)]] if met else [],
		fresh = met and meta.is_new(foe.id),
	}
	_stand(foe, met)
	_go_home(FoeCatalog.home(foe))
	# A foe met has ways to be seen; one not met has only its shape.
	_motions = HubCodex.motions_of(foe) if met else []
	motion = clampi(motion, 0, maxi(0, _motions.size() - 1))
	if met and is_visible_in_tree() and meta.note(foe.id):
		# Read only when it is seen: the base refreshes its pages while they
		# are hidden too.
		_noted_any = true
	_show_way()
	_light.queue_redraw()
	view_changed.emit()


# The ways a foe can be seen: [id, name, attack, whether it is an attack of
# its rage] each. Its painting, hunting her as in play, standing beside her
# for its size, and each of its attacks, named by what it is (a foe's data
# gives its attacks no names).
static func motions_of(foe: FoeData) -> Array:
	var ways := [[&"painting", "絵姿", null, false], [&"hunt", "実戦", null, false], [&"still", "大きさ比べ", null, false]]
	for attack in foe.attacks:
		ways.append([&"attack", attack_name(attack), attack, false])
	for attack in foe.phase_two_attacks:
		ways.append([&"attack", attack_name(attack), attack, true])
	return ways


# The name of a way as it is shown: an attack of its rage says so.
static func motion_name(way: Array) -> String:
	var name := TranslationServer.translate(way[1])
	return TranslationServer.translate("%s（怒り）") % name if way[3] else String(name)


static func _reach_of(attack: AttackData) -> float:
	return attack.projectile.distance if attack.projectile != null else attack.reach


# What an attack is, from its shape.
static func attack_name(attack: AttackData) -> String:
	if attack.projectile != null:
		return "弾を撃つ"
	if attack.lunge >= 60.0:
		return "飛びかかる"
	match attack.shape:
		AttackData.Shape.CIRCLE:
			return "周りを打つ"
		AttackData.Shape.LINE:
			return "突く"
	return "大きく薙ぐ" if attack.arc_degrees >= 150.0 else "斬りつける"


# The foe is seen alive, and not as its painting.
func watching() -> bool:
	return motion > 0 and motion < _motions.size()


# --- Going from one to another ---

# Another foe.
func go_to(to: int) -> void:
	to = clampi(to, 0, FoeCatalog.FOES.size() - 1)
	if to == place:
		return
	_way = 1.0 if to > place else -1.0
	place = to
	motion = 0
	_tell()
	_kick(&"turn")
	_sound(&"ui_move")
	queue_redraw()


# The first foe of a kind.
func turn_kind(to: int) -> void:
	go_to(_first_of(clampi(to, 0, FoeCatalog.KINDS.size() - 1)))


# Another way to see it. The one shown, chosen again, starts over.
func choose_motion(to: int) -> void:
	if _motions.is_empty():
		return
	to = posmod(to, _motions.size())
	if to == motion:
		stage.replay()
		return
	motion = to
	_kick(&"motion")
	_sound(&"ui_move")
	_show_way()
	view_changed.emit()
	queue_redraw()


func toggle_close() -> void:
	if not watching():
		return
	close = not close
	_sound(&"ui_move")
	_watch()
	view_changed.emit()


func focus_first() -> void:
	grab_focus()


func play_entrance() -> void:
	_way = 0.0
	_spot = place
	_kick(&"turn")


# Leaving the page: what it was showing stops, and pages newly opened are told.
func _on_page_shown() -> void:
	if is_visible_in_tree():
		return
	stage.halt()
	motion = 0
	close = false
	if _noted_any:
		_noted_any = false
		noted.emit()


func _sound(cue: StringName) -> void:
	if not _quiet and is_visible_in_tree():
		GameAudio.play(self, cue, -22.0)


# --- The fight ---

# The painting, or the fight in its room.
func _show_way() -> void:
	if stage == null:
		return
	_figure.visible = not watching()
	stage.visible = watching()
	if watching():
		_watch()
	else:
		stage.halt()


# How far apart the two stand for the way shown.
func _apart() -> float:
	var way: Array = _motions[motion]
	var attack: AttackData = way[2]
	if attack == null:
		return 300.0 if way[0] == &"hunt" else 130.0
	if attack.projectile != null:
		return clampf((attack.use_from + attack.use_until) * 0.5, 170.0, 330.0) if attack.use_until > 0.0 else 250.0
	if attack.lunge >= 60.0:
		return attack.reach * 0.85
	return maxf(attack.reach * 0.7, 46.0)


# Plays the way shown on the foe's own ground.
func _watch() -> void:
	if not watching() or not stage.visible:
		return
	var apart := _apart()
	var across := CLOSE_VIEW if close else (STILL_VIEW if _motions[motion][0] == &"still" else clampf(apart + 520.0, 640.0, 1000.0))
	var attack: AttackData = _motions[motion][2]
	if not close and attack != null and attack.shape == AttackData.Shape.CIRCLE and attack.projectile == null:
		# The whole of its ring is seen, between the screen's top and the faces.
		across = maxf(across, attack.reach * RING_VIEW)
	# The two stand in the middle of the room left of the words.
	var offset := Vector2(apart * 0.5 if close else 0.0, 0.0) + Vector2(across * 0.03, 0.0)
	stage.show_scene(_watch_scene, FoeCatalog.home_theme(told.foe), across, offset)


# The scene of the way shown: she on the left, the foe on the right.
func _watch_scene(area: StageArea) -> void:
	var foe: FoeData = told.foe
	var way: Array = _motions[motion]
	var apart := _apart()
	area.enter_hero(area.middle() + Vector2(-apart * 0.5, 12.0))
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	var attack: AttackData = way[2]
	if attack != null:
		var it := area.enter_foe(foe, area.middle() + Vector2(apart * 0.5, 0.0))
		area.at(0.8, area.strike_with.bind(it, attack))
		area.period = 0.8 + attack.duration() + (1.6 if attack.projectile != null else 1.2)
	elif way[0] == &"hunt":
		area.enter_foe(foe, area.middle() + Vector2(apart * 0.5, 0.0), true)
		area.period = 9.0
	else:
		area.enter_foe(foe, area.middle() + Vector2(apart * 0.5, 0.0))


# --- A foe's picture for the other screens ---

static var _tiles: Dictionary = {}


# The foe's picture for its tile, or its dark silhouette: always a square
# the figure fills, standing on its bottom edge, so every tile lays its picture
# and its name out alike whatever the figure's shape. A foe drawn in a tint
# of its own (a kin sharing another's rig) is shown in it. The departure's
# foes and the route map's are drawn with it.
static func tile_picture(visual_id: String, known: bool, tint: Color = Color.WHITE) -> Texture2D:
	var key := "%s:%s:%s" % [visual_id, known, tint.to_html()]
	if _tiles.has(key):
		return _tiles[key]
	var shown := EnemySprites.portrait(visual_id)
	if shown.is_empty():
		return null
	var image := (shown.texture as Texture2D).get_image()
	if image == null:
		return null
	image.decompress()
	image = image.get_region(Rect2i(shown.region))
	image.convert(Image.FORMAT_RGBA8)
	# Trimmed to the figure, so a small foe fills its tile as a large one does.
	var used := image.get_used_rect()
	if used.has_area():
		image = image.get_region(used)
	if not known:
		for y in image.get_height():
			for x in image.get_width():
				var alpha := image.get_pixel(x, y).a
				image.set_pixel(x, y, Color(SHADOW, alpha * SHADOW.a))
	elif tint != Color.WHITE:
		for y in image.get_height():
			for x in image.get_width():
				image.set_pixel(x, y, image.get_pixel(x, y) * tint)
	var side := maxi(image.get_width(), image.get_height())
	var square := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	square.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i((side - image.get_width()) / 2, side - image.get_height()))
	_tiles[key] = ImageTexture.create_from_image(square)
	return _tiles[key]


# --- The foe and its place ---

# The place of a chapter, turned to from the last one's.
func _go_home(to: ChapterData) -> void:
	if to == _home:
		return
	_home_from = _home if _home != null else to
	_home = to
	_kick(&"place")
	var lives: Dictionary = HubSortie.PLACES.get(to.id, {})
	var fires := PackedVector3Array(lives.get(&"fires", []))
	fires.resize(HubSortie.FIRES)
	_look.set_shader_parameter(&"fires", fires)
	_look.set_shader_parameter(&"way", lives.get(&"way", Vector2(0.5, 0.5)))
	_look.set_shader_parameter(&"way_reach", lives.get(&"reach", 0.16))
	_look.set_shader_parameter(&"way_colour", lives.get(&"light", Color.WHITE))
	_look.set_shader_parameter(&"mist_colour", lives.get(&"mist", Color(1, 1, 1, 0)))
	_look.set_shader_parameter(&"place", to.illustration)
	_look.set_shader_parameter(&"place_from", _home_from.illustration)
	_look.set_shader_parameter(&"window", SEEN.get(to.id, Vector4(0.0, 0.0, 1.0, 1.0)))
	_look.set_shader_parameter(&"window_from", SEEN.get(_home_from.id, Vector4(0.0, 0.0, 1.0, 1.0)))
	_look.set_shader_parameter(&"side", 1.0 if _way >= 0.0 else -1.0)
	if to.illustration != null:
		_look.set_shader_parameter(&"aspect", to.illustration.get_size().aspect())


# Stands a foe in the place: its painting, or its black shape when not met.
func _stand(foe: FoeData, met: bool) -> void:
	if _portrait == null:
		return
	var picture := EnemySprites.codex_portrait(foe.visual_id)
	if picture == null:
		picture = HubCodex.tile_picture(foe.visual_id, true)
	_portrait.texture = picture
	if picture != null:
		_portrait.offset = Vector2(-picture.get_width() * 0.5, -picture.get_height())
	_portrait.material = null if met else _flat
	_portrait.modulate = foe.tint if met else Color.WHITE
	_place_figure()


# Where the foe stands in the design space: as large as its kind's room
# holds, on the middle of its foot.
func figure_rect() -> Rect2:
	if _portrait == null or _portrait.texture == null:
		return Rect2(FOOT, Vector2.ZERO)
	var picture := _portrait.texture.get_size()
	var room := ROOM * KIND_SHARE[FoeCatalog.kind_of(FoeCatalog.FOES[place])]
	var held := picture * minf(room.x / picture.x, room.y / picture.y)
	return Rect2(FOOT.x - held.x * 0.5, FOOT.y - held.y, held.x, held.y)


func _place_figure() -> void:
	if _figure == null or _portrait == null or _portrait.texture == null:
		return
	var at := figure_rect()
	var fit := at.size.y / _portrait.texture.get_height()
	var breath := 1.0 + BREATH * (0.5 + 0.5 * sin(_clock * TAU / BREATH_TIME))
	_figure.position = _origin + Vector2(at.get_center().x + _slide, at.end.y) * _zoom
	_figure.scale = Vector2(1.0, breath) * fit * _zoom
	_figure.modulate.a = _fade
	_shade.position = Vector2(0.0, -14.0 / fit)
	_shade.scale = Vector2(at.size.x * 1.15, 90.0) / fit / _soft.get_size()
	_flat.set_shader_parameter(&"tint", Color(get_theme_color(&"night"), _fade))


# --- Clock ---

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	_fade = _eased(&"turn", TURN_TIME)
	_slide = 24.0 * _way * (1.0 - _fade)
	_spot = lerpf(_spot, place, 1.0 - exp(-16.0 * delta))
	if absf(_spot - place) < 0.002:
		_spot = place
	_place_figure()
	stage.modulate.a = _eased(&"motion", UIMotion.ENTER_TIME)
	_look.set_shader_parameter(&"clock", _clock)
	_look.set_shader_parameter(&"turn", _eased(&"place", PLACE_TIME))
	var dusk := DUSK if told.get("known", false) else DUSK_UNMET
	_look.set_shader_parameter(&"tint", dusk)
	_look.set_shader_parameter(&"tint_from", dusk)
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
				var id: Variant = _zone_at(event.position)
				if id != null:
					_press(id)
				accept_event()
			MOUSE_BUTTON_WHEEL_UP:
				go_to(place - 1)
				accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				go_to(place + 1)
				accept_event()
		return
	var kind := FoeCatalog.kind_of(FoeCatalog.FOES[place])
	var handled := true
	if event.is_action_pressed(&"ui_left", true):
		go_to(place - 1)
	elif event.is_action_pressed(&"ui_right", true):
		go_to(place + 1)
	elif event.is_action_pressed(&"ui_up", true):
		choose_motion(motion - 1)
	elif event.is_action_pressed(&"ui_down", true):
		choose_motion(motion + 1)
	elif _pressed(event, KEY_Q, JOY_BUTTON_LEFT_SHOULDER):
		turn_kind(kind - 1)
	elif _pressed(event, KEY_E, JOY_BUTTON_RIGHT_SHOULDER):
		turn_kind(kind + 1)
	elif _pressed(event, KEY_Z, JOY_BUTTON_X):
		toggle_close()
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
		&"kind":
			turn_kind(what[1])
		&"face":
			go_to(what[1])
		&"motion":
			choose_motion(what[1])


func _zone(rect: Rect2, id: Variant) -> void:
	_zones.append([rect, id])


func _zone_at(point: Vector2) -> Variant:
	var at := (point - _origin) / _zoom
	for index in range(_zones.size() - 1, -1, -1):
		if (_zones[index][0] as Rect2).has_point(at):
			return _zones[index][1]
	return null


func _hovered(what_kind: StringName, index: int) -> bool:
	if not _hover is Array:
		return false
	var what: Array = _hover
	return what[0] == what_kind and what[1] == index


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = null


# --- Drawing ---

func _colour(item: StringName, share := 1.0) -> Color:
	var colour := get_theme_color(item)
	return Color(colour, colour.a * share)


func _face(item: StringName) -> Font:
	return get_theme_font(item)


func _size(item: StringName) -> int:
	return get_theme_font_size(item)


func _words(at: Vector2, words: String, face: StringName, item: StringName, colour: Color) -> void:
	draw_string_outline(_face(face), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size(item), OUTLINE, _colour(&"shade", 0.5 * colour.a))
	draw_string(_face(face), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size(item), colour)


func _width(words: String, face: StringName, item: StringName) -> float:
	return _face(face).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(item)).x


# A rect on `on` whose colour runs from `first` to `last`, down it or across it.
func _fall(on: Control, rect: Rect2, first: Color, last: Color, across := false) -> void:
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	on.draw_polygon(corners, PackedColorArray([first, last, last, first] if across else [first, first, last, last]))


# The light the foe stands in: its place's own, or, behind one not met, a
# cold one that shows its shape.
func _draw_light() -> void:
	if told.is_empty() or _home == null:
		return
	_light.draw_set_transform(_origin, 0.0, Vector2.ONE * _zoom)
	var lives: Dictionary = HubSortie.PLACES.get(_home.id, {})
	var colour: Color = lives.get(&"light", Color.WHITE)
	_glow(FOOT - Vector2(0.0, 260.0), Vector2(1100.0, 900.0), Color(colour, 0.2))
	_glow(FOOT + Vector2(0.0, 6.0), Vector2(900.0, 200.0), Color(colour, 0.22))
	if not told.known:
		_glow(FOOT - Vector2(0.0, 150.0), Vector2(1000.0, 640.0), _colour(&"blue", 0.55))


func _glow(centre: Vector2, across: Vector2, colour: Color) -> void:
	_light.draw_texture_rect(_soft, Rect2(centre - across * 0.5, across), false, colour)


# The dark the words stand on: from the right, from the top (the page's
# title) and from the foot (the faces and the keys).
func _draw_veil() -> void:
	_veil.draw_set_transform(_origin, 0.0, Vector2.ONE * _zoom)
	var clear := _colour(&"night", 0.0)
	_fall(_veil, Rect2(720.0, SCREEN.position.y, SCREEN.end.x - 720.0, SCREEN.size.y), clear, _colour(&"night", 0.96), true)
	_fall(_veil, Rect2(SCREEN.position, Vector2(SCREEN.size.x, 240.0)), _colour(&"night", 0.9), clear)
	_fall(_veil, Rect2(SCREEN.position.x, 500.0, SCREEN.size.x, 150.0), clear, _colour(&"night", 0.86))
	_fall(_veil, Rect2(SCREEN.position.x, 650.0, SCREEN.size.x, SCREEN.end.y - 650.0), _colour(&"night", 0.86), _colour(&"night"))


func _draw() -> void:
	_zones.clear()
	if told.is_empty():
		return
	draw_set_transform(_origin + Vector2(_slide, 0.0) * _zoom, 0.0, Vector2.ONE * _zoom)
	if told.known:
		_draw_told()
	else:
		_words(Vector2(COLUMN, NAME_LINE), told.kind, &"title_font", &"state_size", _colour(&"pale", _fade))
		_words(Vector2(COLUMN, NAME_LINE + EPITHET_DROP), tr("まだ出会っていない"), &"font", &"body_size", _colour(&"dim", _fade))
	draw_set_transform(_origin, 0.0, Vector2.ONE * _zoom)
	_draw_faces()
	draw_set_transform(Vector2.ZERO)


# Where the lines at the right stand: {epithet, account, figures, ways (the
# lines' heights), lines (the account's), step (between two ways)}.
func column() -> Dictionary:
	var lines := TextWrap.filled(told.account, _face(&"font"), _size(&"body_size"), COLUMN_WIDTH)
	var y := NAME_LINE + (EPITHET_DROP if not (told.epithet as String).is_empty() else 0.0)
	var set_out := {epithet = y, account = y + ACCOUNT_DROP, lines = lines}
	set_out.figures = set_out.account + ACCOUNT_STEP * (lines.size() - 1) + FIGURES_DROP
	set_out.ways = set_out.figures + WAYS_DROP
	set_out.step = minf(WAY_STEP, (WAYS_FOOT - set_out.ways) / maxf(1.0, _motions.size() - 1.0))
	return set_out


# The foe's name, how it behaves, its figures, and the ways to see it.
func _draw_told() -> void:
	var rows := column()
	_words(Vector2(COLUMN, NAME_LINE), told.name, &"title_font", &"name_size", _colour(&"pale", _fade))
	if not (told.epithet as String).is_empty():
		_words(Vector2(COLUMN, rows.epithet), told.epithet, &"font", &"body_size", _colour(&"dim", _fade))
	for index: int in rows.lines.size():
		_words(Vector2(COLUMN, rows.account + ACCOUNT_STEP * index), rows.lines[index], &"font", &"body_size", _colour(&"pale", _fade))
	_draw_figures(Vector2(COLUMN, rows.figures), told.stats.map(func(stat: Array) -> Array: return [stat[1], str(stat[2])]), _fade)
	var lit := _eased(&"motion", UIMotion.SELECT_TIME)
	for index in _motions.size():
		var here := index == motion
		var line: float = rows.ways + rows.step * index
		var colour := &"gold" if here else (&"pale" if _hovered(&"motion", index) else &"dim")
		_words(Vector2(COLUMN, line), HubCodex.motion_name(_motions[index]), &"title_font", &"state_size", _colour(colour, _fade))
		if here:
			_fall(self, Rect2(COLUMN - 2.0, line + minf(9.0, rows.step * 0.2), WAY_LINE * lit, 2.0), _colour(&"gold", _fade), _colour(&"gold", 0.0), true)
		_zone(Rect2(COLUMN - 10.0, line - rows.step * 0.7, COLUMN_WIDTH, rows.step), [&"motion", index])
	if watching() and _motions[motion][2] != null:
		_draw_figures(Vector2(FACES.position.x, ATTACK_LINE), HubCodex.figures_of(_motions[motion][2]), _fade * lit)


# An attack's figures: [name, value] each.
static func figures_of(attack: AttackData) -> Array:
	var reach := _reach_of(attack) / AreaGround.CELL
	return [
		[TranslationServer.translate("予備動作"), TranslationServer.translate("%s秒") % String.num(attack.windup, 2)],
		[TranslationServer.translate("届く距離"), TranslationServer.translate("%sマス") % String.num(snappedf(reach, 0.1), 1)],
		[TranslationServer.translate("威力"), "%d%%" % roundi(attack.damage_scale * 100.0)],
	]


# Figures in one line, each its name and its value.
func _draw_figures(at: Vector2, figures: Array, share: float) -> void:
	for figure: Array in figures:
		_words(at, figure[0], &"font", &"label_size", _colour(&"dim", share))
		at.x += _width(figure[0], &"font", &"label_size") + 8.0
		_words(at, figure[1], &"title_font", &"state_size", _colour(&"pale", share))
		at.x += _width(figure[1], &"title_font", &"state_size") + FIGURE_GAP


# Between two faces' middles.
func face_step() -> float:
	return (FACES.size.x - KIND_GAP * (FoeCatalog.KINDS.size() - 1) - ASIDE * 2.0 * FoeCatalog.KINDS.size()) / FoeCatalog.FOES.size()


# A face's middle, those of its kind round the chosen one standing aside for
# it. Every kind keeps the room for that, so the others never move.
func face_at(index: int) -> Vector2:
	var first := _first_of(FoeCatalog.kind_of(FoeCatalog.FOES[index]))
	var aside := clampf(index - _spot, -1.0, 1.0) + 1.0 - 2.0 * clampf(first - _spot, 0.0, 1.0)
	return Vector2(_place_of(index) + ASIDE * aside, FACES.get_center().y)


# Where a face stands while none of its kind is chosen.
func _place_of(index: int) -> float:
	var kind := FoeCatalog.kind_of(FoeCatalog.FOES[index])
	return FACES.position.x + face_step() * (index + 0.5) + (KIND_GAP + ASIDE * 2.0) * kind


# The first foe of a kind, as an index in FoeCatalog.FOES.
func _first_of(kind: int) -> int:
	for index in FoeCatalog.FOES.size():
		if FoeCatalog.kind_of(FoeCatalog.FOES[index]) == kind:
			return index
	return 0


# Every foe's face, and over each kind its name and its tally.
func _draw_faces() -> void:
	var step := face_step()
	var rest := step * 0.5 - 2.5
	var shown := FoeCatalog.kind_of(FoeCatalog.FOES[place])
	var last := -1
	for index in FoeCatalog.FOES.size():
		var foe := FoeCatalog.FOES[index]
		var kind := FoeCatalog.kind_of(foe)
		var centre := face_at(index)
		var near := maxf(0.0, 1.0 - absf(index - _spot))
		var radius := lerpf(rest, CHOSEN_FACE, near)
		if kind != last:
			last = kind
			_draw_kind(kind, _place_of(index) - rest, kind == shown)
		var met := known(foe)
		if near > 0.0:
			draw_texture_rect(_soft, Rect2(centre - Vector2.ONE * 65.0, Vector2.ONE * 130.0), false, _colour(&"gold", 0.3 * near))
		draw_circle(centre, radius, _colour(&"face" if met else &"face_unmet"), true, -1.0, true)
		var icon: Texture2D = (_icons if met else _shapes)[index]
		if icon != null:
			var bright := lerpf(1.0 if _hovered(&"face", index) else 0.8, 1.0, near)
			var tint := Color(foe.tint.r * bright, foe.tint.g * bright, foe.tint.b * bright, foe.tint.a) if met else SHADOW
			draw_texture_rect(icon, Rect2(centre - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, tint)
		if not met:
			draw_arc(centre, radius, 0.0, TAU, 48, _colour(&"dim", 0.22), 1.5, true)
		if near > 0.0:
			draw_arc(centre, radius + 1.0, 0.0, TAU, 64, _colour(&"gold", near), 2.0, true)
		# The one shown keeps its dot until it is turned from.
		if meta.is_new(foe.id) or (index == place and told.fresh):
			var dot := centre + Vector2(radius, -radius) * 0.74
			draw_circle(dot, 8.0, _colour(&"night"), true, -1.0, true)
			draw_circle(dot, 5.5, _colour(&"gold"), true, -1.0, true)
		_zone(Rect2(centre.x - step * 0.5, FACES.position.y, step, FACES.size.y), [&"face", index])


func _draw_kind(kind: int, x: float, here: bool) -> void:
	var words := tr(FoeCatalog.KINDS[kind])
	var wide := _width(words, &"font", &"body_size")
	var at := Vector2(x, FACES_HEAD)
	_words(at, words, &"font", &"body_size", _colour(&"pale" if here or _hovered(&"kind", kind) else &"dim"))
	var count := "%d / %d" % tally(kind)
	_words(at + Vector2(wide + 12.0, 0.0), count, &"font", &"label_size", _colour(&"dim"))
	_zone(Rect2(at.x - 6.0, at.y - 22.0, wide + 24.0 + _width(count, &"font", &"label_size"), 32.0), [&"kind", kind])
