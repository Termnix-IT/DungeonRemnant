class_name HubStatus
extends Control

# The status page, under the upgrades' night sky: what she carries, chosen by
# watching it. At the left her four slots (the attack, the two skills, the
# special move) stand in a row, and under the one chosen hangs what it can
# hold: the things learned by their names, those not learned as shadows. At
# the right the thing under the cursor is shown in use (a FightStage: the
# fight's own hero, foes and effects), and under it stand its name, what it
# is for, its few figures (one that differs from what the slot holds now as
# "before -> after") and the one action. Setting a thing the other skill slot
# holds makes the two change places: arrows between the slots say so.
#
# Left and right (or Q / E, LB / RB) go from slot to slot, up and down along
# what it can hold; Enter (A) sets the thing under the cursor: the page asks
# for the equip (equip_requested) and, once Main has saved it, the slots it
# changed flare (present_equip). X empties the slot. C (Y; R is the special move's own key here) opens her figures,
# written in full over the page, how the chosen one is made up under it. The
# pointer chooses a slot and a thing; a second click on the chosen thing sets
# it.
#
# The page is one focusable control that draws itself in a design space of
# 1520x686 scaled to its rect, in the theme's Loadout type (the upgrades'
# StarChart with this page's sizes, warmer words and a darker sky). The sky is the
# upgrades' own shader (ui/star_chart/star_sky.gdshader) on a rect that
# covers the whole screen. The pointer acts through zones named while
# drawing.

signal equip_requested(slot: int, id: StringName)
# What the page's keys do has changed: her figures opened or closed, another
# action (or none) on the thing under the cursor, or a slot that can be
# emptied or no longer can.
signal view_changed

enum State { FREE, HERE, ELSEWHERE, UNKNOWN }

const SKY := preload("res://ui/star_chart/star_sky.gdshader")
const DESIGN := Vector2(1520.0, 686.0)
# The slots in their row, and the emblem in each.
const LEFT := 10.0
const WIDE := 142.0
const SLOT_FOOT := 158.0
const HEAD := Vector2(WIDE * 0.5, 48.0)
const HEAD_STAR := 40.0
# The chosen one is lit: its emblem stands this much larger before a warm
# light, and the others are sunk to this share.
const LIT_SCALE := 1.18
const UNLIT := 0.5
# What the chosen slot can hold, down the room under them: a thing learned,
# and the shadow of one that is not.
const FIRST := 202.0
const STEP := 72.0
const SMALL := 26.0
const SHADOW_STEP := 50.0
const SHADOW := 17.0
# How far a list slides as it comes in.
const SLIDE := 22.0
# The window the thing is shown in use through, the words under it and the
# action.
const STAGE := Rect2(584.0, 0.0, 912.0, 452.0)
const NAME_LINE := 506.0
const WORDS_LINE := 548.0
const WORDS_ROOM := 648.0
const WORDS_STEP := 30.0
# From the last line of its words to the figures' captions, and from those to
# the values.
const FIGURES_DROP := 50.0
const VALUE_DROP := 38.0
# Between two figures, and the least where long ones need the room.
const FIGURE_GAP := 44.0
const FIGURE_GAP_LEAST := 20.0
const BUTTON := Rect2(1256.0, 476.0, 240.0, 56.0)
# She stands a little under the window's middle, her blows about it.
const STAGE_LOOK := Vector2(0.0, -18.0)
# The cursor rests this long on a thing before it is shown, so a run down the
# list builds no fight it will not show.
const WATCH_WAIT := 0.12
# Her figures: two columns of rows, close together in the page's middle, and
# the line under them that tells how the chosen one is made up.
const TABLE := Rect2(280.0, 84.0, 430.0, 392.0)
const TABLE_GAP := 100.0
const TABLE_STEP := 56.0
const TABLE_NOTE := 528.0
# The sky runs this far past the screen's edges, to cover it as the page
# slides in.
const SKY_MARGIN := 240.0
const SEAL_TIME := UIMotion.MOMENT_TIME + UIMotion.GOLD_TIME
const REFUSE_TIME := 0.3
const CELL_SNAP := 0.1
# Where a thing not learned yet is learned, by the kind of the slot.
const UNKNOWN_NOTES := {
	&"attack": "強化ツリーの武器の枝で覚えられる",
	&"skill_1": "強化ツリーのスキルの枝で覚えられる",
	&"skill_2": "強化ツリーのスキルの枝で覚えられる",
	&"special": "強化ツリーの必殺技の枝で覚えられる",
}
const HELD := "装備中"
# The value held now, before the one that would take its place.
const BEFORE := "%s → "
# [kind, name, key, pad button].
const SLOTS := [
	[&"attack", "攻撃", "左クリック", "X"],
	[&"skill_1", "スキル1", "Q", "Y"],
	[&"skill_2", "スキル2", "E", "B"],
	[&"special", "必殺技", "R", "LB"],
]
const SKILL_SLOT_OFFSET := 1
const ATTACK_SLOT := 0
const SPECIAL_SLOT := 3
# Her figures' two groups, a column each.
const GROUPS := ["戦う力", "探索と成長"]

