class_name RunEndView
extends CanvasLayer

# The end of a real-time run: a painted scene, not a window, and a different
# scene for each way a run ends.
#
#   Won: the last hall's great door stands open on the dawn. Its light comes
#   out over the hall, the word is struck in gold, she steps in before the
#   door, and the echo she brings home is the moment of the screen: it leaves
#   her as sparks of blue fire and gathers into one flame (she smiles).
#   Fallen: her sword stands in a broken floor, in the dark, embers rising
#   round it. The picture comes up slowly out of black; the word is quiet;
#   who felled her looms out of the dark across from the sword, named at its
#   feet; the echo rises from where she fell, and is kept whole.
#   Left: the corridor back, its way out far off. Told briefly and at once.
#
# The picture is the scene's lead, and only what the next run turns on is told
# over its dark left side: how it ended and where, how near the boss it came
# (in gold when that is a record; on a win what it reached or opened), and the
# echo as a flame (EchoFlame) with its number. At the lower left stands the
# build it took, all of its emblems; the one pointed at or focused is told
# over them. The ways on stand at the lower right (CrestButton): back to the
# base when the run came from it, else a new run, and beside it the same
# chapter again.
#
# The scene plays by itself and holds nothing back: the result is recorded
# and saved before it is shown. A press while it plays brings all of it in
# at once (settle) instead of leaving, so a press meant for the fight never
# skips the result; the way on takes presses a moment after.

signal again_requested
# The same chapter is to be set out for again, straight from here.
signal retry_requested

