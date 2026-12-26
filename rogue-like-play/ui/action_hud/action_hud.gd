class_name ActionHud
extends CanvasLayer

# The HUD of the real-time fight, its corners kept quiet: what a decision is
# made on stands there always and is told large, the rest comes only when it
# happens, and the ground round the hero is clear:
# - along the top edge, the run's experience, its level at the right end;
# - at the top centre, the goal: what to do, small, over how much of it is
#   left, large, and a short line of how far it has come; the boss's gauge
#   takes its place once the boss is in;
# - at the bottom left, her health in a painted frame with a heart crest, the
#   boss gauge's counterpart (a trail shows what a blow took), its figure
#   large over it; at 30% or less the gauge pulses with the screen's edges;
# - at the bottom centre, right under her, her actions as round slots (attack, dash, skills,
#   special move) with their keys, a sweep and the seconds left while they
#   come back and a flare as they do, pips for the dashes, a ring while she
#   charges, and the special's gauge as a ring (it pulses gold once full);
# - at the top right under the level, the run's echo, for a moment after some
#   is gained: it cannot be spent in a fight;
# - at the bottom right, the boons taken as small emblems, their ranks left to
#   the menu; a setting puts them away;
# - over her actions, the rest of the controls as the key guide the other
#   screens use (keys named on a keyboard, painted caps on a gamepad), while
#   an area begins;
# - a banner over the middle for the area's name, its clearing, her fall and
#   the boss's rage;
# - at 30% health or less, the screen's edges pulse red, deeper and faster
#   the less is left;
# - toward a boss, an elite, or the last few foes of an arena's wave that
#   stand outside the view, a small arrow at the edge of the ground kept
#   clear, so what is left to fell (and what may shoot from out of sight)
#   can be found.
# The foes felled are not here: no choice in a fight is made on them, and the
# run's result tells them. Each part stands
# in a soft dark of its own (HubUI.pool), so its words read on a bright floor.
# It only reads the area (and its `run`, `director`, `waves` and `boss_foe`,
# when it has them). A trial area (the sandbox) adds its keys and counters.