var meta: MetaProgress
# The slot chosen, and whether her figures are open over the page.
var slot := 1
var details_open := false
# The cursor among what the slot can hold, and that list itself:
# {id, emblem, name, state, other} a thing (`other`: the slot that holds it
# now, or -1; a thing not learned has no name).
var row := 0
var entries: Array = []
# What is told of the thing under the cursor.
var told := {}
var shown_id: StringName = &""
# The row of her figures chosen.
var stat := 0
var stage: FightStage
var _base: HeroTuning
var _pad := false
# The slots an equip asked for would change, for the moment once it is saved.
var _changing: Array[int] = []
var _sealed: Array[int] = []
var _sky: ColorRect
# What the stage shows ("thing/weapon"), and the wait before it does.
var _watched := ""
var _watch_wait := 0.0
var _acts: Array = []
var _clock := 0.0
var _kicks := {}
var _zones: Array = []
var _hover: Variant = null
var _origin := Vector2.ZERO
var _zoom := 1.0
# The page is arranging itself: moving the cursor makes no sound.
var _quiet := true


func _ready() -> void:
	_base = load("res://data/hero/mio.tres")
	theme_type_variation = &"Loadout"
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sky = ColorRect.new()
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.show_behind_parent = true
	var night := ShaderMaterial.new()
	night.shader = SKY
	_sky.material = night
	add_child(_sky)
	# Under the page's own drawing, over the sky.
	stage = FightStage.new()
	stage.name = "InUse"
	stage.show_behind_parent = true
	stage.hide()
	add_child(stage)
	resized.connect(_fit)
	theme_changed.connect(_fit)
	visibility_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit.call_deferred)
	_fit()


# Places the design space in the rect, and the sky over the whole screen.
func _fit() -> void:
	if _sky == null or size.x <= 0.0 or size.y <= 0.0:
		return
	_zoom = minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_origin = ((size - DESIGN * _zoom) * 0.5).round()
	if stage != null:
		stage.position = _origin + STAGE.position * _zoom
		stage.size = STAGE.size * _zoom
	var screen := Rect2(Vector2.ZERO, size)
	if is_inside_tree():
		screen = get_global_transform().affine_inverse() * get_viewport_rect()
	_sky.position = screen.position - Vector2.ONE * SKY_MARGIN
	_sky.size = screen.size + Vector2.ONE * SKY_MARGIN * 2.0
	var night := _sky.material as ShaderMaterial
	night.set_shader_parameter(&"extent", _sky.size)
	night.set_shader_parameter(&"origin", _origin - _sky.position)
	night.set_shader_parameter(&"zoom", _zoom)
	# The chosen emblem is the page's only warm light: the sky's stands far off.
	night.set_shader_parameter(&"pole", -DESIGN * 10.0)
	night.set_shader_parameter(&"centre", (screen.get_center() - _origin) / _zoom)
	night.set_shader_parameter(&"reach", screen.size * 0.5 / _zoom)
	for item: StringName in [&"sky_deep", &"sky_light", &"sky_haze", &"lamp", &"speck"]:
		night.set_shader_parameter(item, get_theme_color(item))
	queue_redraw()


func refresh(current: MetaProgress) -> void:
	meta = current
	_quiet = true
	_list()
	row = clampi(row, 0, maxi(0, entries.size() - 1))
	_tell()
	_quiet = false
	queue_redraw()


# --- The page's state ---

# What the chosen slot can hold, in the game's order.
func _list() -> void:
	entries = []
	if meta == null:
		return
	# [data, whether it is learned, the slot that holds it].
	var things: Array = []
	match SLOTS[slot][0]:
		&"attack":
			for weapon in MetaProgress.WEAPONS:
				things.append([weapon, meta.owns_weapon(weapon.id), ATTACK_SLOT if meta.equipped_weapon().id == weapon.id else -1])
		&"special":
			for move in MetaProgress.SPECIALS:
				things.append([move, meta.owns_special(move.id), SPECIAL_SLOT if meta.special == move.id else -1])
		_:
			for skill in MetaProgress.SKILLS:
				var at := meta.slot_of(skill.id)
				things.append([skill, meta.owns_skill(skill.id), at + SKILL_SLOT_OFFSET if at >= 0 else -1])
	for thing: Array in things:
		var state := State.UNKNOWN
		if thing[1]:
			state = State.FREE if thing[2] < 0 else (State.HERE if thing[2] == slot else State.ELSEWHERE)
		entries.append({id = thing[0].id, emblem = thing[0].emblem, name = tr(thing[0].display_name) if thing[1] else "", state = state, other = thing[2] if thing[1] else -1})


func entry_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry: Dictionary in entries:
		ids.append(entry.id)
	return ids


# The row of what the slot holds, or of the first thing it could.
func _held_row() -> int:
	var first := -1
	for index in entries.size():
		if entries[index].state == State.HERE:
			return index
		if first < 0 and entries[index].state != State.UNKNOWN:
			first = index
	return maxi(0, first)


func _tell() -> void:
	told = {}
	shown_id = &""
	if meta != null and not entries.is_empty():
		var entry: Dictionary = entries[clampi(row, 0, entries.size() - 1)]
		shown_id = entry.id
		told = _account(entry)
	_call_watch()
	var acts := [action(), can_clear_slot()]
	if acts != _acts:
		_acts = acts
		view_changed.emit()


