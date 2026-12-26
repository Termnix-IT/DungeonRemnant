extends BattleArea

# The proving ground of the real-time fight (run it with F6): a wide walled
# hall with pillars, the hero in the middle, and an EnemyDirector sending
# foes from data/spawns/trial_field.tres: sentinels, dashing rats after 15 s
# and a raging charger now and then, more of them as time goes on, with no
# end. The hero fights as a run (BattleArea): gems bring levels and boon
# cards. The number keys instead hold a fixed count for trials (1 = 12,
# 2 = 30, 3 = 60, 4 = 100, 5 = 200); 0 goes back to the growing crowd; L
# gives a level at once, to try builds. She carries the first special move;
# G fills its gauge and H sets the next one, and J takes up the next weapon,
# to try them. K changes what her blade's arcs are drawn with: the game's own
# trail (Vfx), the filmed slash of tools/vfx_pipeline, or both at once; the
# hit's white core, its stop and its sound stay the same. Enter starts over
# after a fall; Esc opens the menu, whose leaving starts over too.

const SIZE := Vector2i(64, 44)
const PILLARS: Array[Vector2i] = [Vector2i(12, 10), Vector2i(31, 10), Vector2i(50, 10),
	Vector2i(12, 32), Vector2i(31, 32), Vector2i(50, 32)]
const COUNTS: Array[int] = [12, 30, 60, 100, 200]
const KEYS: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
const TABLE := preload("res://data/spawns/trial_field.tres")
enum Slash { TRAIL, SHEET, BOTH }
const SLASH_NAMES: Array[String] = ["本編の軌跡", "動画シート", "重ねて表示"]
const SLASH_SHEET := preload("res://art/effects/generated/slash_basic.png")
const SHEET_FPS := 24.0
# Where the painted arc's middle lies in a cell of the sheet, and how far
# out its edge is (px): laid on her, and stretched to the blow's reach.
const SHEET_PIVOT := Vector2(18.0, 130.0)
const SHEET_EDGE := 125.0

var slash_look := Slash.TRAIL


func _ready() -> void:
	super()
	run.special = MetaProgress.SPECIALS[0]
	hero.equip_special(run.special)
	hero_fell.connect(func(): hud.show_message(tr("倒れました　Enterで再開")))
	abandoned.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene())


func trial_keys() -> String:
	return tr("1〜5 敵の数　0 時間で増加　L レベルアップ　G 必殺ゲージ　H 必殺技　J 武器　K 斬撃（試験用）")


func _lay_out() -> void:
	var hall := AreaData.new()
	hall.size = SIZE
	hall.pillars.assign(PILLARS)
	_raise_ground(hall)
	spawn_hero(ground.bounds().get_center(), run.tuning, run.moveset)
	director = EnemyDirector.new()
	director.name = "Director"
	director.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(director)
	director.start(self, TABLE, seed_value)


# Only how her blade's arcs look is changed: thrusts, round blows and the
# foes' blows are drawn as ever.
func _strike_effect(middle: Vector2, feet: Vector2, attack: AttackData, facing: Vector2, tint: Color, strength: float, ring_kind: StringName = &"") -> void:
	var cut := attack.shape == AttackData.Shape.ARC and attack.effect != &"thrust" and ring_kind != &"hostile"
	if not cut or slash_look != Slash.SHEET:
		super(middle, feet, attack, facing, tint, strength, ring_kind)
	else:
		_swing_turn = -_swing_turn
	if cut and slash_look != Slash.TRAIL:
		SheetEffect.cut(effects, SLASH_SHEET, SHEET_FPS, middle, facing, SHEET_PIVOT, SHEET_EDGE, attack.reach, Color(tint, strength), _swing_turn)


func _unhandled_input(event: InputEvent) -> void:
	if choosing() or in_menu():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER] and not hero.health.alive():
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	super(event)
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var index := KEYS.find(event.physical_keycode)
	if index >= 0:
		director.fixed_alive = COUNTS[index]
	elif event.physical_keycode == KEY_0:
		director.fixed_alive = 0
	elif event.physical_keycode == KEY_L and hero.health.alive() and not get_tree().paused:
		_on_gems(run.progression.required_exp() - run.progression.exp)
	elif event.physical_keycode == KEY_G and hero.special != null:
		hero.special_charge = hero.special.charge
	elif event.physical_keycode == KEY_H and not hero.using_special():
		var at := MetaProgress.SPECIALS.find(hero.special)
		run.special = MetaProgress.SPECIALS[(at + 1) % MetaProgress.SPECIALS.size()]
		hero.equip_special(run.special)
		hud.show_message(tr("必殺技：%s") % tr(run.special.display_name))
		_banner_left = BANNER_TIME * 0.5
	elif event.physical_keycode == KEY_J and hero.motor.state == HeroMotor.State.FREE:
		var held := MetaProgress.WEAPONS.find(hero.motor.moveset)
		run.moveset = MetaProgress.WEAPONS[(held + 1) % MetaProgress.WEAPONS.size()]
		hero.motor.moveset = run.moveset
		run.build.combo_length = run.moveset.combo.size()
		hero.motor.combo_index = -1
		WeaponMount.hold(hero.view.rig, run.moveset)
		hud.show_message(tr("武器：%s") % tr(run.moveset.display_name))
		_banner_left = BANNER_TIME * 0.5
	elif event.physical_keycode == KEY_K:
		slash_look = ((slash_look + 1) % Slash.size()) as Slash
		hud.show_message(tr("斬撃：%s") % tr(SLASH_NAMES[slash_look]))
		_banner_left = BANNER_TIME * 0.5
