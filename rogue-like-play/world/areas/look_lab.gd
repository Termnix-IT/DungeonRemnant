extends "res://world/areas/sandbox.gd"

# The proving ground of the fight's looks (run it with F6): the sandbox with
# looks that are on trial, each put on and off by a key, alone or together.
# None of them is in the game: this scene puts them on by itself, and the
# shipped areas draw what they drew without them.
#
# F1 the place's light on the foes (look_lab_foe.gdshader), F2 a struck body
# gone white (the same shader), F3 the paving's relief
# (look_lab_relief.gdshaderinc), F4 a shock through the air where a great
# blow lands (look_lab_wave.gdshader), F5 the next of the seven places.
#
# It opens on a posed scene: crowd foes, elites and a boss held still by a
# fire, in the dark and where a blow lands every BEAT seconds, while the
# hero walks as she likes. A number key lets the sandbox's crowd in instead,
# F7 brings an elite or a boss to fight alone (the next each time), and F6
# goes back to the posed scene. tests/capture_look_lab.gd draws its stills.

const FOE_LOOK := preload("res://world/areas/look_lab_foe.gdshader")
const WAVE_LOOK := preload("res://world/areas/look_lab_wave.gdshader")
# How much of the place's light a foe takes (by theme: the ash's fires are
# the red of its floor, and a foe dyed by them is lost on it), how white a
# struck one goes, and how steep each place's stone is read (by theme:
# leaves would crawl at the stones' strength).
const FOE_HELD: Array[float] = [0.85, 0.85, 0.3, 0.85, 0.85, 0.85, 0.85]
const CORE := 0.75
const RELIEF: Array[float] = [5.0, 4.0, 4.5, 5.0, 2.0, 5.0, 4.5]
# The shock: how long it lasts (real seconds) and how far it bends the
# picture (screen heights).
const WAVE_TIME := 0.28
const WAVE_BEND := 0.02
const WAVE_LAYER := 3
# The light's values as AreaGround tells them to its own materials.
const LIGHT: Array[StringName] = [
	&"ambient", &"hero", &"hero_reach", &"hero_colour", &"lamps", &"lamp_colour", &"flashes", &"flash_colours", &"clock", &"lift", &"dread",
]
const PLACES: Array[String] = ["石", "苔", "灰", "聖域", "木立", "地下墓地", "深淵"] # not translated

# The posed scene, round the fire of the hall's first pillar and under the
# far wall's: where she starts, where the blow lands, and who stands where
# (struck: the blow is theirs; warns: its warning lies on the floor).
const HERO_SPOT := Vector2(800, 400)
const VIEW_SPOT := Vector2(840, 400)
const BLOW_SPOT := Vector2(1040, 330)
const BLOW_REACH := 320.0
const BEAT := 1.6
const CAST := [
	# By the fire.
	{foe = "wandering_sentinel", at = Vector2(540, 610)},
	{foe = "skeleton", at = Vector2(716, 622)},
	{foe = "stone_gate_warden", at = Vector2(500, 480)},
	{foe = "blood_sentinel", at = Vector2(716, 520)},
	# Where the blow lands.
	{foe = "wandering_sentinel", at = Vector2(980, 350), struck = true},
	{foe = "moss_sentinel", at = Vector2(1080, 372), struck = true},
	{foe = "raging_charger", at = Vector2(1130, 290), struck = true},
	{foe = "wandering_sentinel", at = Vector2(1010, 440)},
	{foe = "dashing_rat", at = Vector2(960, 260), warns = true},
	# In the dark, far from her and from every fire.
	{foe = "wandering_sentinel", at = Vector2(1270, 520)},
	{foe = "echo_wraith", at = Vector2(1200, 590)},
	{foe = "ruin_king", at = Vector2(1080, 640), warns = true},
	# In her own light.
	{foe = "skeleton", at = Vector2(880, 480)},
	{foe = "wandering_sentinel", at = Vector2(400, 330)},
]
const RIVALS: Array[String] = [
	"raging_charger", "stone_gate_warden", "crystal_cannon", "gale_warden", "deep_guardian", "ruin_king", "summoning_priest", "gale_wolf_king", "master_of_echoes",
]

# What was on when the scene was last left: starting over keeps it.
static var _kept := {}

@export_range(0, 6) var theme := 0
@export var foe_light := false
@export var hit_core := false
@export var stone_relief := false
@export var shock := false
# The posed scene stands, and its blow lands by itself.
var posed := false
var beating := true
var struck: Array[Foe] = []
# The shock in the air: where it started (world), how far it goes (world
# px) and how far through its life it is.
var wave: ColorRect
var wave_at := Vector2.ZERO
var wave_reach := 0.0
var wave_age := 1.0
var _wave_power := 1.0
var _foe_look: ShaderMaterial
var _relief_look: Shader
var _keys: Label
var _beat_left := 0.6
var _rival := -1


