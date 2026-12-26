extends CanvasLayer

signal selected(id: StringName)
# The cards on offer are to be drawn again (the owner spends a reroll and
# presents the new ones).
signal reroll_requested
# The cards were looked at and left untaken (only a hand shown as one that
# may be declined: an event's, seen before its price is paid).
signal declined

const GameAudio := preload("res://audio/game_audio.gd")
# The cards are dealt before they can be taken, as card games deal a hand:
# the shade falls, then each card rises into its place in turn, dimmed, and
# only once the last has landed are they armed (they brighten, the key
# guide comes up and the first card takes the focus). Until then no click,
# number key or confirm picks one, so the swings mashed when the level came
# cannot take a card unseen; a mouse button still held when they arm must
# be let go first. The fight's own keys and buttons (attack, dash, skills,
# special move) double as the confirm (Space, A) and the reroll (R, Y), so
# they pick nothing and reroll nothing until all of them have rested for
# REST: a dash still being mashed when the cards arm takes no card. The
# number keys, Enter and the directions are free at once. On a gamepad the D-pad or the left stick moves between
# the cards (round from the last to the first) and A takes the focused one;
# with no card focused, a direction focuses one. Three cards, or four with
# the lasting upgrade; with rerolls left, R (Y) asks for the cards to be
# drawn again (a new hand, dealt and armed the same way).
# What the choice is made by stays where the fight shows it, over the shade:
# her health at the bottom left, the boons held at the bottom right. The
# fight's own HUD is put away meanwhile (BattleArea, RunDirector).
# No window holds the hand: as card games lay a hand on the table, the title,
# the cards and their keys float over the darkened field, so the deal and the
# cards themselves are what the eye meets. The cards are painted ones of one
# size (AbilityCard); they come up face down, one after another, and each
# turns over as it lands. One card is chosen at a time, by the pointer as by
# the keys, and it alone is lit gold; under the hand stands what it belongs
# to and what it evolves into, and its partner lights among the boons held.
# At the chosen moment a burst of light goes out from the card taken.
const SHADE_TIME := 0.16
const DEAL_TIME := 0.24
const DEAL_STAGGER := 0.09
const DEAL_RISE := 90.0
# A card begins to turn over this long after it begins to rise, and has
# turned by the time it lands.
const TURN_AFTER := 0.06
# How far the burst from the card taken spreads.
const BURST_GROW := 2.2
# The room of the line under the hand.
const DETAIL_HEIGHT := 44.0
# How dim a card waits before the hand is armed.
const UNARMED_TINT := Color(0.62, 0.62, 0.62, 1.0)
const PICK_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4]
# The fight's actions, and how long (seconds, real time) they must all have
# been let be before one of them counts as a pick or a reroll.
const FIGHT_ACTIONS: Array[StringName] = [&"strike", &"dash", &"skill_1", &"skill_2", &"special"]
const REST := 0.3

# How briskly a hand is dealt, set before it is presented: 0, in full (the
# first hand of an area, a reward, the blessing); 1, briskly (a level's hand
# once the area's first has been seen); 2, at once (the next hand of levels
# gained together, and a hand drawn again): its shade is already down.
# [the shade's fall, the gap between cards, a card's rise], seconds.
const PACES := [[0.16, 0.09, 0.24], [0.12, 0.06, 0.2], [0.0, 0.04, 0.16]]
var pace := 0