# The controls under the fight: [keys, gamepad buttons, what they do].
const CONTROLS := [
	["WASD", "左スティック", "移動"],
	["左クリック長押し", "X・RT長押し", "溜め攻撃"],
	["Esc", "START", "メニュー"],
]
# The action slots' emblems, and their keys on a keyboard and a gamepad.
const SLOTS := [
	[&"strike", "weapon_sword", "左クリック", "X"],
	[&"dash", "double_dash", "Space", "A"],
	[&"skill", "hammer_damage", "Q", "Y"],
	[&"skill_2", "hammer_damage", "E", "B"],
	[&"special", "seal_special", "R", "LB"],
]
# The skill slots' HUD keys, in the motor's slot order.
const SKILL_SLOTS: Array[StringName] = [&"skill", &"skill_2"]
const CHARGE_COLOR := Color("ffd27a")
# The echo bar: how brightly and for how long it glints as echoes come in
# and as a level is gained, and how fast it runs to its new length (bars a
# second at the least; the share of what is left a second when far behind).
const EXP_FLASH := 1.5
const EXP_FLASH_TIME := 0.22
const LEVEL_FLASH := 1.9
const LEVEL_FLASH_TIME := 0.6
const EXP_RUN := 0.5
const EXP_EASE := 10.0
# The star at the echo bar's end, and from what share of the bar it starts
# to breathe brighter (a level is near).
const EXP_TIP := 6.0
const EXP_NEAR := 0.78
# The keys' hint is shown as an area begins and fades once the fight is under
# way: it is small print over the floor, not needed while she fights.
const GUIDE_TIME := 9.0
const GUIDE_FADE := 0.8
# The echo is shown this long after the last of it came in.
const ECHO_TIME := 2.5
const ECHO_FADE := 0.4
const ECHO_SIGN := 9.0
# The special's slot pulses this fast (per second) and this much once full.
const SPECIAL_PULSE := 1.6
const SPECIAL_SWELL := 0.08
# The banner sits this far above the middle, clear of the hero.
const MESSAGE_RISE := 190.0
const EDGE := 32.0
# The key guide, and the lesson in its place, stand this far over the bottom
# edge's row, clear of the action slots under them.
const GUIDE_RISE := 104.0
# An action slot's room, wide enough for its key's name.
const SLOT_WIDTH := 84.0
const BOSS_WIDTH := 556.0
# The boons' emblems: how large, and how many to a row (all 32 fit in four).
# They are held a little back, so they never lead over her actions.
const BOON_SIZE := 30.0
const BOON_GAP := 4.0
const BOON_COLUMNS := 8
const BOON_TINT := Color(0.86, 0.86, 0.86)
# The health fill's length, inside the frame's channel, and the frame's zoom.
const BAR_WIDTH := 264.0
const HP_ZOOM := 0.8
# The health bar's frame (built by tools/build_gauges.py) and, measured by
# `python tools/build_gauges.py hero --measure`, its caps and channel; update
# them when the picture changes.
const HP_FRAME := preload("res://art/ui/hero_gauge.png")
const HP_CAP_LEFT := 45
const HP_CAP_RIGHT := 17
const HP_CHANNEL_TOP := 17
const HP_CHANNEL_BOTTOM := 32
const GOAL_WIDTH := 220.0
# The share of health from which the edges pulse, and their pulse rates (per
# second) at that share and at the last of it.
const DANGER_SHARE := 0.3
const DANGER_RATE := Vector2(1.2, 2.6)
# How much brighter the health's fill burns at the top of a pulse.
const DANGER_GLOW := 0.9
# The arrows toward foes out of view stand on a frame this far in from the
# screen's sides, top and bottom (clear of the HUD's rows); an arena's
# crowd is pointed at once this few are left in its wave.
const POINTER_INSET := Vector2(56.0, 0.0)
const POINTER_TOP := 132.0
const POINTER_BOTTOM := 156.0
const POINTER_FEW := 5
const POINTER_SIZE := 11.0

var area: CombatArea
var hp_gauge: FramedGauge
var hp_bar: ProgressBar
var hp_trail: ProgressBar
var hp_value: Label
var hp_max: Label
var exp_bar: ProgressBar
var level_label: Label
# The goal at the top centre: what to do, how much is left, how far it has come.
var goal: VBoxContainer
var goal_caption: Label
var info: Label
var goal_bar: Range
# The run's echo, shown for a moment after some is gained.
var echo_row: HBoxContainer
var echo_label: Label
var trial_label: Label
var slots: Dictionary[StringName, ActionSlot] = {}
# The skill slot's key (the seconds left while it comes back).
var skill_label: Label
var guide: KeyGuide
# The control being taught in a first run's first area, in the guide's place
# (which waits meanwhile): the same key guide, larger, one hint at a time (show_lesson).
var lesson: KeyGuide
# The health (bottom left), the action slots (bottom centre) and the boons
# taken (bottom right).
var vitals: VBoxContainer
var actions: HBoxContainer
var boons: Control
# A trial area's own keys, over the guide.
var trial_keys: Label
var banner: PanelContainer
var message: Label
var boss_gauge: BossGauge
var danger: TextureRect
# The arrows toward foes out of view, drawn every frame.
var pointers: Control
var _exp_tip: Control
var _tip_glow := 0.0
var _tip_seen := 0
var _near_time := 0.0
# How long the keys' hint has been shown.
var _guide_shown := 0.0
# The echo last shown (-1: none yet) and how long it is still to be shown.
var _echo_seen := -1
var _echo_left := 0.0
var _root: Control
var _cinema: Tween
var _cinematic := false
# The echoes and the level last shown (-1: none yet).
var _exp_seen := -1
var _level_seen := -1
var _special_full := false
var _special_time := 0.0
var _danger_time := 0.0


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root
	_build_danger(root)
	pointers = Control.new()
	pointers.set_anchors_preset(Control.PRESET_FULL_RECT)
	pointers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pointers.draw.connect(_draw_pointers)
	root.add_child(pointers)
	_build_top(root)
	_build_bottom(root)
	boss_gauge = BossGauge.new()
	boss_gauge.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_gauge.offset_left = -BOSS_WIDTH * 0.5
	boss_gauge.offset_right = BOSS_WIDTH * 0.5
	boss_gauge.offset_top = 34
	boss_gauge.offset_bottom = 126
	boss_gauge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(boss_gauge)
	boss_gauge.hide()
	# Over the dark the goal and the boss's gauge stand in.
	root.move_child(exp_bar, -1)
	root.move_child(level_label, -1)
	banner = PanelContainer.new()
	banner.theme_type_variation = &"BannerBand"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.position.y -= MESSAGE_RISE
	root.add_child(banner)
	message = _label(banner, &"HudBanner")
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.hide()