func _init() -> void:
	for key: String in _kept:
		set(key, _kept[key])


func _ready() -> void:
	_foe_look = ShaderMaterial.new()
	_foe_look.shader = FOE_LOOK
	super()
	# The shipped floor, compiled with its relief.
	_relief_look = Shader.new()
	_relief_look.code = "#define RELIEF\n" + AreaGround.FLOOR_SHADER.code
	_build_wave()
	_build_keys()
	RenderingServer.frame_pre_draw.connect(_follow_light)
	pose()
	refresh()


func _exit_tree() -> void:
	_kept = {"theme": theme, "foe_light": foe_light, "hit_core": hit_core, "stone_relief": stone_relief, "shock": shock}


func _raise_ground(area: AreaData) -> void:
	area.theme = theme
	super(area)


# --- The looks ---

# Puts on what is on and takes off what is not.
func refresh() -> void:
	ground._floor.shader = _relief_look if stone_relief else AreaGround.FLOOR_SHADER
	ground._floor.set_shader_parameter(&"relief", RELIEF[theme])
	_foe_look.set_shader_parameter(&"held", FOE_HELD[theme] if foe_light else 0.0)
	_foe_look.set_shader_parameter(&"core", CORE if hit_core else 0.0)
	for foe in foes:
		_dress(foe)
	_shade_foes()
	if not shock:
		wave_age = 1.0
	_tell_keys()


func spawn_foe(foe_data: FoeData, at: Vector2) -> Foe:
	var foe := super(foe_data, at)
	_dress(foe)
	return foe


# A foe's pictures (its baked sprite, or each part of its rig) take the
# lab's material while it has something to do, and none otherwise.
func _dress(foe: Foe) -> void:
	var look: ShaderMaterial = _foe_look if foe_light or hit_core else null
	if foe.view.sprite != null:
		foe.view.sprite.material = look
	elif foe.view.rig != null:
		for part: Polygon2D in foe.view.rig.find_children("*", "Polygon2D", true, false):
			part.material = look


# The place's light takes the place of the shade by her distance alone.
func _shade_foes() -> void:
	if not foe_light:
		super()
		return
	for foe in foes:
		if foe.view != null:
			foe.view.modulate = Color.WHITE


# The foes' material and the shock are told of this frame's light and view.
func _follow_light() -> void:
	if ground == null or not is_inside_tree():
		return
	if foe_light:
		for key in LIGHT:
			_foe_look.set_shader_parameter(key, ground._flat.get_shader_parameter(key))
	wave.visible = shock and wave_age < 1.0
	if not wave.visible:
		return
	var screen := get_viewport().get_visible_rect().size
	var look := wave.material as ShaderMaterial
	look.set_shader_parameter(&"at", get_viewport().get_canvas_transform() * wave_at / screen)
	look.set_shader_parameter(&"aspect", screen.x / screen.y)
	look.set_shader_parameter(&"reach", wave_reach * camera.zoom.y / screen.y)
	look.set_shader_parameter(&"bend", WAVE_BEND * _wave_power)
	look.set_shader_parameter(&"age", wave_age)


func _build_wave() -> void:
	var over := CanvasLayer.new()
	over.name = "Shock"
	over.layer = WAVE_LAYER
	add_child(over)
	wave = ColorRect.new()
	wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wave.material = ShaderMaterial.new()
	(wave.material as ShaderMaterial).shader = WAVE_LOOK
	wave.hide()
	over.add_child(wave)


# A great blow's shock from `at` out to `reach`. A new one takes the last
# one's place. The setting for the screen's shake holds it too: none, none.
func send_wave(at: Vector2, reach: float) -> void:
	if not shock or shake_scale <= 0.0:
		return
	wave_at = at
	wave_reach = reach
	wave_age = 0.0
	_wave_power = minf(shake_scale, 1.0)


# --- The great blows ---

func report_swing(by: Hero, attack: AttackData, facing: Vector2) -> void:
	super(by, attack, facing)
	if by.motor.combo_index == HeroMotor.CHARGED:
		var ahead := 0.0 if attack.shape == AttackData.Shape.CIRCLE else attack.reach * 0.5
		send_wave(by.global_position + BODY_MIDDLE * 0.5 + facing * ahead, attack.reach * 2.4)


func report_special_impact(by: Hero, attack: AttackData) -> void:
	super(by, attack)
	send_wave(by.global_position + BODY_MIDDLE * 0.5, 560.0)