const DESIGN := Vector2(1600.0, 900.0)
const SCENE := preload("res://ui/route_map/result_scene.gdshader")
const FOE_LIGHT := preload("res://ui/route_map/result_foe.gdshader")
const PAINTINGS := {
	&"clear": preload("res://art/ui/result/victory.png"),
	&"defeat": preload("res://art/ui/result/defeat.png"),
	&"return": preload("res://art/ui/result/retreat.png"),
}
# Each scene's light (result_scene.gdshader), and how it plays: when each
# part comes in (seconds from the start) and over how long; a record is told
# at once, on a win as the word lands.
const SCENES := {
	&"clear": {"source": Vector2(0.745, 0.34), "spread": 1.0, "glow": 0.42, "glow_reach": 0.32, "glow_colour": Color(1.0, 0.86, 0.56), "motes": 1.0, "embers": 0.0, "lift": 0.0,
		"shade": 0.1, "shade_reach": 0.58, "light": 1.5, "title": [0.1, 0.24], "place": [0.45, 0.3], "build": [1.15, 0.3], "button": [1.3, 0.25]},
	&"defeat": {"source": Vector2(0.72, 0.5), "spread": 0.0, "glow": 0.0, "glow_reach": 0.3, "glow_colour": Color(1.0, 0.5, 0.2), "motes": 0.0, "embers": 1.0, "lift": 1.5,
		"shade": 0.0, "shade_reach": 0.5, "light": 2.4, "title": [0.5, 1.0], "record": 1.9, "place": [1.2, 0.6], "foe": [0.9, 1.2], "echo": [1.6, 0.4], "build": [2.0, 0.4], "button": [2.4, 0.3]},
	&"return": {"source": Vector2(0.775, 0.36), "spread": 1.0, "glow": 0.5, "glow_reach": 0.2, "glow_colour": Color(0.62, 0.74, 1.0), "motes": 0.3, "embers": 0.0, "lift": 0.0,
		"shade": 0.1, "shade_reach": 0.56, "light": 0.8, "title": [0.05, 0.25], "record": 0.5, "place": [0.2, 0.25], "echo": [0.3, 0.25], "build": [0.55, 0.25], "button": [0.7, 0.25]},
}
const EMBER_FROM := Vector2(0.722, 0.75)
# The parts of a scene that come in one after another.
const PARTS: Array[StringName] = [&"title", &"place", &"foe", &"echo", &"build", &"button", &"hero"]
# The words' left edge and the room they keep to; where the word stands on
# its line, and everything under it from there (a word won stands larger).
const COLUMN_X := 104.0
const COLUMN_WIDTH := 580.0
const TITLE_LINE := {&"clear": 168.0, &"defeat": 144.0, &"return": 144.0}
const TITLE_GAP := 0.14
const LINE := 36.0
# The flame the echo gathers into (its foot on the number's line), the number
# beside it and the words after that.
const FLAME := Vector2(196.0, 216.0)
const FLAME_AT := Vector2(62.0, 534.0)
const ECHO_AT := Vector2(248.0, 508.0)
const ECHO_GAP := 14.0
# Where the echo leaves from in each scene, and how widely: her, the ground
# the sword stands in, the corridor's end.
const ECHO_FROM := {
	&"clear": [Vector2(866.0, 540.0), Vector2(110.0, 170.0)],
	&"defeat": [Vector2(1140.0, 640.0), Vector2(150.0, 70.0)],
	&"return": [Vector2(1240.0, 330.0), Vector2(40.0, 50.0)],
}
const SAVE_LINE := 580.0
const EDGE := 8
# The build's emblems, their last row level with the ways on: [the most boons,
# emblem size, step, to a row]; and the boon told over them.
const BOONS_X := COLUMN_X - 8.0
const BOONS_FOOT := 840.0
const BOON_GRIDS := [[30, 38.0, 58.0, 10], [1000, 32.0, 48.0, 12]]
const TOLD_DROP := 68.0
const TOLD_TIME := 0.12
const NOTE_LINES := 2
# The ways on: the words' right end, their middle, the room between the two
# and the room round each that takes the pointer.
const WAYS_ON := Vector2(1500.0, 818.0)
const WAYS_GAP := 64.0
const WAYS_ROOM := 28.0
const MEDAL_HOME := preload("res://art/ui/hud/seal_return.png")
const MEDAL_OUT := preload("res://art/hub/lobby/icon_departure.png")
# The echo's moment, once the word has landed: its sparks fly over (each takes
# EchoFlame.FLY), and the number counts up with a tick that climbs as they come
# in; then it pulses and the flame leaps. A run not won gathers quickly.
const COUNT_DELAY := 0.1
const COUNT_TIME := Vector2(0.6, 1.5)
const QUIET_COUNT := 0.4
const COUNT_TICKS := 14
const TICK_PITCH := Vector2(0.9, 1.5)
# She stands before the door: her feet, her height (of the sheet's), how far
# she steps in from, and the door's light on her.
const HERO_TEXTURE := preload("res://art/characters/mio_lobby.png")
const HERO_FEET := Vector2(866.0, 874.0)
const HERO_HEIGHT := 640.0
const HERO_STEP := 40.0
const HERO_IN := [0.15, 0.8]
const HERO_TINT := Color(0.8, 0.75, 0.74)
const HERO_RIM_DOOR := Color(1.0, 0.8, 0.5, 0.95)
const HERO_RIM_HALL := Color(0.5, 0.62, 1.0, 0.3)
# Who felled her stands over her sword: the room its picture is fitted in
# (it stands on the room's foot, in its middle), how far it rises as it
# comes, and the line its name stands on under its feet.
const FOE_ROOM := Rect2(612.0, 236.0, 452.0, 500.0)
const FOE_RISE := 16.0
const FOE_LINE := 764.0
# Her shadow before the door.
const HERO_SHADOW := Vector2(190.0, 26.0)
# The way on takes no press for this long after the scene is all in.
const LEAVE_GUARD := 0.35
# The scene starts to play once this many frames of it have been drawn: its
# first frames are long ones (the painting and its light are new to the
# screen), and none of the scene is to go by in them unseen.
const PLAY_AFTER := 3

