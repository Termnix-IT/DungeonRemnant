class_name BuildState
extends RefCounted

# The run's build: the boons taken and their ranks. It offers the next
# choice, adds up the stats, shapes each swing as it starts (AttackBoon and
# attack_speed), and, bound to a CombatArea, answers its events with the
# TriggerBoons. A stat can also be raised for a while (boost). A new run
# starts a new BuildState, so nothing carries over.

signal changed

# Triggered blows in one physics frame, at most: a chain that kills shocked
# foes can set off more chains, and this keeps a crowd from looping forever.
const MAX_FIRES_PER_FRAME := 24
# How long after a skill is used a blow landing counts as that skill's
# (TriggerBoon.On.SKILL_HIT): long enough for its wave to reach a foe.
const SKILL_HIT_TIME := 1.0
const OFFER_COUNT := 3
const PAIR_CHANCE := 0.45
const GROWTH_CHANCE := 0.4
# Count ranks already held, including area rewards and repeated picks.
const SUPPORT_RANKS := [5, 9, 13]
const ELEMENTS := [&"thunder_blade", &"hellfire"]
const HEALING := [&"life_feast", &"healing_form"]

var pool: Array[BoonData] = []
# Boon id -> rank.
var ranks: Dictionary = {}
# Both halves point to the card which supplies the wave.
var _waves: Dictionary[StringName, BoonData] = {}
var area: CombatArea
var hero: Hero
# TriggerBoon -> seconds until it may fire again.
var _resting: Dictionary = {}
# [stat, amount, seconds left] raised for a while.
var _boosts: Array = []
# Stats the run starts with (the lasting upgrades'), under the boons'.
var base_stats: Dictionary = {}
# How many swings the combo of the weapon held has (its last is the closing
# swing the AttackBoon.LAST boons shape); the sword's until a hero says.
var combo_length := 3
var _fire_frame := -1
# Seconds left in which a blow landing answers the skill last used.
var _skill_left := 0.0
var _fired := 0


func _init(boons: Array[BoonData] = []) -> void:
	pool = boons
	for boon in pool:
		if not boon.evolves_with.is_empty() and find(boon.evolves_with) != null:
			_waves[boon.id] = boon
			_waves[boon.evolves_with] = boon


func partner(id: StringName) -> StringName:
	if not _waves.has(id):
		return &""
	var wave := _waves[id]
	return wave.evolves_with if wave.id == id else wave.id


func evolution(id: StringName) -> String:
	return _waves[id].evolution_text if _waves.has(id) else ""


func rank(id: StringName) -> int:
	return int(ranks.get(id, 0))


func owned() -> Array[BoonData]:
	var held: Array[BoonData] = []
	for boon in pool:
		if rank(boon.id) > 0:
			held.append(boon)
	return held


func can_take(boon: BoonData) -> bool:
	if boon == null or rank(boon.id) >= boon.max_level:
		return false
	if boon.requires.is_empty():
		return true
	return boon.requires.any(func(id: StringName): return rank(id) > 0)


func find(id: StringName) -> BoonData:
	for boon in pool:
		if boon.id == id:
			return boon
	return null


# Whether any boon could still be offered (offer would not come back empty).
func can_offer() -> bool:
	return pool.any(func(boon: BoonData): return can_take(boon) and boon.weight > 0.0)


# Price a trade against the build that will remain if the player accepts.
func without(id: StringName) -> BuildState:
	var preview := BuildState.new(pool)
	preview.ranks = ranks.duplicate()
	preview.ranks.erase(id)
	return preview