# Clear in the middle, red at the edges; under the rest of the HUD.
func _build_danger(root: Control) -> void:
	var red := root.get_theme_color(&"font_color", &"HpCaption")
	var fade := Gradient.new()
	fade.set_color(0, Color(red, 0.0))
	fade.set_color(1, Color(red, 0.55))
	fade.add_point(0.6, Color(red, 0.0))
	var edges := GradientTexture2D.new()
	edges.gradient = fade
	edges.fill = GradientTexture2D.FILL_RADIAL
	edges.fill_from = Vector2(0.5, 0.5)
	edges.fill_to = Vector2(0.5, 1.12)
	danger = TextureRect.new()
	danger.texture = edges
	danger.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	danger.stretch_mode = TextureRect.STRETCH_SCALE
	danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(danger)
	danger.hide()


func _build_top(root: Control) -> void:
	exp_bar = ProgressBar.new()
	exp_bar.theme_type_variation = &"ExpBar"
	exp_bar.show_percentage = false
	exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exp_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	exp_bar.offset_left = EDGE
	exp_bar.offset_right = -EDGE - 96.0
	exp_bar.offset_top = 18
	exp_bar.offset_bottom = 26
	root.add_child(exp_bar)
	# A star at the bar's leading end: where the echoes just gathered show.
	_exp_tip = Control.new()
	_exp_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exp_tip.draw.connect(func(): HubUI.mark(_exp_tip, Vector2.ZERO, EXP_TIP * (1.0 + 0.7 * _tip_glow), get_tip_colour()))
	exp_bar.add_child(_exp_tip)
	level_label = _label(root, &"HudValue")
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	level_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	level_label.offset_right = -EDGE
	level_label.offset_top = 8
	goal = VBoxContainer.new()
	goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal.alignment = BoxContainer.ALIGNMENT_BEGIN
	goal.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	goal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	goal.custom_minimum_size.x = GOAL_WIDTH
	goal.offset_left = -GOAL_WIDTH * 0.5
	goal.offset_right = GOAL_WIDTH * 0.5
	goal.offset_top = 44
	root.add_child(goal)
	goal.draw.connect(HubUI.pool.bind(goal, Rect2()))
	goal_caption = _label(goal, &"HudCaption")
	goal_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info = _label(goal, &"HudFigure")
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_bar = GoalTrack.new()
	goal_bar.custom_minimum_size = Vector2(GOAL_WIDTH, 12)
	goal.add_child(goal_bar)
	var tally := VBoxContainer.new()
	tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tally.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tally.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tally.offset_right = -EDGE
	tally.offset_top = 48
	root.add_child(tally)
	# The echo by the sign the route's gates tell it by.
	echo_row = HBoxContainer.new()
	echo_row.theme_type_variation = &"HudTallyRow"
	echo_row.alignment = BoxContainer.ALIGNMENT_END
	echo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	echo_row.modulate.a = 0.0
	echo_row.draw.connect(HubUI.pool.bind(echo_row, Rect2()))
	tally.add_child(echo_row)
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.custom_minimum_size.x = ECHO_SIGN * 2.0
	mark.draw.connect(func(): RouteSigns.reward(mark, mark.size * 0.5, ECHO_SIGN, AreaData.Reward.ECHO, mark.get_theme_color(&"font_color", &"HudEcho")))
	echo_row.add_child(mark)
	echo_label = _label(echo_row, &"HudEcho")
	trial_label = _label(tally, &"HudSmall")
	trial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _build_bottom(root: Control) -> void:
	vitals = VBoxContainer.new()
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	vitals.grow_vertical = Control.GROW_DIRECTION_BEGIN
	vitals.offset_left = EDGE
	vitals.offset_bottom = -EDGE
	root.add_child(vitals)
	vitals.draw.connect(HubUI.pool.bind(vitals, Rect2()))
	# The figure starts over the channel, past the crest, as the boss's name
	# does over its gauge; the heart on the crest says what it is.
	var row := HBoxContainer.new()
	row.theme_type_variation = &"HudTallyRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.add_child(row)
	var indent := Control.new()
	indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indent.custom_minimum_size.x = HP_CAP_LEFT * HP_ZOOM - row.get_theme_constant(&"separation")
	row.add_child(indent)
	hp_value = _label(row, &"HudValue")
	hp_max = _label(row, &"HudCaption")
	hp_max.size_flags_vertical = Control.SIZE_SHRINK_END
	# The bar over its trail in the frame.
	hp_gauge = FramedGauge.new(HP_FRAME, HP_CAP_LEFT, HP_CAP_RIGHT, HP_CHANNEL_TOP, HP_CHANNEL_BOTTOM, &"HpCurrent", &"HpTrail", HP_ZOOM)
	hp_gauge.custom_minimum_size.x = (HP_CAP_LEFT + HP_CAP_RIGHT) * HP_ZOOM + BAR_WIDTH
	vitals.add_child(hp_gauge)
	hp_trail = hp_gauge.trail
	hp_bar = hp_gauge.bar
	actions = HBoxContainer.new()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.theme_type_variation = &"HudTallyRow"
	actions.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	actions.grow_horizontal = Control.GROW_DIRECTION_BOTH
	actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	actions.offset_bottom = -EDGE + 8.0
	actions.draw.connect(HubUI.pool.bind(actions, Rect2()))
	root.add_child(actions)
	for entry: Array in SLOTS:
		var slot := ActionSlot.new()
		slot.icon = EmblemIcons.texture(entry[1])
		slot.custom_minimum_size.x = SLOT_WIDTH
		actions.add_child(slot)
		slots[entry[0]] = slot
	skill_label = slots[&"skill"].key_label
	slots[&"skill_2"].visible = false
	slots[&"special"].visible = false
	boons = Control.new()
	boons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	boons.draw.connect(func():
		if boons.get_child_count() > 0:
			HubUI.pool(boons))
	root.add_child(boons)
	# In the tree before its hints, so they take their style from the theme.
	guide = KeyGuide.new()
	guide.draw.connect(HubUI.pool.bind(guide, Rect2()))
	root.add_child(guide)
	for entry: Array in CONTROLS:
		guide.add_hint(entry[0], entry[1], entry[2]).theme_type_variation = &"HudHint"
	guide.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	guide.grow_horizontal = Control.GROW_DIRECTION_BOTH
	guide.grow_vertical = Control.GROW_DIRECTION_BEGIN
	guide.offset_bottom = -EDGE - GUIDE_RISE
	guide.offset_top = guide.offset_bottom
	lesson = KeyGuide.new()
	lesson.draw.connect(HubUI.pool.bind(lesson, Rect2()))
	root.add_child(lesson)
	lesson.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	lesson.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lesson.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lesson.offset_bottom = -EDGE - GUIDE_RISE
	lesson.hide()
	trial_keys = _label(root, &"HudCaption")
	trial_keys.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	trial_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trial_keys.grow_horizontal = Control.GROW_DIRECTION_BOTH
	trial_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	trial_keys.offset_bottom = -EDGE - GUIDE_RISE - 40.0
	trial_keys.hide()