var offers: Array[BoonData] = []
var _levels: Array[int] = []
var cards: Array[AbilityCard] = []
# Plays the chosen moment after the dialog has already closed, so the turn
# resumes immediately. It never receives input and replaces itself.
var afterglow: CanvasLayer
# The layer it plays on (below zero: this one's). Over a fight, under its HUD,
# which is back at once and as bright as it was.
var afterglow_layer := -1
var key_guide: KeyGuide
var move_hint: Button
var pick_hint: Button
var reroll_hint: Button
var rerolls := 0
# Whether this hand may be left untaken (Esc, B), and the hint that says so.
var declinable := false
var decline_hint: Button
# Her health and the boons held, where the fight's HUD has them.
var vitals: HeroVitals
var held: HeldBoons
# Under the hand: what the chosen card belongs to and evolves into.
var detail: HBoxContainer
var families_label: Label
var evolution_label: Label
var _build: BuildState
# Whether the hand on offer can be taken yet, and whether the mouse waits for
# a button held through the deal to be let go.
var armed := false
var _mouse_held := false
# Above zero: the fight's actions have not rested yet (resting()).
var _rest_left := 0.0
var _rest_clock := 0
@onready var panel: PanelContainer = $Panel
@onready var shade: ColorRect = $Shade
@onready var buttons: Array[Button] = [$Panel/Margin/Stack/Choices/First, $Panel/Margin/Stack/Choices/Second, $Panel/Margin/Stack/Choices/Third, $Panel/Margin/Stack/Choices/Fourth]


func _ready() -> void:
	hide()
	vitals = HeroVitals.new()
	vitals.theme = panel.theme
	add_child(vitals)
	held = HeldBoons.new()
	held.theme = panel.theme
	add_child(held)
	var line := Control.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = DETAIL_HEIGHT
	$Panel/Margin/Stack.add_child(line)
	detail = HBoxContainer.new()
	detail.theme_type_variation = &"CardDetail"
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(detail)
	families_label = HubUI.label(detail, "", &"MutedLabel")
	evolution_label = HubUI.label(detail, "", &"DescriptionLabel")
	for label: Label in [families_label, evolution_label]:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Key caps under the cards rather than an instruction sentence.
	key_guide = KeyGuide.new()
	key_guide.alignment = BoxContainer.ALIGNMENT_CENTER
	key_guide.custom_minimum_size.y = 40
	$Panel/Margin/Stack.add_child(key_guide)
	move_hint = key_guide.add_hint("← / →", "◀ / ▶", tr("カード"))
	pick_hint = key_guide.add_hint("Enter", "A", tr("選ぶ"))
	reroll_hint = key_guide.add_hint("R", "Y", "", _reroll)
	reroll_hint.hide()
	decline_hint = key_guide.add_hint("Esc", "B", tr("やめる"), _decline)
	decline_hint.hide()
	show_vitals(-1, 0)
	for index in buttons.size():
		var card := AbilityCard.new()
		buttons[index].add_child(card)
		card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cards.append(card)
		buttons[index].pressed.connect(_select.bind(index))
		# The pointer chooses as the keys do: one card is lit at a time.
		buttons[index].mouse_entered.connect(buttons[index].grab_focus)
		buttons[index].focus_mode = Control.FOCUS_ALL
		buttons[index].focus_entered.connect(_hover.bind(index, true))
		buttons[index].focus_exited.connect(_hover.bind(index, false))


# A soft round light, gold at its middle.
static func _glow_texture() -> GradientTexture2D:
	var fall := Gradient.new()
	fall.set_color(0, Color(1.0, 0.8, 0.46, 1.0))
	fall.set_color(1, Color(1.0, 0.8, 0.46, 0.0))
	fall.add_point(0.5, Color(1.0, 0.8, 0.46, 0.34))
	var light := GradientTexture2D.new()
	light.gradient = fall
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(1.0, 0.5)
	return light


# Her health, told from the next hand on (below zero: not told).
func show_vitals(hp: int, max_hp: int) -> void:
	vitals.visible = hp >= 0
	vitals.show_health(maxi(hp, 0), max_hp)
	vitals.gauge.trail.max_value = max_hp
	vitals.gauge.trail.value = maxi(hp, 0)


# What the chosen card belongs to, and what it evolves into: with a partner
# not held yet, by which; with one held, that taking it does it.
func _show_detail(index: int) -> void:
	var boon := offers[index]
	families_label.text = boon.families_text()
	var partner := _build.find(_build.partner(boon.id))
	evolution_label.visible = partner != null
	if partner == null:
		held.mark(&"")
		_place_detail(buttons[index])
		return
	var words := tr(_build.evolution(boon.id))
	var ready := _build.rank(partner.id) > 0
	if ready:
		evolution_label.text = (tr("進化済み：%s") if _levels[index] > 0 else tr("取ると進化：%s")) % words
	else:
		evolution_label.text = tr("%sと組むと進化：%s") % [tr(partner.display_name), words]
	evolution_label.theme_type_variation = &"CardEvolution" if ready else &"DescriptionLabel"
	held.mark(partner.id)
	_place_detail(buttons[index])