var record_label: Label
# She, before the door (a run won only).
var hero: LobbyHero
# &"clear", &"defeat" or &"return".
var outcome: StringName = &"clear"
# Who felled her, when a blow named it.
var felled_by: FoeData
# Whether the echo has finished counting (the moment played out), and
# whether the whole scene is in and the way on takes presses.
var counted := false
var settled := false
var _root: Control
var _art: TextureRect
var _scene: ShaderMaterial
# The sheet the words are laid on: DESIGN px, fitted to the screen.
var _panel: Control
# The words drawn on the sheet, over the pictures on it.
var _front: Control
var _ending: Label
var _boons: Control
var _boon_cells: Array[EquipSocket] = []
var _boon_name: Label
var _boon_rank: Label
var _boon_note: Label
var _echo: Label
# What the number counts, after it; and the fire it is.
var _echo_words: Label
var flame: EchoFlame
var _save_note: Label
var _button: CrestButton
var retry_button: CrestButton
var _echo_amount := 0
var _last_tick := -1
var _title := ""
var _parts := {}
var _at := {}
var _staging: Tween
var _counting: Tween
var _time := 0.0
var _jolt := 0.0
var _button_in := false
var _play_in := -1
var _guard_until := 0
var _foe: TextureRect
var _foe_light: ShaderMaterial
# The boon told: the one the pointer rests on, else the one in focus.
var _pointed_cell: EquipSocket
var _focused_cell: EquipSocket
var _told := 0.0
var _telling: Tween


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_art = TextureRect.new()
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scene = ShaderMaterial.new()
	_scene.shader = SCENE
	_art.material = _scene
	_root.add_child(_art)
	_panel = Control.new()
	_panel.name = "Sheet"
	_panel.size = DESIGN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_panel.draw.connect(_draw_sheet)
	_root.add_child(_panel)
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_foe = TextureRect.new()
	_foe.name = "Foe"
	_foe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foe.stretch_mode = TextureRect.STRETCH_SCALE
	_foe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The pictures are turned to the left; it faces her sword, on its right.
	_foe.flip_h = true
	_foe_light = ShaderMaterial.new()
	_foe_light.shader = FOE_LIGHT
	_foe_light.set_shader_parameter(&"toward", Vector2(-1.0, 0.7))
	_foe.material = _foe_light
	_foe.hide()
	_panel.add_child(_foe)
	_front = Control.new()
	_front.name = "Words"
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_front.draw.connect(_draw_words)
	_panel.add_child(_front)
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ending = _line(&"ResultPlace")
	record_label = _line(&"ResultNews")
	record_label.hide()
	_echo = _line(&"ResultEcho")
	_echo_words = _line(&"ResultEchoWords")
	flame = EchoFlame.new()
	flame.name = "Flame"
	flame.ink = _colour(&"blue")
	flame.size = FLAME
	flame.position = FLAME_AT - Vector2(0.0, FLAME.y)
	_panel.add_child(flame)
	_save_note = _line(&"NegativeLabel")
	_save_note.hide()
	_boons = Control.new()
	_boons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_boons)
	_boon_name = _line(&"ResultPlace")
	_boon_rank = _line(&"DescriptionLabel")
	_boon_note = _line(&"DescriptionLabel")
	_boon_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boon_note.max_lines_visible = NOTE_LINES
	_boon_note.size.x = COLUMN_WIDTH
	# The ways on, at the lower right.
	retry_button = _crest(MEDAL_OUT, func(): retry_requested.emit())
	retry_button.minor = true
	retry_button.paired = true
	retry_button.text = tr("もう一度挑む")
	_button = _crest(MEDAL_HOME, func(): again_requested.emit())
	retry_button.focus_neighbor_right = _button.get_path()
	retry_button.focus_neighbor_left = retry_button.get_path()
	retry_button.focus_neighbor_bottom = retry_button.get_path()
	retry_button.hide()
	_root.resized.connect(_fit)
	_fit()
	hide()


func _line(role: StringName) -> Label:
	var label := HubUI.label(_panel, "", role)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _crest(medal: Texture2D, action: Callable) -> CrestButton:
	var crest := CrestButton.new()
	crest.medal = medal
	crest.pressed.connect(action)
	_panel.add_child(crest)
	return crest


# The sheet as large as fits the screen, in its middle; the painting covers
# the screen behind it.
func _fit() -> void:
	if _panel == null:
		return
	var zoom := minf(_root.size.x / DESIGN.x, _root.size.y / DESIGN.y)
	_panel.scale = Vector2.ONE * zoom
	_panel.position = ((_root.size - DESIGN * zoom) * 0.5).round()


func _colour(name: StringName, alpha: float = 1.0) -> Color:
	var colour := _root.get_theme_color(name, &"Verdict")
	return Color(colour.r, colour.g, colour.b, colour.a * alpha)


func _size(name: StringName) -> int:
	return _root.get_theme_font_size(name, &"Verdict")


func _face(name: StringName) -> Font:
	return _root.get_theme_font(name, &"Verdict")