# What Enter does to the thing under the cursor ("" where it does nothing).
func action() -> String:
	return told.action if told.get("can", false) else ""


# Whether X has something to take out of the chosen slot.
func can_clear_slot() -> bool:
	return meta != null and slot != ATTACK_SLOT and not _slot_content(slot).is_empty()


# Goes to a slot, the cursor on what it holds.
func turn_to(to: int) -> void:
	to = clampi(to, 0, SLOTS.size() - 1)
	if to == slot and not details_open:
		return
	slot = to
	_list()
	row = _held_row()
	_tell()
	_kick(&"turn")
	_sound(&"ui_open")
	queue_redraw()


# C (Y): to her figures, and back to the slot left.
func toggle_details() -> void:
	details_open = not details_open
	stat = 0
	_tell()
	_kick(&"open")
	_sound(&"ui_open")
	view_changed.emit()
	queue_redraw()


func move_cursor(to: int) -> void:
	to = clampi(to, 0, maxi(0, entries.size() - 1))
	if to == row:
		return
	row = to
	_tell()
	_kick(&"move")
	_sound(&"ui_move")
	queue_redraw()


# Among her figures: down a column, or across to the other.
func move_stat(to: int) -> void:
	to = clampi(to, 0, stat_rows().size() - 1)
	if to == stat:
		return
	stat = to
	_sound(&"ui_move")
	queue_redraw()


func _cross_stats(way: int) -> void:
	var rows := stat_rows()
	var group: int = rows[stat][4]
	var place := stat - rows.find_custom(func(entry: Array) -> bool: return entry[4] == group)
	var first := rows.find_custom(func(entry: Array) -> bool: return entry[4] == group + way)
	if first < 0:
		return
	var count := rows.filter(func(entry: Array) -> bool: return entry[4] == group + way).size()
	move_stat(first + mini(place, count - 1))


# Enter (A) on the thing under the cursor: asks for it to be set.
func seal() -> void:
	if details_open or entries.is_empty():
		return
	if not _equip(shown_id):
		_refuse()


# X: asks for the chosen slot to be emptied.
func clear_slot() -> void:
	if details_open or not can_clear_slot():
		_refuse()
		return
	_changing = [slot]
	equip_requested.emit(MetaProgress.SPECIAL_SLOT if slot == SPECIAL_SLOT else slot - SKILL_SLOT_OFFSET, &"")


func _refuse() -> void:
	_kick(&"refuse")
	_sound(&"ui_deny")


# Called once an equip has been saved: the slots it changed flare, and the
# cursor rests on what the chosen one now holds.
func present_equip() -> void:
	_sealed = _changing
	_changing = []
	_quiet = true
	if not _slot_content(slot).is_empty():
		row = _held_row()
	_tell()
	_quiet = false
	_kick(&"seal")
	queue_redraw()


func focus_first() -> void:
	_quiet = true
	if details_open:
		details_open = false
		view_changed.emit()
	_list()
	row = _held_row()
	_tell()
	grab_focus()
	_quiet = false
	queue_redraw()


func _sound(cue: StringName) -> void:
	if not _quiet and is_visible_in_tree():
		GameAudio.play(self, cue, -22.0)


# --- The thing shown in use ---

# Has the stage show the thing under the cursor, once the cursor rests.
func _call_watch() -> void:
	var wanted := ""
	if not details_open and not told.is_empty() and not told.unknown:
		wanted = "%s/%s" % [shown_id, meta.weapon]
	if wanted == _watched:
		return
	_watched = wanted
	if wanted.is_empty():
		stage.halt()
		stage.hide()
		return
	_watch_wait = WATCH_WAIT


func _watch() -> void:
	var shown := StageScenes.gear(shown_id, meta.equipped_weapon())
	stage.show()
	stage.show_scene(shown[0], 0, shown[1], STAGE_LOOK)
	_kick(&"watch")


# --- What things are and do ---

func _slot_content(index: int) -> StringName:
	match SLOTS[index][0]:
		&"attack":
			return meta.equipped_weapon().id
		&"special":
			return meta.special if meta.owns_special(meta.special) else &""
	return meta.loadout[index - SKILL_SLOT_OFFSET]


func _slot_key(index: int) -> String:
	return tr(SLOTS[index][3] if _pad else SLOTS[index][2])


# The thing itself: a Moveset, a SkillData or a SpecialData (null: none).
func _thing(id: StringName) -> Resource:
	var weapon := MetaProgress.find_weapon(id)
	if weapon != null:
		return weapon
	var skill := MetaProgress.find_skill(id)
	return skill if skill != null else MetaProgress.find_special(id)


# Asks for the thing to be set in the chosen slot; false when that would
# change nothing or cannot be.
func _equip(id: StringName) -> bool:
	if meta == null or not told.get("can", false):
		return false
	_changing = [slot]
	if slot == ATTACK_SLOT:
		equip_requested.emit(MetaProgress.WEAPON_SLOT, id)
	elif slot == SPECIAL_SLOT:
		equip_requested.emit(MetaProgress.SPECIAL_SLOT, id)
	else:
		var other := meta.slot_of(id)
		if other >= 0:
			_changing.append(other + SKILL_SLOT_OFFSET)
		equip_requested.emit(slot - SKILL_SLOT_OFFSET, id)
	return true


