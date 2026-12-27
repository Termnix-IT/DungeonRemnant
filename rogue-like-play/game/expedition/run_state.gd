class_name RunState
extends RefCounted

# One run of the real-time game, from setting out to its end: the level and
# experience (RunProgression, on the real-time curve), the build of boons,
# the hero's health between areas, the route through the chapter and how
# far along it she is, the echo earned (the base's currency), the foes
# felled and the time fought, the run's own random numbers, and the rules the
# lasting upgrades give it (lasting: MetaProgress.RUN_EFFECTS, with the
# rerolls and the last stand they grant still unspent), and the difficulty
# step it is played at with the constraints that step brings (use_step).
# Nothing in it outlives the run but what its end hands back; the next run
# starts from a new RunState.

const LEVELS := preload("res://data/progression/action_levels.tres")
# The curses a cursed stone lays on her: [name, what it does]. Each one taken
# also raises the run's echo rewards by CURSE_ECHO of themselves.
const CURSES := {
	&"frailty": ["脆さ", "受けるダメージが2増える"],
	&"sluggish": ["鈍足", "移動速度が12%落ちる"],
	&"thirst": ["渇き", "あらゆる回復が半分になる"],
}
const CURSE_ECHO := 0.5
# The share of an area's echo that clearing it always gives (clear_echo).
const CLEAR_ECHO_SHARE := 0.3
# Before the first clear, a defeat can return up to a third of its pay.
const FALL_ECHO_SHARE := 1.0 / 3.0
# The further share a three-way trial on the last layer gives (trial_echo).
const LAST_TRIAL_SHARE := 0.5
const FRAILTY := 2
# Thirst: every healing reaches her at this share (mending()).
const THIRST := 0.5
const SLUGGISH := 0.88
const HERO := preload("res://data/hero/mio.tres")
const BOONS: Array[BoonData] = [
	preload("res://data/boons/thunder_blade.tres"),
	preload("res://data/boons/chain_lightning.tres"),
	preload("res://data/boons/whirlwind.tres"),
	preload("res://data/boons/afterimage.tres"),
	preload("res://data/boons/shockwave.tres"),
	preload("res://data/boons/great_charge.tres"),
	preload("res://data/boons/hellfire.tres"),
	preload("res://data/boons/blade_speed.tres"),
	preload("res://data/boons/brute_force.tres"),
	preload("res://data/boons/follow_up.tres"),
	preload("res://data/boons/long_reach.tres"),
	preload("res://data/boons/rending_charge.tres"),
	preload("res://data/boons/life_feast.tres"),
	preload("res://data/boons/riposte.tres"),
	preload("res://data/boons/keen_art.tres"),
	preload("res://data/boons/gale_step.tres"),
	preload("res://data/boons/discharge.tres"),
	preload("res://data/boons/thunder_step.tres"),
	preload("res://data/boons/aftershock.tres"),
	preload("res://data/boons/flame_art.tres"),
	preload("res://data/boons/spirit_blade.tres"),
	preload("res://data/boons/crescent_cut.tres"),
	preload("res://data/boons/shatter_crystal.tres"),
	preload("res://data/boons/spreading_flame.tres"),
	preload("res://data/boons/thunder_charge.tres"),
	preload("res://data/boons/wisp_step.tres"),
	preload("res://data/boons/thunder_art.tres"),
	preload("res://data/boons/healing_form.tres"),
	preload("res://data/boons/gale_blade.tres"),
	preload("res://data/boons/thunder_riposte.tres"),
	preload("res://data/boons/echo_edge.tres"),
	preload("res://data/boons/combo_mastery.tres"),
]