func _label(parent: Control, role: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = role
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


# An area may add keys of its own over the controls (trial_keys()).
func watch(combat_area: CombatArea) -> void:
	area = combat_area
	trial_keys.visible = area.has_method(&"trial_keys")
	if trial_keys.visible:
		trial_keys.text = area.trial_keys()


# The control being taught ([id, keys, buttons, words], FirstLessons); empty
# takes it away.
func show_lesson(taught: Array) -> void:
	lesson.clear_hints(0)
	lesson.visible = not taught.is_empty()
	if taught.is_empty():
		return
	guide.modulate.a = 0.0
	var hint := lesson.add_hint(taught[1], taught[2], taught[3])
	hint.theme_type_variation = &"LessonHint"
	hint.set_meta(&"base_style", hint.get_theme_stylebox(&"normal"))
	lesson.refresh()
	# As large as its hint, its foot kept where the guide's stands.
	var extent := lesson.get_combined_minimum_size()
	lesson.offset_left = -extent.x * 0.5
	lesson.offset_right = extent.x * 0.5
	lesson.offset_bottom = -EDGE - GUIDE_RISE
	lesson.offset_top = lesson.offset_bottom - extent.y
	UIMotion.of(lesson).appear(0.0, UIMotion.WINDOW_TIME)


# The banner in the middle; empty hides it.
func show_message(text: String) -> void:
	message.text = text
	banner.visible = not text.is_empty()


func _process(delta: float) -> void:
	if area == null or area.hero == null:
		return
	var health := area.hero.health
	_show_danger(float(health.hp) / maxf(1.0, health.max_hp), delta)
	hp_bar.max_value = health.max_hp
	hp_bar.value = health.hp
	hp_value.text = str(health.hp)
	hp_max.text = "/ %d" % health.max_hp
	UIMotion.of(hp_trail).update_vital(health.hp, health.max_hp, hp_value)
	var boss: Foe = area.get(&"boss_foe")
	# A boss's health comes up when it is named, in its entrance.
	var named: Variant = area.get(&"boss_named")
	var boss_in: bool = boss != null and is_instance_valid(boss) and not boss.dying and (named == null or bool(named))
	_show_goal(boss_in)
	_show_echo(delta)
	_show_actions()
	_show_special(delta)
	_time_guide(delta)
	pointers.queue_redraw()
	var run: RunState = area.get(&"run")
	exp_bar.visible = run != null
	level_label.visible = run != null
	if run != null:
		# Echoes gathered run into the bar rather than jump there, and it
		# glints as they do; a level gained empties it and makes its number leap.
		var needed := maxi(1, run.progression.required_exp())
		var held: int = run.progression.exp
		var level: int = run.progression.level
		if _level_seen >= 0 and level != _level_seen:
			exp_bar.value = 0.0
			UIMotion.of(level_label).flash(LEVEL_FLASH, LEVEL_FLASH_TIME)
			UIMotion.of(exp_bar).flash(LEVEL_FLASH, LEVEL_FLASH_TIME)
		elif _exp_seen >= 0 and held > _exp_seen:
			UIMotion.of(exp_bar).flash(EXP_FLASH, EXP_FLASH_TIME)
		elif _exp_seen < 0:
			exp_bar.value = held
		_exp_seen = held
		_level_seen = level
		exp_bar.max_value = needed
		exp_bar.value = move_toward(exp_bar.value, held, maxf(needed * EXP_RUN * delta, absf(held - exp_bar.value) * EXP_EASE * delta))
		# The star rides the bar's end and flares as echoes come in; near a
		# level the whole bar breathes brighter.
		if held > _tip_seen:
			_tip_glow = 1.0
		_tip_seen = held
		_tip_glow = move_toward(_tip_glow, 0.0, delta * 3.2)
		var share := clampf(float(exp_bar.value) / needed, 0.0, 1.0)
		_exp_tip.position = Vector2(exp_bar.size.x * share, exp_bar.size.y * 0.5)
		_exp_tip.visible = share > 0.004
		_exp_tip.queue_redraw()
		_near_time += delta
		var near := smoothstep(EXP_NEAR, 1.0, share)
		var breath := 1.0 + near * (0.18 + 0.14 * sin(_near_time * 7.0))
		exp_bar.self_modulate = Color(breath, breath, breath)
		level_label.text = "Lv %d" % level
		_show_boons(run.build)
	if boss_in:
		if boss_gauge.bar == null or not boss_gauge.visible or boss_gauge.bar.value != boss.health.hp:
			boss_gauge.present(tr(boss.data.display_name), boss.health.hp, boss.health.max_hp)
	elif boss_gauge.visible:
		boss_gauge.present("", 0, 0)


# The boons taken, as emblems; rebuilt only when one is added. The first row
# is the lowest and later ones go over it, so the corner is always filled.
func _show_boons(build: BuildState) -> void:
	var owned := build.owned()
	if owned.size() == boons.get_child_count():
		return
	for child in boons.get_children():
		boons.remove_child(child)
		child.queue_free()
	var step := BOON_SIZE + BOON_GAP
	boons.offset_right = -EDGE
	boons.offset_bottom = -EDGE
	boons.offset_left = -EDGE - mini(owned.size(), BOON_COLUMNS) * step + BOON_GAP
	boons.offset_top = -EDGE - ceilf(float(owned.size()) / BOON_COLUMNS) * step + BOON_GAP
	for index in owned.size():
		var boon := owned[index]
		var icon := TextureRect.new()
		icon.texture = EmblemIcons.texture(boon.emblem)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.self_modulate = BOON_TINT
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boons.add_child(icon)
		icon.size = Vector2.ONE * BOON_SIZE
		icon.position = Vector2((index % BOON_COLUMNS) * step, boons.size.y - (index / BOON_COLUMNS) * step - BOON_SIZE)


# The keys' hint in its time.
func _time_guide(delta: float) -> void:
	if get_tree().paused:
		return
	_guide_shown += delta
	var wanted := 0.0 if lesson.visible else 1.0 - smoothstep(GUIDE_TIME, GUIDE_TIME + GUIDE_FADE, _guide_shown)
	# (Not while a staged scene has the HUD put away or is bringing it back.)
	if _cinematic or (_cinema != null and _cinema.is_running()):
		return
	guide.modulate.a = move_toward(guide.modulate.a, wanted, delta / GUIDE_FADE)


func get_tip_colour() -> Color:
	return Color(1.0, 1.0, 1.0, 0.6 + 0.4 * _tip_glow)


# The fight's HUD put away for a staged scene (a boss's entrance) and
# brought back after it, over `time` seconds: everything but the boss's
# health and the banner, which belong to the scene.
func set_cinematic(on: bool, time: float) -> void:
	if _cinema != null:
		_cinema.kill()
	_cinema = null
	_cinematic = on
	var shown := 0.0 if on else 1.0
	var parts: Array[Control] = []
	for part in _root.get_children():
		if part is Control and part != boss_gauge and part != banner:
			parts.append(part)
	if time <= 0.0:
		for part in parts:
			part.modulate.a = shown
		return
	_cinema = create_tween().set_parallel().set_ignore_time_scale(true)
	for part in parts:
		_cinema.tween_property(part, "modulate:a", shown, time)


# The foes worth pointing at when out of view: the boss, the elites, and an
# arena's crowd once only a few of its wave are left.
func pointer_targets() -> Array[Foe]:
	var targets: Array[Foe] = []
	var waves: WaveRunner = area.get(&"waves")
	var few := waves != null and waves.wave >= 0 and not waves.done() and waves.remaining() <= POINTER_FEW
	for foe in area.foes:
		if not foe.dying and (foe.data.boss or foe.data.elite or few):
			targets.append(foe)
	return targets


# Where on the screen the arrow toward a point of the world stands: on the
# frame kept clear, along the line from the screen's middle; INF while the
# point is in view.
func pointer_spot(world_at: Vector2) -> Vector2:
	var view := area.view_rect()
	if view.has_point(world_at):
		return Vector2.INF
	var screen := pointers.size
	var at := (world_at - view.position) / view.size * screen
	var middle := screen * 0.5
	var toward := (at - middle).normalized()
	var frame := Rect2(POINTER_INSET.x, POINTER_TOP, screen.x - POINTER_INSET.x * 2.0, screen.y - POINTER_TOP - POINTER_BOTTOM)
	var reach := INF
	if not is_zero_approx(toward.x):
		reach = minf(reach, ((frame.end.x if toward.x > 0.0 else frame.position.x) - middle.x) / toward.x)
	if not is_zero_approx(toward.y):
		reach = minf(reach, ((frame.end.y if toward.y > 0.0 else frame.position.y) - middle.y) / toward.y)
	return middle + toward * reach


func _draw_pointers() -> void:
	if area == null or area.hero == null or not area.hero.health.alive():
		return
	var threat := pointers.get_theme_color(&"font_color", &"HpCaption")
	var plain := pointers.get_theme_color(&"font_color", &"BossGaugeValue")
	var rim := pointers.get_theme_color(&"font_outline_color", &"HudValue")
	var middle := pointers.size * 0.5
	for foe in pointer_targets():
		var spot := pointer_spot(foe.global_position)
		if spot == Vector2.INF:
			continue
		var toward := (spot - middle).normalized()
		var across := toward.orthogonal()
		var size := POINTER_SIZE * (1.5 if foe.data.boss else (1.2 if foe.data.elite else 1.0))
		# An arrowhead notched at the back: a plain triangle this small reads
		# as pointing any of three ways.
		var arrow := PackedVector2Array([spot + toward * size, spot - toward * size * 0.9 + across * size * 0.75, spot - toward * size * 0.3, spot - toward * size * 0.9 - across * size * 0.75])
		pointers.draw_colored_polygon(arrow, threat if foe.data.boss or foe.data.elite else plain)
		pointers.draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), rim, 1.5, true)