# What is told of a thing: its name, what it is for, its figures ([caption,
# value] each, in the same order for everything a slot can hold) and the one
# action on it (`can`: it would change something; `swaps`: with the other
# skill slot).
func _account(entry: Dictionary) -> Dictionary:
	var account := {emblem = entry.emblem, unknown = entry.state == State.UNKNOWN, name = entry.name, description = "", figures = [], action = "", can = false, swaps = false}
	if account.unknown:
		account.description = tr(UNKNOWN_NOTES[SLOTS[slot][0]])
		return account
	var thing := _thing(entry.id)
	account.description = tr(thing.description)
	account.figures = _figures(thing)
	account.can = entry.state != State.HERE
	account.swaps = entry.state == State.ELSEWHERE
	if entry.state == State.HERE:
		account.action = tr(HELD)
	elif account.swaps:
		account.action = tr("移す") if _slot_content(slot).is_empty() else tr("入れ替える")
	else:
		account.action = tr("持ち替える") if slot == ATTACK_SLOT else tr("装備する")
	return account


func _figures(thing: Resource) -> Array:
	if thing is Moveset:
		return [
			[tr("連撃"), tr("%d段") % thing.combo.size()],
			[tr("締めの一撃"), _power(thing.combo[-1].damage_scale)],
			[tr("溜め攻撃"), _power(thing.charged.damage_scale)],
			[tr("溜め攻撃の範囲"), _reach(thing.charged)]]
	if thing is SpecialData:
		return [
			[tr("必要ゲージ"), _number(thing.charge)],
			[tr("威力"), _power(thing.attack.damage_scale * (1.0 + meta.bonus(&"special_power")))],
			[tr("範囲"), _reach(thing.attack)]]
	return [
		[tr("再使用"), tr("%s秒") % _number(thing.cooldown)],
		[tr("威力"), _power(thing.attack.damage_scale)],
		[tr("範囲"), _reach(thing.attack)]]


# A blow's power, as a share of her attack.
func _power(scale: float) -> String:
	return "%d%%" % roundi(scale * 100.0)


# How far an attack reaches: round her, or ahead of her.
func _reach(attack: AttackData) -> String:
	if attack.projectile != null:
		return tr("前方%s") % _cells(attack.projectile.distance)
	return tr("半径%s" if attack.shape == AttackData.Shape.CIRCLE else "前方%s") % _cells(attack.reach)


# A distance in pixels as the floor's cells ("2.9マス").
func _cells(pixels: float) -> String:
	return _number(pixels / AreaGround.CELL, CELL_SNAP) + tr("マス")


# Her figures: [name, value, how it is made up, whether an upgrade held raises
# it, its group (0 戦う力, 1 探索と成長)] a row, group by group.
func stat_rows() -> Array:
	var tuned := meta.tuning(_base)
	var rules := meta.lasting()
	# Her pace against the pace she starts with: pixels a second are not
	# words of the world.
	var pace := roundi(tuned.max_speed / _base.max_speed * 100.0)
	var rising: Array[String] = []
	if rules[&"level_heal"] > 0.0:
		rising.append(tr("回復%d%%") % roundi(rules[&"level_heal"] * 100.0))
	if rules[&"level_burst"] > 0.0:
		rising.append(tr("衝撃"))
	if rules[&"level_ward"] > 0.0:
		rising.append(tr("無敵%s秒") % _number(rules[&"level_ward"]))
	if rules[&"level_haste"] > 0.0:
		rising.append(tr("振り+%d%%") % roundi(rules[&"level_haste"] * 100.0))
	return [
		[tr("最大HP"), str(tuned.max_hp), _breakdown(&"max_hp", str(_base.max_hp), ""), _raised([&"max_hp"]), 0],
		# What a blow loses to her guard, as an amount: "0" under "damage
		# taken" read as taking none.
		[tr("ダメージの軽減"), str(tuned.defense), _breakdown(&"defense", "0", ""), _raised([&"defense"]), 0],
		[tr("攻撃力"), _number(tuned.power), tr("基礎 %s") % _number(_base.power), false, 0],
		[tr("移動速度"), "%d%%" % pace, _breakdown(&"move_speed", "100%", "%", 100.0), _raised([&"move_speed"]), 0],
		[tr("ダッシュ"), tr("%d回 / %s秒") % [tuned.dash_charges, _number(tuned.dash_cooldown)], tr("基礎 %d回 / %s秒%s%s") % [_base.dash_charges, _number(_base.dash_cooldown), _parts(&"dash_charges", tr("回"), 1.0), _parts(&"dash_cooldown", tr("秒"), 1.0)], _raised([&"dash_charges", &"dash_cooldown"]), 0],
		[tr("被弾後の無敵"), tr("%s秒") % _number(tuned.hurt_mercy), _breakdown(&"hurt_mercy", tr("%s秒") % _number(_base.hurt_mercy), tr("秒")), _raised([&"hurt_mercy"]), 0],
		[tr("不屈"), tr("あり") if rules[&"last_stand"] > 0.0 else tr("なし"), _breakdown(&"last_stand", tr("なし"), ""), _raised([&"last_stand"]), 0],
		[tr("宝石を吸い寄せる範囲"), _cells(GemField.PULL_RADIUS + rules[&"gem_pull"]), _breakdown(&"gem_pull", _cells(GemField.PULL_RADIUS), tr("マス"), 1.0 / AreaGround.CELL, CELL_SNAP), _raised([&"gem_pull"]), 1],
		[tr("回復の報酬"), tr("最大HPの%d%%") % roundi((RunDirector.HEAL_SHARE + rules[&"heal_share"]) * 100.0), _breakdown(&"heal_share", "%d%%" % roundi(RunDirector.HEAL_SHARE * 100.0), "%", 100.0), _raised([&"heal_share"]), 1],
		[tr("報酬の残響"), "+%d%%" % roundi(rules[&"echo_rate"] * 100.0), _breakdown(&"echo_rate", "+0%", "%", 100.0), _raised([&"echo_rate"]), 1],
		[tr("得る経験値"), "+%d%%" % roundi(rules[&"exp_rate"] * 100.0), _breakdown(&"exp_rate", "+0%", "%", 100.0), _raised([&"exp_rate"]), 1],
		[tr("レベルアップのカード"), tr("%d枚") % (BuildState.OFFER_COUNT + roundi(rules[&"offer_count"])), _breakdown(&"offer_count", tr("%d枚") % BuildState.OFFER_COUNT, tr("枚")), _raised([&"offer_count"]), 1],
		[tr("引き直し"), tr("探索ごとに%d回") % roundi(rules[&"reroll"]), _breakdown(&"reroll", tr("0回"), tr("回")), _raised([&"reroll"]), 1],
		[tr("レベルアップの瞬間"), tr("%dつ") % rising.size() if not rising.is_empty() else tr("なし"), tr("、").join(rising) if not rising.is_empty() else tr("光の癒やし・光の衝撃・光の加護・高揚で増える"), not rising.is_empty(), 1],
	]