# {cleared, abandoned, record, first_clear, layer, layers, chapter, step,
# build, echo, fallen_to}; `home` names the way on (back to the
# base, or a new run); `retry` offers the same chapter again beside it (the
# base offers it for a run lost or left: it has recorded the run already).
func present(result: Dictionary, home: bool = false, retry: bool = false) -> void:
	var won: bool = result.cleared
	var left: bool = result.get("abandoned", false)
	outcome = &"clear" if won else (&"return" if left else &"defeat")
	_title = tr("踏破") if won else (tr("中断") if left else tr("敗北"))
	_ending.text = result.chapter if int(result.get("step", 0)) == 0 else "%s　%s" % [result.chapter, tr("段階%d") % int(result.step)]
	_button.text = tr("拠点へ戻る") if home else tr("新しい探索を始める")
	_button.medal = MEDAL_HOME if home else MEDAL_OUT
	retry_button.visible = retry
	_button.paired = retry
	_button.focus_neighbor_left = retry_button.get_path() if retry else _button.get_path()
	_button.focus_neighbor_right = _button.get_path()
	felled_by = result.get("fallen_to") if outcome == &"defeat" else null
	_foe.texture = EnemySprites.codex_portrait(felled_by.visual_id) if felled_by != null else null
	_foe.visible = _foe.texture != null
	_foe.self_modulate = felled_by.tint if felled_by != null else Color.WHITE
	_show_build(result.get("build", []))
	_echo_amount = int(result.echo)
	counted = false
	settled = false
	_button_in = false
	_last_tick = -1
	# Saved already; only the numbers count up.
	_echo.text = UIFormat.amount(0)
	_echo.scale = Vector2.ONE
	_echo_words.text = tr("の残響")
	var from: Array = ECHO_FROM[outcome]
	flame.ready_for(_echo_amount, from[0], from[1])
	_tell_reach(result)
	record_label.hide()
	_stand_hero(won)
	_light_scene()
	show()
	_lay()
	UIMotion.bind_buttons(_panel)
	# Dark and empty until it plays.
	for part: StringName in PARTS:
		_set_part(0.0, part)
	_kill_staging()
	_play_in = PLAY_AFTER


# What the run reached: on a win whether it was the first; else how near the
# boss it came, in gold when no run has been nearer.
func _tell_reach(result: Dictionary) -> void:
	var record: bool = result.get("record", false)
	record_label.theme_type_variation = &"ResultNews" if outcome == &"clear" or record else &"ResultPlace"
	if outcome == &"clear":
		record_label.text = tr("初めての踏破") if result.get("first_clear", false) else ""
		return
	var more := int(result.layers) - 1 - int(result.layer)
	record_label.text = tr("ボスまで、あと%d層") % more if more > 0 else tr("ボスまでたどり着いた")


# The painting and its light for this outcome, dark before it plays.
func _light_scene() -> void:
	var scene: Dictionary = SCENES[outcome]
	_art.texture = PAINTINGS[outcome]
	for key: String in ["source", "spread", "glow", "glow_reach", "glow_colour", "motes", "embers", "lift", "shade", "shade_reach"]:
		_scene.set_shader_parameter(key, scene[key])
	_scene.set_shader_parameter(&"ember_from", EMBER_FROM)
	_scene.set_shader_parameter(&"light", 0.0)
	_scene.set_shader_parameter(&"flare", 0.0)


# She stands before the door when the run is won, and only then.
func _stand_hero(won: bool) -> void:
	if not won:
		if hero != null:
			hero.queue_free()
			hero = null
		return
	if hero == null:
		hero = LobbyHero.new()
		hero.name = "Hero"
		hero.texture = HERO_TEXTURE
		hero.modulate = HERO_TINT
		hero.rim_right = HERO_RIM_DOOR
		hero.rim_left = HERO_RIM_HALL
		_panel.add_child(hero)
		_panel.move_child(hero, 0)
	var extent := Vector2(HERO_TEXTURE.get_size().aspect(), 1.0) * HERO_HEIGHT
	hero.size = extent
	hero.position = HERO_FEET - Vector2(extent.x * 0.5, extent.y)


# Where everything stands on the sheet, for this outcome and what there is
# to tell.
func _lay() -> void:
	var title_size := _size(&"crown_size" if outcome == &"clear" else &"title_size")
	var title_face := _face(&"title_font")
	var spacing := title_size * TITLE_GAP
	var title_width := -spacing
	for letter in _title:
		title_width += title_face.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x + spacing
	var base: float = TITLE_LINE[outcome]
	_at = {"title": Vector2(COLUMN_X, base), "title_width": title_width, "title_spacing": spacing}
	var x := COLUMN_X + 2.0
	_stand(_ending, Vector2(x, base + LINE + 10.0))
	_stand(record_label, Vector2(x, base + LINE * 2.0 + 10.0))
	# The number stands in the flame's light, what it counts after it.
	var echo_font := _echo.get_theme_font(&"font")
	var echo_size := _echo.get_theme_font_size(&"font_size")
	var number_width := echo_font.get_string_size(UIFormat.amount(_echo_amount), HORIZONTAL_ALIGNMENT_LEFT, -1, echo_size).x
	_stand(_echo, ECHO_AT)
	_echo.size = Vector2(number_width, echo_font.get_height(echo_size))
	_echo.pivot_offset = _echo.size * 0.5
	_follow_number()
	_stand(_save_note, Vector2(x, SAVE_LINE))
	if _foe.texture != null:
		var picture := _foe.texture.get_size()
		var shown := picture * minf(FOE_ROOM.size.x / picture.x, FOE_ROOM.size.y / picture.y)
		_at["foe"] = Rect2(Vector2(FOE_ROOM.get_center().x - shown.x * 0.5, FOE_ROOM.end.y - shown.y), shown)
		_foe.size = shown
		_foe.position = (_at.foe as Rect2).position
	_lay_boons()
	_lay_told()
	# The ways on end at one edge, however long their words are.
	var right := WAYS_ON.x
	for crest: CrestButton in [_button, retry_button]:
		var wide := crest.drawn_width()
		crest.size = Vector2(wide + WAYS_ROOM * 2.0, CrestButton.HEIGHT)
		crest.position = Vector2(right - wide - WAYS_ROOM, WAYS_ON.y - CrestButton.HEIGHT * 0.5)
		right -= wide + WAYS_GAP
	_redraw()