var progression := RunProgression.new()
var build := BuildState.new(BOONS)
var rng := RandomNumberGenerator.new()
# Her tuning for the run (the lasting upgrades applied); never the data itself.
var tuning: HeroTuning = HERO.duplicate()
# Foes met in the run, by FoeData.id.
var met: Dictionary = {}
# The player's first run ever: its first area teaches the controls
# (FirstLessons).
var guided := false
# Foes met on runs before this one, by FoeData.id (the base's record as the
# run set out): a boss among them may have its entrance cut short.
var known: Dictionary = {}
# Her health carried from area to area; 0 or less: full.
var hp := 0
var route: RouteMap
var layer := 0
# The waypoints entered so far, one per layer.
var taken: Array = []
var echo := 0
var kills := 0
var time := 0.0
var areas_cleared := 0
# The lasting upgrades' rules (effect -> MetaProgress.bonus); none: a new player.
var lasting: Dictionary = {}
# The skills in her slots (SkillData or null each); empty: the moveset's skill.
var skills: Array = []
var rerolls_left := 0
var last_stands := 0
# The weapon she fights the run with (null: the hero scene's sword).
var moveset: Moveset
# The special move set for the run (null: none), and its gauge, carried from
# area to area.
var special: SpecialData
var special_charge := 0.0
# Curses taken at a cursed stone (CURSES' ids), kept to the run's end.
var curses: Array[StringName] = []
# The difficulty step the run is played at (0: the game as it is), and the
# constraints of the steps up to it, folded into one.
var step := 0
var step_rules: DifficultyStep = DifficultySteps.combined(0)
# Experience owed from exp_rate below a whole point, kept for the next gem.
var _exp_carry := 0.0
var _last_hand: Array[BoonData] = []
# Each first elite pays for one level or area hand. Events and the opening
# blessing have their own offers and never spend these.
var elite_blessings := 0
var blessed_hand := false
var free_reroll := false
var reward_hand := false


func _init(seed_value: int = 0) -> void:
	progression.settings = LEVELS
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()


# Takes the base's lasting rules (MetaProgress.lasting) at the run's start.
func use_lasting(rules: Dictionary) -> void:
	lasting = rules.duplicate()
	rerolls_left = roundi(rule(&"reroll"))
	last_stands = roundi(rule(&"last_stand"))
	# The drill's shorter rest adds to the build's, as a boon's would.
	build.base_stats[&"skill_cooldown"] = rule(&"skill_cooldown")


func rule(effect: StringName) -> float:
	return float(lasting.get(effect, 0.0))


# Plays the run at a difficulty step, once her tuning is set: the steps'
# constraints for the areas and rewards to read, and the curse a step lays
# on her as she sets out.
func use_step(level: int) -> void:
	step = clampi(level, 0, DifficultySteps.MAX)
	step_rules = DifficultySteps.combined(step)
	if step_rules.curse:
		var left := curses_left()
		if not left.is_empty():
			take_curse(left[rng.randi_range(0, left.size() - 1)])


# Experience gained; true when it brought a level-up whose choice waits.
func gain(amount: int) -> bool:
	var before := progression.pending_choices
	var owed := amount * (1.0 + rule(&"exp_rate")) + _exp_carry
	# A hair over, so 1.2 + 0.8 adds up to 2 and not to 1.9999.
	var whole := floori(owed + 0.000001)
	_exp_carry = maxf(0.0, owed - whole)
	progression.gain_exp(whole)
	return progression.pending_choices > before


# How many cards a level-up offers (a difficulty step may take one away).
func offer_count() -> int:
	return maxi(1, BuildState.OFFER_COUNT + roundi(rule(&"offer_count")) + step_rules.offers)


# How many cards a reward, the parting blessing or an event's card offers:
# the usual three, less any a difficulty step takes away.
func card_count() -> int:
	return maxi(1, BuildState.OFFER_COUNT + step_rules.offers)


# A queued blessing belongs to the next nonempty hand until it is settled.
func next_offer(area_reward: bool = false) -> Array[BoonData]:
	var count := card_count() if area_reward else offer_count()
	var offer := build.offer(rng, count, [], [], elite_blessings > 0)
	_last_hand = offer.duplicate()
	reward_hand = area_reward and not offer.is_empty()
	blessed_hand = elite_blessings > 0 and not offer.is_empty()
	free_reroll = blessed_hand
	if blessed_hand:
		elite_blessings -= 1
	if offer.is_empty() and not area_reward:
		progression.pending_choices = 0
	return offer