func _raised(effects: Array[StringName]) -> bool:
	return MetaProgress.UPGRADES.any(func(upgrade: Resource) -> bool: return upgrade.effect in effects and meta.rank(upgrade.id) > 0)


# "基礎 100　鍛えた体 +45": the base and each upgrade held that adds to it.
func _breakdown(effect: StringName, base: String, unit: String, scale: float = 1.0, snap: float = 0.01) -> String:
	return tr("基礎 %s%s") % [base, _parts(effect, unit, scale, snap)]


func _parts(effect: StringName, unit: String, scale: float, snap: float = 0.01) -> String:
	var text := ""
	for upgrade in MetaProgress.UPGRADES:
		var rank := meta.rank(upgrade.id)
		if upgrade.effect == effect and rank > 0:
			var amount := upgrade.per_rank * rank * scale
			text += "　%s %s%s%s" % [tr(upgrade.display_name), "+" if amount >= 0.0 else "", _number(amount, snap), unit]
	return text


func _number(value: float, snap: float = 0.01) -> String:
	var snapped := snappedf(value, snap)
	return str(roundi(snapped)) if is_equal_approx(snapped, roundf(snapped)) else str(snapped)


# --- Clock ---

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	if _watch_wait > 0.0:
		_watch_wait -= delta
		if _watch_wait <= 0.0:
			_watch()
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

func _input(event: InputEvent) -> void:
	var now_pad := _pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		now_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		now_pad = false
	if now_pad != _pad:
		_pad = now_pad
		queue_redraw()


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
				_step(-1)
				accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				_step(1)
				accept_event()
		return
	var handled := true
	if event.is_action_pressed(&"ui_up", true):
		_step(-1)
	elif event.is_action_pressed(&"ui_down", true):
		_step(1)
	elif event.is_action_pressed(&"ui_left", true) or _pressed(event, KEY_Q, JOY_BUTTON_LEFT_SHOULDER):
		_turn(-1)
	elif event.is_action_pressed(&"ui_right", true) or _pressed(event, KEY_E, JOY_BUTTON_RIGHT_SHOULDER):
		_turn(1)
	elif event.is_action_pressed(&"ui_accept"):
		seal()
	elif _pressed(event, KEY_C, JOY_BUTTON_Y):
		toggle_details()
	elif _pressed(event, KEY_X, JOY_BUTTON_X) or _pressed(event, KEY_DELETE, -1):
		clear_slot()
	elif event.is_action_pressed(&"ui_cancel") and details_open:
		# Back from her figures returns to the slots; from the slots the hub
		# takes the back.
		toggle_details()
	else:
		handled = false
	if handled:
		accept_event()


func _step(way: int) -> void:
	if details_open:
		move_stat(stat + way)
	else:
		move_cursor(row + way)


func _turn(way: int) -> void:
	if details_open:
		_cross_stats(way)
	else:
		turn_to(slot + way)


func _pressed(event: InputEvent, key: Key, button: int) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and event.keycode == key
	return event is InputEventJoypadButton and event.pressed and event.button_index == button


func _press(id: Variant) -> void:
	var what: Array = id
	match what[0]:
		&"slot":
			turn_to(what[1])
		&"row":
			if row == what[1]:
				seal()
			else:
				move_cursor(what[1])
		&"seal":
			seal()
		&"stat":
			move_stat(what[1])


func _zone(rect: Rect2, id: Variant) -> void:
	_zones.append([rect, id])