func _show_danger(share: float, delta: float) -> void:
	danger.visible = share > 0.0 and share <= DANGER_SHARE
	if not danger.visible:
		_danger_time = 0.0
		hp_gauge.modulate = Color.WHITE
		hp_value.self_modulate = Color.WHITE
		return
	var depth := 1.0 - share / DANGER_SHARE
	_danger_time += delta * lerpf(DANGER_RATE.x, DANGER_RATE.y, depth)
	var pulse := 0.5 + 0.5 * sin(_danger_time * TAU)
	danger.modulate.a = lerpf(0.45, 1.0, depth) * lerpf(0.55, 1.0, pulse)
	var glow := 1.0 + DANGER_GLOW * pulse
	hp_gauge.modulate = Color(glow, glow, glow)
	# Red at rest and white at the top of the pulse: a beat of light, not of
	# hue alone, and never darker than the floor lets it be read.
	hp_value.self_modulate = hp_value.get_theme_color(&"font_color", &"HpCaption").lerp(Color.WHITE, 0.4 + 0.6 * pulse)


# The area's goal and how far it has come, until the boss's gauge takes over.
func _show_goal(boss_in: bool) -> void:
	var data: AreaData = area.get(&"data")
	var parts: PackedStringArray = area.objective_parts() if area.has_method(&"objective_parts") else PackedStringArray(["", ""])
	info.text = parts[1]
	goal_caption.text = parts[0]
	goal_caption.visible = not parts[0].is_empty()
	goal.visible = data != null and not info.text.is_empty() and not boss_in
	if not goal.visible:
		return
	var progress := _goal_progress(data)
	goal_bar.visible = progress >= 0.0
	goal_bar.value = progress * 100.0