# A boss's rage: the hall's part of it without its summons, which the
# sandbox has no waves to bring in.
func _on_rival_rage(foe: Foe) -> void:
	shake(HURT_SHAKE * 1.5)
	_colour_place(RAGE_DREAD, 0.9, 0.4)
	ground.flash(foe.global_position, 900.0, 1.3, BossSigil.COLOUR, 0.6)
	_slow(RAGE_SLOW_TIME, RAGE_SLOW)
	send_wave(foe.global_position + BODY_MIDDLE, 620.0)


func _on_rival_fell(foe: Foe) -> void:
	_on_boss_fell(foe)
	_colour_place(0.0, 1.0, 0.8)
	send_wave(foe.global_position + BODY_MIDDLE, 700.0)


# --- The scenes ---

# The posed scene: its cast held still, the hero free among them.
func pose() -> void:
	_empty()
	posed = true
	for part: Dictionary in CAST:
		var foe := spawn_foe(load("res://data/foes/%s.tres" % part.foe), part.at)
		foe.set_physics_process(false)
		foe.view.face(part.at.x > HERO_SPOT.x)
		if part.get("struck", false):
			struck.append(foe)
		if part.get("warns", false):
			foe.begin_attack(foe.data.attacks[0], HERO_SPOT - part.at)
			foe.telegraph.set_progress(0.6)
	hero.global_position = HERO_SPOT
	camera.global_position = HERO_SPOT + CAMERA_LEAD
	camera.reset_smoothing()


# The blow of the posed scene.
func beat() -> void:
	ground.flash(BLOW_SPOT, BLOW_REACH, 0.9, FLASH_TINTS[&"heavy"], 0.45)
	Vfx.burst(effects, BLOW_SPOT + BODY_MIDDLE, 120.0, FLASH_TINTS[&"heavy"], &"heavy", Vector2.RIGHT, 1.0)
	for foe in struck:
		if is_instance_valid(foe) and not foe.dying:
			foe.view.hurt(false)
	send_wave(BLOW_SPOT + BODY_MIDDLE, 300.0)


# An elite or a boss alone with her, the next each time.
func call_rival() -> void:
	_empty()
	_rival = (_rival + 1) % RIVALS.size()
	var rival := spawn_foe(load("res://data/foes/%s.tres" % RIVALS[_rival]), hero.global_position + Vector2(0, 260))
	if rival.data.boss:
		if not rival.phase_changed.is_connected(_on_rival_rage):
			rival.phase_changed.connect(_on_rival_rage)
			rival.fell.connect(_on_rival_fell)
		send_wave(rival.global_position + BODY_MIDDLE, 620.0)


func _empty() -> void:
	posed = false
	struck.clear()
	director.running = false
	dismiss_foes()


func _process(delta: float) -> void:
	super(delta)
	if wave_age < 1.0 and not get_tree().paused:
		# On the real clock: the world is often held as it spreads.
		wave_age = minf(1.0, wave_age + delta / maxf(Engine.time_scale, 0.001) / WAVE_TIME)


func _physics_process(delta: float) -> void:
	super(delta)
	if posed and beating and not get_tree().paused:
		_beat_left -= delta
		if _beat_left <= 0.0:
			_beat_left = BEAT
			beat()


# --- The keys ---

func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if choosing() or in_menu() or not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_F1:
			foe_light = not foe_light
		KEY_F2:
			hit_core = not hit_core
		KEY_F3:
			stone_relief = not stone_relief
		KEY_F4:
			shock = not shock
		KEY_F5:
			theme = (theme + 1) % PLACES.size()
			get_tree().reload_current_scene()
			return
		KEY_F6:
			pose()
		KEY_F7:
			call_rival()
		KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			if posed or not director.running:
				_empty()
				director.running = true
		_:
			return
	refresh()


func _build_keys() -> void:
	var over := CanvasLayer.new()
	over.name = "Keys"
	over.layer = 6
	add_child(over)
	_keys = Label.new()
	_keys.theme = HubTheme.create()
	_keys.theme_type_variation = &"HudObjective"
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.position = Vector2(28, 56)
	over.add_child(_keys)


func _tell_keys() -> void:
	var lines: Array[String] = []
	for row: Array in [
		["F1　敵への灯り", foe_light], # not translated
		["F2　命中した敵の白い芯", hit_core], # not translated
		["F3　床の凹凸", stone_relief], # not translated
		["F4　衝撃波", shock], # not translated
	]:
		lines.append("%s　%s" % [row[0], "入" if row[1] else "切"]) # not translated
	lines.append("F5　場所：%s" % PLACES[theme]) # not translated
	lines.append("F6　敵を並べた場面に戻る") # not translated
	lines.append("F7　精鋭・ボスと戦う（押すたびに次の敵）") # not translated
	_keys.text = "\n".join(lines)