func _zone_at(point: Vector2) -> Variant:
	var at := (point - _origin) / _zoom
	for index in range(_zones.size() - 1, -1, -1):
		if (_zones[index][0] as Rect2).has_point(at):
			return _zones[index][1]
	return null


func _hovered(kind: StringName, index: int) -> bool:
	if not _hover is Array:
		return false
	var what: Array = _hover
	return what[0] == kind and what.size() > 1 and what[1] == index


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


func _words(at: Vector2, words: String, face: StringName, size: StringName, colour: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(_face(face), at, words, align, width, _size(size), colour)


func _width(words: String, face: StringName, size: StringName) -> float:
	return _face(face).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(size)).x


func _ring(centre: Vector2, radius: float, colour: Color, width := 1.5) -> void:
	draw_arc(centre, radius, 0.0, TAU, maxi(32, int(radius * 0.9)), colour, width, true)


# A soft round light.
func _glow(centre: Vector2, radius: float, colour: Color) -> void:
	for index in 32:
		var from := centre + Vector2.from_angle(TAU * index / 32.0) * radius
		var to := centre + Vector2.from_angle(TAU * (index + 1) / 32.0) * radius
		draw_polygon(PackedVector2Array([centre, from, to]), PackedColorArray([colour, Color(colour, 0.0), Color(colour, 0.0)]))


# A rect whose colour runs from `first` to `last`, down it or across it.
func _fall(rect: Rect2, first: Color, last: Color, across := false) -> void:
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	draw_polygon(corners, PackedColorArray([first, last, last, first] if across else [first, first, last, last]))