# Under the card it tells of, kept inside the hand's width.
func _place_detail(card: Control) -> void:
	detail.size = Vector2.ZERO
	detail.size.y = DETAIL_HEIGHT
	var room := (detail.get_parent() as Control).size.x
	var left := card.position.x + ($Panel/Margin/Stack/Choices as Control).position.x + (card.size.x - detail.size.x) * 0.5
	detail.position = Vector2(clampf(left, 0.0, maxf(0.0, room - detail.size.x)), 0.0)


# A level-up's boons, at the ranks the build holds. `title` replaces the
# level-up title (an area's reward); `rerolls_left` above 0 offers a reroll.
func present_hand(hand: Array[BoonData], run: RunState) -> void:
	var pending := 1 if run.reward_hand else run.progression.pending_choices
	var level := run.progression.level
	var title := tr("報酬　強化を1つ選ぶ") if run.reward_hand else ""
	if run.blessed_hand:
		title = tr("精鋭の加護　強化を1つ選ぶ") if run.reward_hand else tr("Lv %d　精鋭の加護　強化を1つ選ぶ") % (level - pending + 1)
	present_boons(hand, run.build, level, pending, title, run.available_rerolls())
	if run.free_reroll and rerolls > 0:
		reroll_hint.text = tr("無料で引き直す")


func present_boons(candidates: Array[BoonData], build: BuildState, level: int, pending: int, title: String = "", rerolls_left: int = 0, may_decline: bool = false) -> void:
	_build = build
	held.show_build(build)
	held.mark(&"")
	declinable = may_decline
	decline_hint.visible = may_decline
	var levels: Array[int] = []
	for boon in candidates:
		levels.append(build.rank(boon.id))
	rerolls = rerolls_left
	reroll_hint.text = tr("引き直す（残り%d）") % rerolls
	reroll_hint.visible = rerolls > 0
	_open(candidates, levels, level, pending, build)
	if not title.is_empty():
		$Panel/Margin/Stack/Title.text = title


func _open(candidates: Array[BoonData], levels: Array[int], level: int, pending: int, build: BuildState) -> void:
	clear_afterglow()
	offers = candidates.duplicate()
	_levels = levels
	$Panel/Margin/Stack/Title.text = tr("Lv %d　強化を1つ選ぶ") % (level - pending + 1)
	# Always given its line, so the hand stands still when the last is reached.
	$Panel/Margin/Stack/Hint.text = tr("このあと、もう%d回選べます") % (pending - 1) if pending > 1 else " "
	families_label.text = ""
	evolution_label.hide()
	move_hint.visible = offers.size() > 1
	key_guide.refresh()
	for index in buttons.size():
		buttons[index].visible = index < offers.size()
		if index < offers.size():
			var boon := offers[index]
			var partner := build.find(build.partner(boon.id))
			cards[index].setup(boon, _levels[index], index + 1, partner, partner != null and build.rank(partner.id) > 0)
	# Left from the first card goes round to the last, and back.
	for index in offers.size():
		buttons[index].focus_neighbor_left = buttons[posmod(index - 1, offers.size())].get_path()
		buttons[index].focus_neighbor_right = buttons[posmod(index + 1, offers.size())].get_path()
		buttons[index].focus_neighbor_top = buttons[index].get_path()
		buttons[index].focus_neighbor_bottom = buttons[index].get_path()
	# A container grows to fit but never shrinks on its own, so fit the
	# dialog to the cards on offer and keep it centred.
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	show()
	UIMotion.of(panel).reveal(UIMotion.WINDOW_TIME)
	for index in offers.size():
		UIMotion.of(cards[index]).enter(index * UIMotion.STAGGER_TIME)
	_deal()