# How far the goal has come, 0 to 1; -1 when it has no measure.
func _goal_progress(data: AreaData) -> float:
	if data.boss != null:
		return -1.0
	var waves: WaveRunner = area.get(&"waves")
	if waves != null:
		return waves.progress()
	if data.kill_target > 0:
		return clampf(float(area.kills) / data.kill_target, 0.0, 1.0)
	if data.survive_time > 0.0:
		return clampf(float(area.get(&"elapsed")) / data.survive_time, 0.0, 1.0)
	return -1.0


# The run's echo for a moment after some came in; a trial area's counters
# under it.
func _show_echo(delta: float) -> void:
	var run: RunState = area.get(&"run")
	if run != null:
		if _echo_seen >= 0 and run.echo > _echo_seen:
			_echo_left = ECHO_TIME
			UIMotion.of(echo_label).pulse(1.12)
		_echo_seen = run.echo
		echo_label.text = UIFormat.amount(run.echo)
	_echo_left = maxf(0.0, _echo_left - delta)
	echo_row.modulate.a = move_toward(echo_row.modulate.a, 1.0 if _echo_left > 0.0 else 0.0, delta / ECHO_FADE)
	trial_label.visible = area.has_method(&"trial_keys")
	if trial_label.visible:
		var director: EnemyDirector = area.get(&"director")
		var line := tr("敵 %d　%d FPS") % [area.foes.size(), Engine.get_frames_per_second()]
		if director != null:
			var sending := tr("固定 %d体") % director.fixed_alive if director.fixed_alive > 0 else tr("時間で増加（目標 %d体）") % director.target_alive()
			line = "%d:%02d　%s\n%s" % [floori(director.elapsed / 60.0), floori(director.elapsed) % 60, line, sending]
		trial_label.text = line