# A label with its words standing on a line.
func _stand(label: Label, at: Vector2) -> void:
	label.size = label.get_minimum_size()
	label.position = Vector2(at.x, at.y - label.get_theme_font(&"font").get_ascent(label.get_theme_font_size(&"font_size")))


func _redraw() -> void:
	_panel.queue_redraw()
	_front.queue_redraw()


# [the most boons, emblem size, step, to a row] for a build this large.
static func grid_for(count: int) -> Array:
	for grid: Array in BOON_GRIDS:
		if count <= int(grid[0]):
			return grid
	return BOON_GRIDS[-1]


func _lay_boons() -> void:
	var grid := grid_for(_boon_cells.size())
	var step: float = grid[2]
	var rows := maxi(1, ceili(float(_boon_cells.size()) / int(grid[3])))
	_boons.position = Vector2(BOONS_X, BOONS_FOOT - rows * step)
	for index in _boon_cells.size():
		var cell := _boon_cells[index]
		cell.position = Vector2(index % int(grid[3]), index / int(grid[3])) * step
		cell.size = Vector2.ONE * step


# The boon told, over the emblems: its name and rank, and what it does.
func _lay_told() -> void:
	var x := COLUMN_X + 2.0
	var line := _boons.position.y - TOLD_DROP
	_stand(_boon_name, Vector2(x, line))
	_stand(_boon_rank, Vector2(x + _boon_name.size.x + 16.0, line))
	_boon_note.position = Vector2(x, line + 10.0)
	_boon_note.size = Vector2(COLUMN_WIDTH, 0.0)


# The scene plays: each part comes in at its time. A win's word is struck, and
# the echo counts from the blow; the others come in quietly, each in its turn.
func _play() -> void:
	var scene: Dictionary = SCENES[outcome]
	_play_in = -1
	_time = 0.0
	_kill_staging()
	_staging = create_tween().set_parallel(true).set_ignore_time_scale(true)
	_staging.tween_method(_set_light, 0.0, 1.0, float(scene.light)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if outcome != &"defeat" else Tween.EASE_IN_OUT)
	for part: StringName in [&"title", &"place", &"foe", &"echo", &"build", &"button"]:
		if scene.has(String(part)):
			var times: Array = scene[String(part)]
			_staging.tween_method(_set_part.bind(part), 0.0, 1.0, float(times[1])).set_delay(float(times[0])).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var last: Array = scene.button
	_staging.tween_callback(_on_button_in).set_delay(float(last[0]) + float(last[1]))
	match outcome:
		&"clear":
			GameAudio.play(self, &"result_dawn", -9.0)
			_staging.tween_method(_set_part.bind(&"hero"), 0.0, 1.0, float(HERO_IN[1])).set_delay(float(HERO_IN[0])).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_staging.tween_callback(_struck).set_delay(float(scene.title[0]) + float(scene.title[1]))
		&"defeat":
			GameAudio.play(self, &"result_fall", -8.0)
			_staging.tween_callback(_tell_record).set_delay(float(scene.record))
			_staging.tween_callback(_count).set_delay(float(scene.echo[0]))
		_:
			GameAudio.play(self, &"result_return", -10.0)
			_staging.tween_callback(_tell_record).set_delay(float(scene.record))
			_staging.tween_callback(_count).set_delay(float(scene.echo[0]))


func _kill_staging() -> void:
	for playing: Tween in [_staging, _counting]:
		if playing != null:
			playing.kill()
	_staging = null
	_counting = null


func _set_light(value: float) -> void:
	_scene.set_shader_parameter(&"light", value)