# The first hand contains a path to an evolution. Later hands may complete
# one, or develop a held power. Keep a slot for an unrelated new direction.
# Rerolls exhaust unseen cards first. Trade exclusions are never relaxed.
func offer(rng: RandomNumberGenerator, count: int = OFFER_COUNT, excluded: Array[StringName] = [], previous: Array[BoonData] = [], blessed: bool = false) -> Array[BoonData]:
	var candidates: Array[BoonData] = []
	var repeats: Array[BoonData] = []
	var links: Array[BoonData] = []
	var unlocked: Array[BoonData] = []
	var growth: Array[BoonData] = []
	var fresh: Array[BoonData] = []
	for boon in pool:
		if not can_take(boon) or boon.weight <= 0.0 or excluded.has(boon.id):
			continue
		if boon in previous:
			repeats.append(boon)
			continue
		candidates.append(boon)
		if rank(boon.id) > 0:
			# Leave a lone starter in the ordinary pool. Favouring it
			# immediately crowds out the next building block.
			if blessed or ranks.size() >= 2:
				growth.append(boon)
		elif _waves.has(boon.id) and (ranks.is_empty() or rank(partner(boon.id)) > 0):
			links.append(boon)
		elif not boon.requires.is_empty():
			growth.append(boon)
			unlocked.append(boon)
		else:
			fresh.append(boon)
	var picked: Array[BoonData] = []
	# An elite earns one guaranteed slot, even with only one choice.
	# Unseen cards still come first on a redraw.
	if count >= 2 or (blessed and count == 1):
		if not links.is_empty() and (blessed or ranks.is_empty() or rng.randf() < PAIR_CHANCE):
			picked.append(_weighted(rng, links))
		elif blessed and not unlocked.is_empty():
			picked.append(_weighted(rng, unlocked))
		elif not growth.is_empty() and (blessed or rng.randf() < GROWTH_CHANCE):
			picked.append(_weighted(rng, growth))
		if picked.size() < count and not fresh.is_empty():
			picked.append(_weighted(rng, fresh))
		for boon in picked:
			candidates.erase(boon)
	# Use only a spare slot. Keep the pivot, elite and trade rules intact.
	if count >= 3 and not blessed and excluded.is_empty():
		var support := _support_options(candidates, picked, links)
		if not support.is_empty():
			var card := _weighted(rng, support)
			picked.append(card)
			candidates.erase(card)
	while picked.size() < count:
		var remaining := candidates if not candidates.is_empty() else repeats
		if remaining.is_empty():
			break
		var next := _weighted(rng, remaining)
		picked.append(next)
		remaining.erase(next)
	# Keep positions unpredictable, including for keyboard shortcuts.
	for i in range(picked.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := picked[i]
		picked[i] = picked[j]
		picked[j] = swap
	return picked


func _support_options(candidates: Array[BoonData], picked: Array[BoonData], links: Array[BoonData]) -> Array[BoonData]:
	var held := 0
	for value: int in ranks.values():
		held += value
	if held not in SUPPORT_RANKS:
		return []
	# Two completed pairs already offer distinct attacks. Leave the remaining
	# choices free for rank-ups and other effects.
	var pairs := 0
	for id: StringName in _waves:
		var wave := _waves[id]
		if wave.id == id and rank(id) > 0 and rank(wave.evolves_with) > 0:
			pairs += 1
			if pairs >= 2:
				return []
	# Once attacks carry an element, give a build with no sustain a
	# single opportunity to recover before investing in another pair.
	var priority := ELEMENTS
	if ELEMENTS.any(func(id: StringName): return rank(id) > 0):
		priority = HEALING if held == 9 else []
	if not priority.is_empty() and not priority.any(func(id: StringName): return rank(id) > 0):
		var matches := func(boon: BoonData): return boon.id in priority
		if not picked.any(matches):
			var sources := candidates.filter(matches)
			if not sources.is_empty():
				return sources
	if picked.any(_new_piece):
		return []
	return links if not links.is_empty() else candidates.filter(_new_piece)


func _new_piece(boon: BoonData) -> bool:
	return _waves.has(boon.id) and rank(boon.id) == 0


func _weighted(rng: RandomNumberGenerator, options: Array[BoonData]) -> BoonData:
	var total := 0.0
	for boon in options:
		total += boon.weight
	var roll := rng.randf() * total
	for boon in options:
		roll -= boon.weight
		if roll <= 0.0:
			return boon
	return options.back()


func take(boon: BoonData) -> bool:
	if not can_take(boon):
		return false
	ranks[boon.id] = rank(boon.id) + 1
	changed.emit()
	return true


# A boon given up with all its ranks (the shelf of memories); returns the
# rank it had, 0 if it was not held.
func give_up(id: StringName) -> int:
	var had := rank(id)
	if had > 0:
		ranks.erase(id)
		changed.emit()
	return had


# A boon given back at the rank it had (a trade that found nothing to offer).
func restore(id: StringName, at_rank: int) -> void:
	if at_rank > 0:
		ranks[id] = at_rank
		changed.emit()


func stat(name: StringName) -> float:
	var total := float(base_stats.get(name, 0.0))
	for boost: Array in _boosts:
		if boost[0] == name:
			total += boost[1]
	for boon in owned():
		for effect in boon.effects:
			total += effect.stat(name, rank(boon.id))
	return total


# A swing as the build makes it: the AttackBoons that watch for its kind
# (combo, charged, skill) change a copy of it, and attack_speed shortens a
# combo or charged swing's times. The data itself is never changed.
func shape(attack: AttackData, kind: StringName, combo_index: int = -1, since_dash: float = INF) -> AttackData:
	var shaped: AttackData = attack.duplicate()
	shaped.inflicts = attack.inflicts.duplicate()
	var closing := kind == &"combo" and combo_index == combo_length - 1
	for boon in owned():
		for effect in boon.effects:
			if effect is AttackBoon and effect.applies(kind, combo_index, since_dash, closing):
				var evolved := not boon.evolves_with.is_empty() and rank(boon.evolves_with) > 0
				effect.change(shaped, rank(boon.id), boon.extra_angles if evolved else PackedFloat32Array())
	# Resolve elements after all cards, independent of their pool order.
	if shaped.projectile != null and not shaped.inflicts.is_empty():
		if shaped.projectile == attack.projectile:
			shaped.projectile = shaped.projectile.duplicate()
		_inherit_status(shaped.projectile, shaped.inflicts)
		for shot in shaped.extra_projectiles:
			_inherit_status(shot, shaped.inflicts)
	var speed := stat(&"attack_speed")
	if kind != &"skill" and speed > 0.0:
		var quicken := 1.0 / (1.0 + speed)
		shaped.windup *= quicken
		shaped.active *= quicken
		shaped.recovery *= quicken
		shaped.combo_after *= quicken
		shaped.dash_after *= quicken
	return shaped


func _inherit_status(shot: ProjectileData, statuses: Array[StringName]) -> void:
	shot.inflicts = shot.inflicts.duplicate()
	for status in statuses:
		if status not in shot.inflicts:
			shot.inflicts.append(status)


# Listens to the area's events with the triggers, on behalf of its hero.
func bind(combat_area: CombatArea, owner_hero: Hero) -> void:
	area = combat_area
	hero = owner_hero
	var events := area.events
	events.attack_hit.connect(func(foe: Foe, _info: DamageInfo):
		_answer(TriggerBoon.On.HIT, foe)
		if _skill_left > 0.0:
			_skill_left = 0.0
			_answer(TriggerBoon.On.SKILL_HIT, foe))
	events.enemy_killed.connect(func(foe: Foe): _answer(TriggerBoon.On.KILL, foe))
	events.dash_started.connect(func(_direction: Vector2): _answer(TriggerBoon.On.DASH_START, null))
	events.dash_ended.connect(func(_direction: Vector2): _answer(TriggerBoon.On.DASH_END, null))
	events.skill_used.connect(func(_attack: AttackData):
		_skill_left = SKILL_HIT_TIME
		_answer(TriggerBoon.On.SKILL, null))
	events.damage_taken.connect(func(_lost: int): _answer(TriggerBoon.On.HURT, null))


# Raises a stat by `amount` for `seconds` of the fight.
func boost(name: StringName, amount: float, seconds: float) -> void:
	_boosts.append([name, amount, seconds])


func step(delta: float) -> void:
	for boost: Array in _boosts:
		boost[2] -= delta
	_boosts = _boosts.filter(func(boost: Array): return boost[2] > 0.0)
	_skill_left = maxf(0.0, _skill_left - delta)
	for trigger: TriggerBoon in _resting.keys():
		_resting[trigger] -= delta
		if _resting[trigger] <= 0.0:
			_resting.erase(trigger)


func _answer(event: TriggerBoon.On, foe: Foe) -> void:
	if area == null or hero == null:
		return
	for boon in owned():
		for effect in boon.effects:
			if effect is TriggerBoon and effect.on == event:
				_fire(effect, rank(boon.id), foe)


func _fire(trigger: TriggerBoon, level: int, foe: Foe) -> void:
	if _resting.has(trigger):
		return
	if not trigger.needs_status.is_empty() and (foe == null or not foe.has_status(trigger.needs_status)):
		return
	if trigger.chance < 1.0 and randf() >= trigger.chance:
		return
	var frame := Engine.get_physics_frames()
	if frame != _fire_frame:
		_fire_frame = frame
		_fired = 0
	if _fired >= MAX_FIRES_PER_FRAME:
		return
	_fired += 1
	if trigger.cooldown > 0.0:
		_resting[trigger] = trigger.cooldown
	var center := foe.global_position if trigger.at == TriggerBoon.At.TARGET and foe != null else hero.global_position
	var power := hero.power() * trigger.damage(level)
	match trigger.action:
		TriggerBoon.Action.BLAST:
			area.blast(center, trigger.radius, power, trigger.knockback, trigger.inflicts, trigger.effect)
		TriggerBoon.Action.CHAIN:
			area.chain(center, foe, trigger.jump_count(level), trigger.radius, power, trigger.inflicts)
		TriggerBoon.Action.HEAL:
			area.report_heal(hero, hero.health.heal(trigger.heal_amount(level)))