# Don't show or spend a reroll if every remaining card is already visible.
func available_rerolls() -> int:
	var left := (0 if reward_hand else rerolls_left) + int(free_reroll)
	if left > 0:
		for boon in build.pool:
			if boon not in _last_hand and boon.weight > 0.0 and build.can_take(boon):
				return left
	return 0


func reroll() -> Array[BoonData]:
	if available_rerolls() <= 0:
		return []
	var count := card_count() if reward_hand else offer_count()
	var hand := build.offer(rng, count, [], _last_hand, blessed_hand)
	if free_reroll:
		free_reroll = false
	else:
		rerolls_left -= 1
	_last_hand = hand.duplicate()
	return hand


# An area's echo reward, with the echo_rate held, each curse's share and the
# difficulty step's.
func echo_reward(amount: int) -> int:
	return roundi(amount * (1.0 + rule(&"echo_rate") + CURSE_ECHO * curses.size() + step_rules.echo))


# The echo clearing an area gives whatever its reward is (CLEAR_ECHO_SHARE of
# its echo), so a run that took only boons and heals still brings some home;
# and what an echo reward adds on top, the two making the area's whole echo.
func clear_echo(area: AreaData) -> int:
	return echo_reward(roundi(area.echo * CLEAR_ECHO_SHARE))


# One echo per level reached, only after fighting. Keep any elite pay
# separate so bringing down an elite is always worthwhile.
func fall_echo(area: AreaData, defeated: int) -> int:
	if areas_cleared > 0 or defeated <= 0:
		return 0
	return mini(progression.level, floori(clear_echo(area) * FALL_ECHO_SHARE))


# What a trial that opens three ways gives instead when it stands on the
# last layer, where every way leads to the boss and there is nothing to open.
func trial_echo(area: AreaData, route_layer: int) -> int:
	if route == null or route_layer != route.size() - 2 or area.branches.x < 3:
		return 0
	return echo_reward(roundi(area.echo * LAST_TRIAL_SHARE))


func bonus_echo(area: AreaData) -> int:
	return maxi(0, echo_reward(area.echo) - clear_echo(area))


# Lays a curse on her, if she does not carry it yet: its harm reaches her
# tuning at once (the areas ahead spawn her with it).
func take_curse(id: StringName) -> bool:
	if not CURSES.has(id) or curses.has(id):
		return false
	curses.append(id)
	match id:
		&"frailty":
			tuning.defense -= FRAILTY
		&"sluggish":
			tuning.max_speed *= SLUGGISH
	return true


# Lifts a curse she carries (the spring of cleansing): its harm leaves her
# tuning, and its share of the echo rewards goes with it.
func remove_curse(id: StringName) -> bool:
	if not curses.has(id):
		return false
	curses.erase(id)
	match id:
		&"frailty":
			tuning.defense += FRAILTY
		&"sluggish":
			tuning.max_speed /= SLUGGISH
	return true


# The curses she does not carry yet.
func curses_left() -> Array[StringName]:
	var left: Array[StringName] = []
	for id: StringName in CURSES:
		if not curses.has(id):
			left.append(id)
	return left


func curse_names() -> String:
	return tr("・").join(curses.map(func(id: StringName) -> String: return tr(CURSES[id][0])))


# The share of any healing that reaches her: thirst halves it, between the
# areas (heal) and in a fight (her Combatant.mending).
func mending() -> float:
	return THIRST if curses.has(&"thirst") else 1.0


# What her health comes to, healed by a share of `max_hp`, up to it, as much
# of it as reaches her.
func healed(share: float, max_hp: int) -> int:
	return mini(max_hp, (hp if hp > 0 else max_hp) + roundi(max_hp * share * mending()))


# Heals her so, and tells by how much.
func heal(share: float, max_hp: int) -> int:
	var before := hp if hp > 0 else max_hp
	hp = healed(share, max_hp)
	return hp - before


func choose(id: StringName) -> bool:
	if not reward_hand and progression.pending_choices <= 0:
		return false
	var boon := build.find(id)
	if boon not in _last_hand or not build.take(boon):
		return false
	if not reward_hand:
		progression.pending_choices -= 1
	reward_hand = false
	blessed_hand = false
	free_reroll = false
	_last_hand.clear()
	return true