# How far a part of the scene is in (0 to 1): the words drawn on the sheet
# read it as they are drawn, and the controls of the part follow it.
func _set_part(value: float, part: StringName) -> void:
	_parts[part] = value
	match part:
		&"place":
			_ending.modulate.a = value
		&"echo":
			_echo.modulate.a = value
			_echo_words.modulate.a = value
			flame.modulate.a = value
			_save_note.modulate.a = value
		&"build":
			_boons.modulate.a = value
		&"foe":
			_foe_light.set_shader_parameter(&"shown", value)
			if _at.has("foe"):
				_foe.position.y = (_at.foe as Rect2).position.y + FOE_RISE * (1.0 - value)
		&"button":
			_button.modulate.a = value
			retry_button.modulate.a = value
		&"hero":
			if hero != null:
				hero.modulate.a = value
				hero.position.x = HERO_FEET.x - hero.size.x * 0.5 + HERO_STEP * (1.0 - value)
	_redraw()


func _part(part: StringName) -> float:
	return _parts.get(part, 1.0)


# The win's word lands: it takes the blow, a record is told, the echo counts.
func _struck() -> void:
	GameAudio.play(self, &"heavy", -14.0)
	create_tween().set_ignore_time_scale(true).tween_method(_set_jolt, 1.0, 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_set_part(1.0, &"echo")
	_tell_record()
	_count()


func _set_jolt(value: float) -> void:
	_jolt = value
	_front.queue_redraw()


# What the run reached or opened.
func _tell_record() -> void:
	if record_label.text.is_empty() or record_label.visible:
		return
	record_label.modulate.a = 1.0
	record_label.show()
	UIMotion.of(record_label).appear(0.0, UIMotion.WINDOW_TIME)
	if record_label.theme_type_variation != &"ResultNews":
		return
	# The flash once it is in: a flash keeps the alpha it starts from.
	create_tween().tween_callback(func(): UIMotion.of(record_label).flash(1.4, UIMotion.GOLD_TIME)).set_delay(UIMotion.WINDOW_TIME)


# How long the echo takes to come in: longer for more, within COUNT_TIME; a run
# not won gathers quickly.
func count_time() -> float:
	return EchoFlame.FLY + (QUIET_COUNT if outcome != &"clear" else clampf(COUNT_TIME.x + _echo_amount / 400.0, COUNT_TIME.x, COUNT_TIME.y))


func _count() -> void:
	if counted:
		return
	if _echo_amount <= 0:
		_counted()
		return
	_counting = create_tween().set_ignore_time_scale(true)
	_counting.tween_interval(COUNT_DELAY)
	_counting.tween_method(_count_to, 0.0, count_time(), count_time())
	_counting.tween_callback(_counted)


# What the number counts stands after it as it grows; neither shows before the
# first of the echo has come in.
func _follow_number() -> void:
	var font := _echo.get_theme_font(&"font")
	var wide := font.get_string_size(_echo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _echo.get_theme_font_size(&"font_size")).x
	_stand(_echo_words, ECHO_AT + Vector2(wide + ECHO_GAP, 0.0))
	_echo.visible = counted or _echo.text != UIFormat.amount(0)
	_echo_words.visible = _echo.visible


func _count_to(elapsed: float) -> void:
	var progress := flame.pour(elapsed, count_time())
	_echo.text = UIFormat.amount(roundi(_echo_amount * progress))
	_follow_number()
	# A tick at each step of the way, climbing as it goes.
	var tick := floori(progress * COUNT_TICKS)
	if tick != _last_tick and progress > 0.0 and progress < 1.0:
		_last_tick = tick
		if outcome == &"clear":
			GameAudio.play(self, &"pickup", -24.0, lerpf(TICK_PITCH.x, TICK_PITCH.y, progress))
		elif tick % 3 == 0:
			GameAudio.play(self, &"result_tally", -22.0)


# All of it is in: the flame leaps and the number with it. A run won: the
# door's light flares, a chime, and she smiles.
func _counted(quietly: bool = false) -> void:
	var first := not counted
	counted = true
	_echo.text = UIFormat.amount(_echo_amount)
	_follow_number()
	flame.fill()
	if first and not quietly and _echo_amount > 0:
		flame.crown()
		UIMotion.of(_echo).pulse(1.05, UIMotion.GOLD_TIME * 2.0)
		UIMotion.of(_echo).flash(1.5, UIMotion.GOLD_TIME * 2.0)
		if outcome == &"clear":
			GameAudio.play(self, &"level_up", -16.0)
			create_tween().tween_method(func(value: float): _scene.set_shader_parameter(&"flare", value), 0.7, 0.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			if hero != null:
				hero.react()
	_arrive()


func _on_button_in() -> void:
	_button_in = true
	_arrive()


# The whole scene is in (its last part, and the echo counted): the way on
# takes presses from a moment after.
func _arrive() -> void:
	if settled or not _button_in or not counted or not visible:
		return
	settled = true
	_guard_until = Time.get_ticks_msec() + roundi(LEAVE_GUARD * 1000.0)
	_button.grab_focus()


# All of the scene at once: what a press does while it is still playing.
func settle() -> void:
	if settled or not visible:
		return
	_play_in = -1
	_kill_staging()
	for part: StringName in PARTS:
		_set_part(1.0, part)
	_set_light(1.0)
	_set_jolt(0.0)
	_tell_record()
	_counted(true)
	_button_in = true
	_arrive()


func _process(delta: float) -> void:
	if not visible:
		return
	if _play_in > 0:
		_play_in -= 1
		if _play_in == 0:
			_play()
		return
	_time += delta
	_scene.set_shader_parameter(&"time", _time)
	if _foe.visible:
		_foe_light.set_shader_parameter(&"breath", 0.5 + 0.5 * sin(_time * 2.3))


# Words over the painting, with a soft dark round them where it may be light.
func _words(at: Vector2, text: String, face: StringName, size: StringName, colour: Color) -> void:
	_front.draw_string_outline(_face(face), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size(size), EDGE, _colour(&"shade", 0.6 * colour.a))
	_front.draw_string(_face(face), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _size(size), colour)


func _width(text: String, face: StringName, size: StringName) -> float:
	return _face(face).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(size)).x


# What lies on the floor under the pictures: her shadow, or the foe's.
func _draw_sheet() -> void:
	if hero != null:
		_draw_shadow(HERO_FEET + Vector2(8.0, -10.0), HERO_SHADOW.x, HERO_SHADOW.y / HERO_SHADOW.x, 0.13 * _part(&"hero"))
	elif _at.has("foe") and _foe.visible:
		var rect: Rect2 = _at.foe
		_draw_shadow(Vector2(rect.get_center().x, rect.end.y - 6.0), rect.size.x * 0.56, 0.14, 0.2 * _part(&"foe"))


func _draw_shadow(at: Vector2, radius: float, flat: float, ink: float) -> void:
	_panel.draw_set_transform(at, 0.0, Vector2(1.0, flat))
	for ring in 6:
		_panel.draw_circle(Vector2.ZERO, radius * (0.45 + 0.11 * ring), _colour(&"shade", ink))
	_panel.draw_set_transform(Vector2.ZERO)


# The words drawn on the sheet itself: the word, and who felled her.
func _draw_words() -> void:
	if _at.is_empty():
		return
	_draw_title()
	# Who felled her, named at its feet.
	if felled_by != null and _foe.visible:
		var name := tr(felled_by.display_name)
		var told := clampf(_part(&"foe") * 1.5 - 0.5, 0.0, 1.0)
		_words(Vector2(FOE_ROOM.get_center().x - _width(name, &"title_font", &"name_size") * 0.5, FOE_LINE), name, &"title_font", &"name_size", _colour(&"pale", told))


func _accent() -> StringName:
	match outcome:
		&"defeat":
			return &"ember"
		&"return":
			return &"steel"
	return &"gold"


# The word: struck in at once when the run is won (it comes down onto the
# sheet), drawn in slowly when it is not.
func _draw_title() -> void:
	var shown := _part(&"title")
	if shown <= 0.0:
		return
	var quiet := outcome != &"clear"
	var size := _size(&"title_size" if quiet else &"crown_size")
	var face := _face(&"title_font")
	var at: Vector2 = _at.title
	var width: float = _at.title_width
	var spacing: float = _at.title_spacing
	var colour := _colour(_accent(), shown)
	var middle := at + Vector2(width * 0.5, -size * 0.38)
	var grown := 1.0 if quiet else lerpf(1.22, 1.0, shown)
	# A word not won settles in from a little apart.
	var apart := (1.0 - shown) * size * 0.16 if quiet else 0.0
	_front.draw_set_transform(middle + Vector2(0.0, _jolt * 5.0), 0.0, Vector2.ONE * grown)
	var x := -width * 0.5 - apart * (_title.length() - 1) * 0.5
	for index in _title.length():
		var letter := _title[index]
		_front.draw_string_outline(face, Vector2(x, size * 0.38), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size, EDGE, _colour(&"shade", 0.6 * shown))
		_front.draw_string(face, Vector2(x, size * 0.38), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
		x += face.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing + apart
	_front.draw_set_transform(Vector2.ZERO)


# The build: each boon an emblem in a socket, its rank past the first at the
# lower right; pointing at one or focusing it tells it. Up from the ways on
# goes into them, down from their last row back.
func _show_build(build: Array) -> void:
	for child in _boons.get_children():
		child.free()
	_boon_cells.clear()
	_pointed_cell = null
	_focused_cell = null
	_set_told(0.0)
	var grid := grid_for(build.size())
	var columns: int = grid[3]
	for entry: Array in build:
		var boon: BoonData = entry[0]
		var rank: int = entry[1]
		var cell := EquipSocket.new(float(grid[1]))
		cell.emblem = EmblemIcons.texture(boon.emblem)
		cell.custom_minimum_size = Vector2.ONE * float(grid[2])
		_boons.add_child(cell)
		if rank > 1:
			var digit := HubUI.label(cell, str(rank), &"RankDigit")
			digit.autowrap_mode = TextServer.AUTOWRAP_OFF
			digit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			digit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			digit.grow_vertical = Control.GROW_DIRECTION_BEGIN
		cell.focus_entered.connect(_turn_to.bind(cell, true, true))
		cell.focus_exited.connect(_turn_to.bind(cell, true, false))
		cell.mouse_entered.connect(_turn_to.bind(cell, false, true))
		cell.mouse_exited.connect(_turn_to.bind(cell, false, false))
		cell.set_meta(&"boon", entry)
		_boon_cells.append(cell)
	var last := _boon_cells.size() - 1
	for index in _boon_cells.size():
		var cell := _boon_cells[index]
		var column := index % columns
		cell.focus_neighbor_left = _boon_cells[index - 1].get_path() if column > 0 else cell.get_path()
		cell.focus_neighbor_right = _boon_cells[index + 1].get_path() if column < columns - 1 and index < last else cell.get_path()
		cell.focus_neighbor_top = _boon_cells[index - columns].get_path() if index >= columns else cell.get_path()
		var below := index + columns
		if below > last and index / columns < last / columns:
			below = last
		cell.focus_neighbor_bottom = _boon_cells[below].get_path() if below <= last else _button.get_path()
	_up_to(_boon_cells[0] if last >= 0 else null)


# Up from the ways on goes to the boon told last.
func _up_to(cell: EquipSocket) -> void:
	for crest: CrestButton in [_button, retry_button]:
		crest.focus_neighbor_top = cell.get_path() if cell != null else crest.get_path()


# The pointer or the focus comes to a boon's socket, or leaves it.
func _turn_to(cell: EquipSocket, by_focus: bool, comes: bool) -> void:
	if by_focus:
		_focused_cell = cell if comes else null
	elif comes:
		_pointed_cell = cell
	elif _pointed_cell == cell:
		_pointed_cell = null
	var told := _pointed_cell if _pointed_cell != null else _focused_cell
	if told != null:
		var boon: BoonData = told.get_meta(&"boon")[0]
		var rank: int = told.get_meta(&"boon")[1]
		_boon_name.text = tr(boon.display_name)
		_boon_rank.text = "" if boon.max_level == 1 else "Lv %d / %d" % [rank, boon.max_level]
		_boon_note.text = boon.effect_description(rank)
		_lay_told()
		_up_to(told)
	if _telling != null:
		_telling.kill()
	_telling = create_tween().set_ignore_time_scale(true)
	_telling.tween_method(_set_told, _told, 1.0 if told != null else 0.0, TOLD_TIME)


# How far a boon is told.
func _set_told(value: float) -> void:
	_told = value
	for label: Label in [_boon_name, _boon_rank, _boon_note]:
		label.modulate.a = value


# What the recorded run opened (a difficulty step), told in gold with the
# record. Called as the scene starts.
func tell_opened(text: String) -> void:
	record_label.text = text if record_label.text.is_empty() else "%s　%s" % [record_label.text, text]
	if visible:
		_lay()
		if settled:
			_tell_record()


# Whether the result was saved; shown only when there is something to say.
func show_save_status(text: String, alert: bool) -> void:
	_save_note.text = text
	_save_note.visible = alert
	if visible:
		_lay()


# A press of the way on's kind: Enter, the pad's button, a click.
func _is_go(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventKey and event.echo:
		return false
	return event.is_action_pressed(&"ui_accept") or (event is InputEventKey and event.pressed and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER])


# While the scene plays, a press brings all of it in; just after, it does
# nothing, so two quick presses do not leave the result unread.
func _input(event: InputEvent) -> void:
	if not visible or not _is_go(event):
		return
	if not settled:
		get_viewport().set_input_as_handled()
		settle()
	elif Time.get_ticks_msec() < _guard_until:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not settled:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		again_requested.emit()