# How long a hand of `count` takes to be dealt, from opening to armed.
static func arm_time(count: int, at_pace: int = 0) -> float:
	var times: Array = PACES[clampi(at_pace, 0, PACES.size() - 1)]
	return times[0] + times[1] * maxi(0, count - 1) + times[2]


func _deal() -> void:
	armed = false
	_mouse_held = false
	_rest_left = REST
	_rest_clock = Time.get_ticks_msec()
	for button in buttons:
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.release_focus()
	var times: Array = PACES[clampi(pace, 0, PACES.size() - 1)]
	var shade_time: float = times[0]
	var stagger: float = times[1]
	var rise: float = times[2]
	if shade_time > 0.0:
		shade.modulate.a = 0.0
		var fall := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fall.tween_property(shade, "modulate:a", 1.0, shade_time)
	else:
		shade.modulate.a = 1.0
	key_guide.modulate.a = 0.0
	for index in offers.size():
		cards[index].self_modulate = UNARMED_TINT
		UIMotion.of(cards[index]).enter(shade_time + index * stagger, Vector2(0, DEAL_RISE), rise)
		# Face down as it rises, turned over as it lands.
		var card := cards[index]
		card.turn = 0.0
		var turning := card.create_tween()
		turning.tween_interval(shade_time + index * stagger + TURN_AFTER)
		turning.tween_callback(GameAudio.play.bind(self, &"card_deal", -17.0, 1.0 + index * 0.06))
		turning.tween_property(card, "turn", 1.0, rise - TURN_AFTER).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# On the cards' own clock, so a slow frame that holds the deal back holds
	# the arming back with it: no card is ever armed before it is in sight.
	var arming := create_tween()
	arming.tween_interval(arm_time(offers.size(), pace))
	arming.tween_callback(_arm.bind(offers.duplicate()))


# Only the same hand, still open and unanswered, is armed.
func _arm(dealt: Array[BoonData]) -> void:
	if not visible or offers != dealt:
		return
	armed = true
	for index in offers.size():
		cards[index].self_modulate = Color.WHITE
		UIMotion.of(cards[index]).flash(1.3, UIMotion.SELECT_TIME)
		cards[index].turn = 1.0
	create_tween().tween_property(key_guide, "modulate:a", 1.0, UIMotion.SELECT_TIME)
	_mouse_held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not _mouse_held:
		_open_to_mouse()
	if not buttons.is_empty():
		buttons[0].grab_focus()


func _open_to_mouse() -> void:
	for index in buttons.size():
		buttons[index].mouse_filter = Control.MOUSE_FILTER_STOP if index < offers.size() else Control.MOUSE_FILTER_IGNORE


# Whether the fight's actions are still being pressed, or were a moment ago.
func resting() -> bool:
	return _rest_left > 0.0


# The rest runs down in real time while none of the fight's actions is held,
# from the deal on, so a hand left alone while it is dealt is free the
# moment it arms.
func _process(_delta: float) -> void:
	if visible:
		# The number keys are told on the cards, while there are keys.
		for card in cards:
			card.key_label.visible = not key_guide.pad
	if not visible or _rest_left <= 0.0:
		return
	var now := Time.get_ticks_msec()
	var passed := (now - _rest_clock) / 1000.0
	_rest_clock = now
	if FIGHT_ACTIONS.any(func(action: StringName) -> bool: return Input.is_action_pressed(action)):
		_rest_left = REST
	else:
		_rest_left -= passed


func _input(event: InputEvent) -> void:
	# A press of the fight's while they rest is spent: it starts the rest
	# over and reaches no card.
	if visible and _rest_left > 0.0 and event.is_pressed() and not event.is_echo() and FIGHT_ACTIONS.any(func(action: StringName) -> bool: return event.is_action(action)):
		_rest_left = REST
		_rest_clock = Time.get_ticks_msec()
		get_viewport().set_input_as_handled()
		return
	if _mouse_held and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_mouse_held = false
		if visible and armed:
			_open_to_mouse()


func dismiss() -> void:
	for button in buttons:
		button.release_focus()
	UIMotion.of(panel).reset()
	for card in cards:
		UIMotion.of(card).reset()
		card.hovered = false
		card.turn = 1.0
	hide()
	offers.clear()