# A thing's medallion: whole, or darkened to a shadow when not learned.
func _medal(centre: Vector2, radius: float, key: String, known := true, share := 1.0) -> void:
	var art := EmblemIcons.texture(key)
	if art != null:
		draw_texture_rect(art, Rect2(centre - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(1.0, 1.0, 1.0, share) if known else _colour(&"veil", share))


# How far through its moment a slot an equip just changed is (1 to 0), or 0.
func _flare(index: int) -> float:
	return 1.0 - clampf(_since(&"seal") / SEAL_TIME, 0.0, 1.0) if _sealed.has(index) else 0.0


func _draw() -> void:
	_zones.clear()
	if meta == null:
		return
	draw_set_transform(_origin, 0.0, Vector2.ONE * _zoom)
	if details_open:
		_draw_table()
	else:
		_draw_slots()
		_draw_list()
		_draw_told()
	draw_set_transform(Vector2.ZERO)


# Her four slots in a row: the emblem and the name of what each holds, and
# the slot's own name and key under them. The chosen one is lit, as a lantern
# would light it.
func _draw_slots() -> void:
	var grown := _eased(&"turn", UIMotion.ENTER_TIME)
	for index in SLOTS.size():
		var x := LEFT + index * WIDE
		var open := index == slot
		var centre := Vector2(x, 0.0) + HEAD
		var radius := HEAD_STAR * (lerpf(1.0, LIT_SCALE, grown) if open else 1.0)
		var held := _slot_content(index)
		var lit := _flare(index)
		if open:
			var flicker := 0.94 + 0.06 * sin(_clock * 3.1) * sin(_clock * 1.7)
			_glow(centre, 112.0 * flicker, _colour(&"lamp", 0.34 * grown))
			_glow(centre, 66.0, _colour(&"lamp", 0.4 * grown * flicker))
		if lit > 0.0:
			_glow(centre, 90.0 + 50.0 * lit, _colour(&"gold", 0.5 * lit))
			_ring(centre, HEAD_STAR + 8.0 + 44.0 * (1.0 - lit), _colour(&"gold", lit), 2.5)
		var hovered := _hovered(&"slot", index)
		if held.is_empty():
			draw_circle(centre, radius * 0.86, _colour(&"void"))
			_ring(centre, radius * 0.86, _colour(&"soft" if open or hovered else &"dark"), 2.0)
		else:
			_medal(centre, radius, _thing(held).emblem, true, 1.0 if open else (0.8 if hovered else UNLIT))
		var words := slot_words(index)
		_words(Vector2(centre.x - _width(words[0], &"title_font", words[2]) * 0.5, 122.0), words[0], &"title_font", words[2], _colour(&"pale" if open else &"dim"))
		_words(Vector2(centre.x - _width(words[1], &"font", &"note_size") * 0.5, 148.0), words[1], &"font", &"note_size", _colour(&"soft" if open else &"dim", 1.0 if open else 0.85))
		_zone(Rect2(x, 0.0, WIDE, SLOT_FOOT), [&"slot", index])
	if told.get("swaps", false):
		_draw_swap(Vector2(LEFT + WIDE * (SKILL_SLOT_OFFSET + 1), HEAD.y))


# What a slot says under its emblem: [the name of what it holds, the slot's
# own name and key, the size the first is written in]: a long name goes in
# the smaller one, and a slot whose name and key are too long together says
# its key alone, so that both stand clear of their neighbours.
func slot_words(index: int) -> Array:
	var held := _slot_content(index)
	var holds := tr(_thing(held).display_name) if not held.is_empty() else tr("空き")
	var place := "%s  %s" % [tr(SLOTS[index][1]), _slot_key(index)]
	if _width(place, &"font", &"note_size") > WIDE - 16.0:
		place = _slot_key(index)
	return [holds, place, &"body_size" if _width(holds, &"title_font", &"body_size") <= WIDE - 12.0 else &"note_size"]


# Arrows between the skill slots: what they hold will change places, or, the
# chosen one empty, what the other holds will come over.
func _draw_swap(centre: Vector2) -> void:
	var colour := _colour(&"gold")
	var ways: Array[float] = [-1.0, 1.0]
	if _slot_content(slot).is_empty():
		ways = [1.0 if slot > SKILL_SLOT_OFFSET else -1.0]
		centre.y -= 6.0 * ways[0]
	for way in ways:
		var tip := centre + Vector2(13.0, 6.0) * way
		draw_line(centre + Vector2(-13.0, 6.0) * Vector2(way, way), tip, colour, 2.0, true)
		draw_polyline(PackedVector2Array([tip + Vector2(-6.0, -5.0) * Vector2(way, 1.0), tip, tip + Vector2(-6.0, 5.0) * Vector2(way, 1.0)]), colour, 2.0, true)


# The rows of what the chosen slot can hold: [middle, height] each.
func list_rows() -> Array:
	var rows := []
	var y := FIRST - STEP * 0.5
	for entry: Dictionary in entries:
		var high := SHADOW_STEP if entry.state == State.UNKNOWN else STEP
		rows.append([y + high * 0.5, high])
		y += high
	return rows


# Another slot's list slides in from the side it was lit on.
func _draw_list() -> void:
	var rows := list_rows()
	var come := _eased(&"turn", UIMotion.ENTER_TIME)
	var slide := SLIDE * (come - 1.0)
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var known: bool = entry.state != State.UNKNOWN
		var at := Vector2(LEFT + 52.0 + slide, rows[index][0])
		var room := Rect2(LEFT, at.y - rows[index][1] * 0.5, WIDE * SLOTS.size(), rows[index][1])
		var radius := SMALL if known else SHADOW
		var chosen := index == row
		if chosen:
			_fall(room.grow_individual(0.0, -4.0, 0.0, -4.0), _colour(&"lamp", 0.2 * come), _colour(&"lamp", 0.05 * come), true)
			_ring(at, radius + 5.0, _colour(&"gold" if has_focus() else &"dim", come), 2.5)
		elif _hovered(&"row", index):
			_ring(at, radius + 5.0, _colour(&"pale", 0.5), 1.5)
		_medal(at, radius, entry.emblem, known, come)
		_zone(room, [&"row", index])
		if not known:
			continue
		_words(at + Vector2(52.0, 8.0), entry.name, &"title_font", &"body_size", _colour(&"pale" if chosen else &"soft", come))
		# Where it is set now: that slot's key, as it stands under the slot.
		if entry.other >= 0:
			_words(Vector2(room.position.x, at.y + 6.0), _slot_key(entry.other), &"font", &"note_size", _colour(&"pale" if entry.state == State.HERE else &"dim", come), HORIZONTAL_ALIGNMENT_RIGHT, room.size.x - 36.0)


# The thing under the cursor: in use through the window (a shadow, and where
# it is learned, for one that is not), and its words.
func _draw_told() -> void:
	if told.is_empty():
		return
	var left := STAGE.position.x
	if told.unknown:
		var dark := StyleBoxFlat.new()
		dark.bg_color = _colour(&"void", 0.7)
		dark.set_corner_radius_all(roundi(STAGE.size.y * 0.05))
		draw_style_box(dark, STAGE)
		_medal(STAGE.get_center() - Vector2(0.0, 30.0), 84.0, told.emblem, false)
		_words(Vector2(left, STAGE.end.y - 72.0), told.description, &"font", &"body_size", _colour(&"soft"), HORIZONTAL_ALIGNMENT_CENTER, STAGE.size.x)
		return
	var fade := 0.35 + 0.65 * minf(_eased(&"move", UIMotion.SELECT_TIME), _eased(&"turn", UIMotion.SELECT_TIME))
	_words(Vector2(left, NAME_LINE), told.name, &"title_font", &"name_size", _colour(&"pale", fade))
	var words := TextWrap.balanced(told.description, _face(&"font"), _size(&"body_size"), WORDS_ROOM)
	var y := WORDS_LINE
	for line in words.split("\n"):
		_words(Vector2(left, y), line, &"font", &"body_size", _colour(&"soft", fade))
		y += WORDS_STEP
	_draw_figures(y - WORDS_STEP + FIGURES_DROP, fade)
	_draw_action()


# Its figures side by side: what each is over its value, and before a value
# that would change, small, the one the slot has now.
func _draw_figures(y: float, fade: float) -> void:
	var x := STAGE.position.x
	var columns := figure_columns()
	var room := STAGE.size.x
	for figure: Array in columns:
		room -= figure[3]
	var gap := clampf(room / maxi(1, columns.size() - 1), FIGURE_GAP_LEAST, FIGURE_GAP)
	for figure: Array in columns:
		_words(Vector2(x, y), figure[0], &"font", &"note_size", _colour(&"dim"))
		var at := Vector2(x, y + VALUE_DROP)
		if not figure[2].is_empty():
			var before := BEFORE % figure[2]
			_words(at, before, &"font", &"note_size", _colour(&"dim", fade))
			at.x += _width(before, &"font", &"note_size")
		_draw_value(at, figure[1], _colour(&"pale", fade), _colour(&"soft", fade))
		x += figure[3] + gap


# [caption, value, the slot's value now where it differs (its unit left to the
# value it stands before), width] a figure.
func figure_columns() -> Array:
	var held := _thing(_slot_content(slot))
	var now := _figures(held) if held != null else []
	var columns := []
	for index in told.figures.size():
		var figure: Array = told.figures[index]
		var before: String = now[index][1] if index < now.size() and now[index][1] != figure[1] else ""
		var parts := _value_parts(before)
		if parts.size() > 1 and not parts[-1][1]:
			before = before.trim_suffix(parts[-1][0])
		var wide := value_width(figure[1])
		if not before.is_empty():
			wide += _width(BEFORE % before, &"font", &"note_size")
		columns.append([figure[0], figure[1], before, maxf(wide, _width(figure[0], &"font", &"note_size"))])
	return columns


# The one action, or, for what the slot already holds, that it does.
func _draw_action() -> void:
	if not told.can:
		_words(Vector2(BUTTON.position.x, BUTTON.get_center().y + 7.0), told.action, &"font", &"body_size", _colour(&"dim"), HORIZONTAL_ALIGNMENT_RIGHT, BUTTON.size.x)
		return
	var refused := clampf(_since(&"refuse") / REFUSE_TIME, 0.0, 1.0)
	var button := BUTTON
	button.position.x += sin(refused * TAU * 2.0) * 5.0 * (1.0 - refused)
	var plate := StyleBoxFlat.new()
	plate.bg_color = _colour(&"brass", 0.5 if _hover is Array and _hover[0] == &"seal" else 0.34)
	plate.border_color = _colour(&"gold")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(4)
	draw_style_box(plate, button)
	_words(Vector2(button.position.x, button.get_center().y + 8.0), told.action, &"title_font", &"body_size", _colour(&"pale"), HORIZONTAL_ALIGNMENT_CENTER, button.size.x)
	_zone(BUTTON, [&"seal"])


# Her figures in full: two columns, a row a figure, those the upgrades have
# raised in gold with a mark; and under them how the chosen one is made up.
func _draw_table() -> void:
	var rows := stat_rows()
	var fade := _eased(&"open", UIMotion.SELECT_TIME)
	for group in GROUPS.size():
		var x := TABLE.position.x + group * (TABLE.size.x + TABLE_GAP)
		_words(Vector2(x, TABLE.position.y - 22.0), tr(GROUPS[group]), &"title_font", &"body_size", _colour(&"soft", fade))
		var y := TABLE.position.y
		for index in rows.size():
			var entry: Array = rows[index]
			if entry[4] != group:
				continue
			var room := Rect2(x - 20.0, y, TABLE.size.x + 40.0, TABLE_STEP)
			var chosen := index == stat
			if chosen:
				_fall(room, _colour(&"lamp", 0.24), _colour(&"lamp", 0.08), true)
			_words(Vector2(x, y + 37.0), entry[0], &"font", &"body_size", _colour(&"pale" if chosen else &"soft", fade))
			var ink := _colour(&"gold" if entry[3] else &"pale", fade)
			var at := Vector2(x + TABLE.size.x - value_width(entry[1]), y + 38.0)
			_draw_value(at, entry[1], ink, ink if entry[3] else _colour(&"soft", fade))
			if entry[3]:
				draw_colored_polygon(PackedVector2Array([at + Vector2(-20.0, -6.0), at + Vector2(-14.0, -16.0), at + Vector2(-8.0, -6.0)]), ink)
			_zone(room, [&"stat", index])
			y += TABLE_STEP
	_words(Vector2(TABLE.position.x, TABLE_NOTE), stat_note(rows[stat]), &"font", &"note_size", _colour(&"soft", fade))


# How a figure is made up, by its name.
func stat_note(entry: Array) -> String:
	return "%s　%s" % [entry[0], entry[2]]


# A value in its parts: [words, whether a number] each. Numbers are written
# large and the words about them small; words alone stand at the body's size.
func _value_parts(value: String) -> Array:
	var parts := []
	for letter in value:
		var number := letter in "0123456789.+-"
		if parts.is_empty() or parts[-1][1] != number:
			parts.append(["", number])
		parts[-1][0] += letter
	return parts


func _part_look(parts: Array, part: Array) -> Array[StringName]:
	if part[1]:
		return [&"bold_font", &"figure_size"]
	return [&"font", &"note_size" if parts.size() > 1 else &"body_size"]


func value_width(value: String) -> float:
	var parts := _value_parts(value)
	var wide := 0.0
	for part: Array in parts:
		var look := _part_look(parts, part)
		wide += _width(part[0], look[0], look[1])
	return wide


func _draw_value(at: Vector2, value: String, number_ink: Color, word_ink: Color) -> void:
	var parts := _value_parts(value)
	for part: Array in parts:
		var look := _part_look(parts, part)
		_words(at, part[0], look[0], look[1], number_ink if part[1] else word_ink)
		at.x += _width(part[0], look[0], look[1])