# Attack, dash and skill: what is ready, what is coming back, the charge.
func _show_actions() -> void:
	var hero := area.hero
	var motor := hero.motor
	var pad := hero.using_pad()
	for entry: Array in SLOTS:
		slots[entry[0]].key_label.text = tr(entry[3] if pad else entry[2])
	# The attack's slot shows the weapon held.
	var weapon := EmblemIcons.texture(motor.moveset.emblem)
	if weapon != null and slots[&"strike"].icon != weapon:
		slots[&"strike"].icon = weapon
	slots[&"strike"].show_state(1.0, motor.charge_progress() if motor.charging() else 0.0)
	slots[&"dash"].show_state(1.0 if motor.dash_charges > 0 else motor.dash_recharge(), 0.0, motor.dash_charges, motor.tuning.dash_charges if motor.tuning.dash_charges > 1 else 0)
	# Each skill slot shows the skill set in it, or nothing when it is empty.
	for index in SKILL_SLOTS.size():
		var skill: ActionSlot = slots[SKILL_SLOTS[index]]
		skill.visible = motor.skill_attacks[index] != null
		if not skill.visible:
			continue
		var emblem := EmblemIcons.texture(motor.skill_emblems[index]) if not motor.skill_emblems[index].is_empty() else null
		if emblem != null and skill.icon != emblem:
			skill.icon = emblem
			skill.queue_redraw()
		var cooldown := motor.skill_cooldowns[index]
		var left := motor.skill_cooldowns_left[index]
		skill.show_state(1.0 if cooldown <= 0.0 else 1.0 - left / cooldown)
		skill.note_label.text = "%d" % ceili(left) if left > 0.0 else ""


# The special move: its emblem, its gauge as a ring, a pulse and a chime
# the moment it is full.
func _show_special(delta: float) -> void:
	var hero := area.hero
	var slot: ActionSlot = slots[&"special"]
	slot.visible = hero.special != null
	if not slot.visible:
		return
	var emblem := EmblemIcons.texture(hero.special.emblem)
	if emblem != null and slot.icon != emblem:
		slot.icon = emblem
	slot.pivot_offset = Vector2(slot.size.x * 0.5, ActionSlot.SIZE * 0.5)
	var full := hero.special_ready()
	slot.show_gauge(1.0 if full else hero.special_share())
	if full and not _special_full:
		_special_time = 0.0
		GameAudio.play(self, &"charge", -16.0)
	_special_full = full
	if full:
		_special_time += delta
		slot.scale = Vector2.ONE * (1.0 + SPECIAL_SWELL * (0.5 + 0.5 * sin(_special_time * TAU * SPECIAL_PULSE)))
	else:
		slot.scale = Vector2.ONE