func _hover(index: int, value: bool) -> void:
	if not visible or index >= offers.size():
		return
	cards[index].hovered = value
	UIMotion.of(cards[index]).lift(value)
	if value:
		_show_detail(index)


func _decline() -> void:
	if visible and armed and declinable:
		dismiss()
		declined.emit()


func _reroll() -> void:
	if visible and armed and rerolls > 0:
		reroll_requested.emit()


func _select(index: int) -> void:
	if not visible or index < 0 or index >= offers.size():
		return
	var id: StringName = offers[index].id
	_play_afterglow(index)
	dismiss()
	selected.emit(id)


func clear_afterglow() -> void:
	if is_instance_valid(afterglow):
		afterglow.queue_free()
	afterglow = null


func _play_afterglow(chosen: int) -> void:
	clear_afterglow()
	if not is_inside_tree():
		return
	afterglow = CanvasLayer.new()
	afterglow.layer = afterglow_layer if afterglow_layer >= 0 else layer
	add_sibling(afterglow)
	var root := Control.new()
	root.theme = panel.theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	afterglow.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = shade.color
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for index in offers.size():
		var source := cards[index]
		var copy := AbilityCard.new()
		root.add_child(copy)
		copy.position = source.global_position
		copy.size = source.size
		copy.modulate = source.modulate
		copy.setup(source.ability, source.level, index + 1, source.partner, source.evolves)
		copy.key_label.visible = source.key_label.visible
		copy.hovered = source.hovered
		if index == chosen:
			UIMotion.of(copy).emphasize()
			# A burst of the hand's light goes out from behind the card taken.
			var burst := TextureRect.new()
			burst.texture = _glow_texture()
			burst.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			burst.stretch_mode = TextureRect.STRETCH_SCALE
			burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var added := CanvasItemMaterial.new()
			added.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			burst.material = added
			burst.size = Vector2.ONE * source.size.y * 1.3
			burst.position = source.global_position + source.size * 0.5 - burst.size * 0.5
			burst.pivot_offset = burst.size * 0.5
			burst.modulate.a = 0.75
			root.add_child(burst)
			root.move_child(burst, copy.get_index())
			var going := burst.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			going.tween_property(burst, "scale", Vector2.ONE * BURST_GROW, UIMotion.MOMENT_TIME)
			going.tween_property(burst, "modulate:a", 0.0, UIMotion.MOMENT_TIME)
		else:
			UIMotion.of(copy).recede()
	UIMotion.of(dim).fade_out(0.0, UIMotion.MOMENT_TIME)
	var ending := UIMotion.of(root).fade_out(UIMotion.MOMENT_RISE_TIME + UIMotion.MOMENT_HOLD_TIME, UIMotion.EXIT_TIME)
	var layer_node := afterglow
	ending.finished.connect(func():
		if is_instance_valid(layer_node):
			layer_node.queue_free())
	GameAudio.play(self, &"confirm", -18.0)
	GameAudio.play(self, &"card_take", -13.0)


func _exit_tree() -> void:
	clear_afterglow()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# Nothing is taken while the hand is dealt; the keys pressed meanwhile are spent.
	if not armed:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	if declinable and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_decline()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = PICK_KEYS.find(event.physical_keycode)
		if index >= 0:
			get_viewport().set_input_as_handled()
			_select(index)
			return
		if event.physical_keycode == KEY_R and rerolls > 0:
			get_viewport().set_input_as_handled()
			_reroll()
			return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y and rerolls > 0:
		get_viewport().set_input_as_handled()
		_reroll()
		return
	# A focused card already moved with the direction; this is the case with
	# none focused (the pointer took it away, or the opening beat has passed
	# without one): the direction picks up from the nearest end.
	for action: StringName in [&"ui_left", &"ui_right"]:
		if event.is_action_pressed(action) and not offers.is_empty() and get_viewport().gui_get_focus_owner() == null:
			get_viewport().set_input_as_handled()
			buttons[0 if action == &"ui_right" else offers.size() - 1].grab_focus()
			return
