class_name StageScenes
extends RefCounted

# The scenes the help, the settings, the status and the upgrades show on a FightStage: each
# a function that fills a fresh StageArea (who stands where, and what is done
# when).
# They are played with the fight's own hero, foes, warnings, effects and
# sounds, so what a player sees here is what the game does.
#
# A scene only tells her what to press and when (as a player would), and
# where the foes stand: what follows (the blows, the falls, the shards) is
# the fight's own doing. The one exception is shards(), about what comes
# after a fall: it fells its three foes itself.

const SENTINEL := preload("res://data/foes/wandering_sentinel.tres")
const RAT := preload("res://data/foes/dashing_rat.tres")
const CHARGER := preload("res://data/foes/raging_charger.tres")

const WARDEN := preload("res://data/foes/stone_gate_warden.tres")

# How much of the ground the status's scenes show across (world px): one
# measure for each kind, so that what reaches further is seen to.
const WEAPON_VIEW := 720.0
const SKILL_VIEW := 780.0
const SPECIAL_VIEW := 1080.0
# When a move shown by itself is let go, and the calm after it (seconds).
const LET_GO := 0.7
const CALM := 1.3
# The power of the blow that left a status shown by itself.
const SHOWN_POWER := 10.0


static func scene(id: StringName) -> Callable:
	match id:
		&"move":
			return move
		&"strike":
			return strike
		&"charge":
			return charge
		&"dash":
			return dash
		&"skill":
			return skill
		&"special":
			return special
		&"shards":
			return shards
		&"shock":
			return shock
		&"burn":
			return burn
		&"elite":
			return elite
		&"shake":
			return shake
		&"bout":
			return bout
	return move


# She runs round a square.
static func move(area: StageArea) -> void:
	area.period = 4.0
	area.enter_hero(area.middle() + Vector2(-80.0, -45.0))
	var ways: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
	var legs: Array[float] = [0.66, 0.4, 0.66, 0.4]
	var clock := 0.5
	for index in ways.size():
		area.at(clock, area.steer.bind(ways[index], ways[index]))
		clock += legs[index]
		area.at(clock, area.steer.bind(Vector2.ZERO, ways[index]))
		clock += 0.18


# Three blows in a row at a sentinel: the combo and its last blow.
static func strike(area: StageArea) -> void:
	area.period = 4.0
	area.enter_hero(area.middle() + Vector2(-40.0, 10.0))
	area.enter_foe(SENTINEL, area.middle() + Vector2(30.0, 10.0))
	area.enter_foe(SENTINEL, area.middle() + Vector2(52.0, -34.0))
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	for blow in 3:
		area.at(0.7 + blow * 0.36, area.press.bind(&"strike", Vector2.RIGHT))
	for blow in 3:
		area.at(2.4 + blow * 0.36, area.press.bind(&"strike", Vector2(1.0, -0.5)))


# The blow held, and let go among foes: rats, which the one blow fells.
static func charge(area: StageArea) -> void:
	area.period = 4.2
	area.enter_hero(area.middle())
	for index in 5:
		area.enter_foe(RAT, area.middle() + Vector2.RIGHT.rotated(index * TAU / 5.0 + 0.4) * 70.0)
	area.at(0.6, func():
		area.steer(Vector2.ZERO, Vector2.RIGHT, true)
		area.press(&"strike", Vector2.RIGHT))
	area.at(1.9, area.steer.bind(Vector2.ZERO, Vector2.RIGHT, false))


# Dash through the slam and turn back for the finisher.
static func dash(area: StageArea) -> void:
	area.period = 3.4
	area.enter_hero(area.middle() + Vector2(-74.0, 8.0))
	var beast := area.enter_foe(CHARGER, area.middle() + Vector2(11.0, 0.0))
	var impact := 0.7 + CHARGER.attacks[0].windup
	area.at(0.7, area.strike_with.bind(beast, CHARGER.attacks[0]))
	area.at(impact - 0.065, func():
		area.steer(Vector2.RIGHT, Vector2.RIGHT)
		area.press(&"dash", Vector2.RIGHT))
	area.at(impact + 0.08, area.steer.bind(Vector2.ZERO, Vector2.LEFT))
	area.at(impact + 0.36, area.press.bind(&"strike", Vector2.LEFT))


# Her two skills, one after the other.
static func skill(area: StageArea) -> void:
	area.period = 5.0
	area.enter_hero(area.middle() + Vector2(-70.0, 0.0))
	for index in 4:
		area.enter_foe(SENTINEL, area.middle() + Vector2(10.0 + (index % 2) * 46.0, -30.0 + (index / 2) * 60.0))
	for index in 3:
		area.enter_foe(RAT, area.middle() + Vector2(150.0, -50.0 + index * 50.0))
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	area.at(0.8, area.press.bind(&"skill", Vector2.RIGHT))
	area.at(2.6, area.press.bind(&"skill_2", Vector2.RIGHT))


# The special move let loose in a crowd.
static func special(area: StageArea) -> void:
	area.period = 4.6
	var she := area.enter_hero(area.middle())
	for index in 9:
		area.enter_foe(SENTINEL if index % 3 > 0 else RAT, area.middle() + Vector2.RIGHT.rotated(index * TAU / 9.0) * (86.0 + 24.0 * (index % 2)))
	area.at(0.3, func(): she.special_charge = she.special.charge)
	area.at(1.2, area.press.bind(&"special", Vector2.RIGHT))


# Foes felled, their shards lying, drawn to her as she comes near, and the
# level they bring.
static func shards(area: StageArea) -> void:
	area.period = 5.2
	area.enter_hero(area.middle() + Vector2(-200.0, 20.0))
	var spots: Array[Vector2] = [Vector2(-10.0, -30.0), Vector2(40.0, 30.0), Vector2(100.0, -10.0)]
	var fallen: Array[Foe] = []
	for spot in spots:
		fallen.append(area.enter_foe(SENTINEL, area.middle() + spot))
	area.at(0.5, func():
		for foe in fallen:
			foe.receive(DamageInfo.make(10000.0, Vector2.RIGHT)))
	area.at(1.5, area.steer.bind(Vector2(1.0, 0.0), Vector2.RIGHT))
	area.at(2.75, area.steer.bind(Vector2.ZERO, Vector2.RIGHT))
	# The last of them in, the level they bring: its light and its sound, as
	# the fight shows a level (the cards it brings are tried in the practice
	# ground).
	area.at(3.3, area.show_level)


# Two foes come for her side by side, one of them shocked: it falls behind.
static func shock(area: StageArea) -> void:
	area.period = 5.0
	area.enter_hero(area.middle() + Vector2(-130.0, 0.0))
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	area.enter_foe(SENTINEL, area.middle() + Vector2(170.0, -45.0), true)
	var slowed := area.enter_foe(SENTINEL, area.middle() + Vector2(170.0, 45.0), true)
	area.at(0.2, slowed.apply_status.bind(Status.SHOCK, SHOWN_POWER))


# Foes set alight, losing health as they burn.
static func burn(area: StageArea) -> void:
	area.period = 4.4
	area.enter_hero(area.middle() + Vector2(-70.0, 0.0))
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	var spots: Array[Vector2] = [Vector2(60.0, -70.0), Vector2(100.0, 0.0), Vector2(60.0, 70.0)]
	for index in spots.size():
		var foe := area.enter_foe(CHARGER if index == 1 else SENTINEL, area.middle() + spots[index])
		area.at(0.4, foe.apply_status.bind(Status.BURN, SHOWN_POWER))


# An elite, struck again and again.
static func elite(area: StageArea) -> void:
	area.period = 5.0
	area.enter_hero(area.middle() + Vector2(-60.0, 0.0))
	area.enter_foe(WARDEN, area.middle() + Vector2(50.0, 0.0))
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	for blow in 9:
		area.at(0.6 + blow * 0.4, area.press.bind(&"strike", Vector2.RIGHT))


# Blows given and taken, one after another: what the shake setting scales.
static func shake(area: StageArea) -> void:
	area.period = 4.6
	area.enter_hero(area.middle() + Vector2(-40.0, 10.0))
	var beast := area.enter_foe(CHARGER, area.middle() + Vector2(56.0, 0.0))
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	area.at(0.5, area.strike_with.bind(beast, CHARGER.attacks[0]))
	area.at(2.2, func():
		area.steer(Vector2.ZERO, Vector2.RIGHT, true)
		area.press(&"strike", Vector2.RIGHT))
	area.at(3.4, area.steer.bind(Vector2.ZERO, Vector2.RIGHT, false))


# A short fight, for what stands over it.
static func bout(area: StageArea) -> void:
	area.period = 5.0
	area.enter_hero(area.middle() + Vector2(-50.0, 0.0))
	for index in 4:
		area.enter_foe(SENTINEL, area.middle() + Vector2(20.0 + (index % 2) * 44.0, -26.0 + (index / 2) * 52.0))
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	for blow in 3:
		area.at(0.6 + blow * 0.36, area.press.bind(&"strike", Vector2.RIGHT))
	area.at(2.2, area.press.bind(&"skill", Vector2.RIGHT))
	area.at(3.2, area.steer.bind(Vector2.RIGHT, Vector2.RIGHT))
	area.at(4.2, area.steer)


# The scene of a thing she can carry (a weapon, a skill or a special move by
# its id; `moveset` is what she holds meanwhile), and the ground it is seen
# across: [scene, world px]. Empty for an id that is none of them.
static func gear(id: StringName, moveset: Moveset) -> Array:
	var held := MetaProgress.find_weapon(id)
	if held != null:
		return [weapon.bind(held), WEAPON_VIEW]
	var what := MetaProgress.find_skill(id)
	if what != null:
		return [one_skill.bind(what, moveset), SKILL_VIEW]
	var move := MetaProgress.find_special(id)
	return [one_special.bind(move, moveset), SPECIAL_VIEW] if move != null else []


# A weapon tried: its combo on the foes before her, then its charged blow on
# those further off.
static func weapon(area: StageArea, moveset: Moveset) -> void:
	var charged := moveset.charged
	area.enter_hero(area.middle() + Vector2(-_run_of(charged) * 0.5, 0.0), moveset)
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	var she := area.hero.position
	for side: float in [-1.0, 1.0]:
		area.enter_foe(SENTINEL, she + Vector2(moveset.combo[0].reach * 0.62, side * 17.0))
	_crowd(area, she, charged, 5)
	var clock := LET_GO
	for swing in moveset.combo:
		area.at(clock, area.press.bind(&"strike", Vector2.RIGHT))
		clock += swing.combo_after + 0.08
	clock += 0.5
	area.at(clock, func():
		area.steer(Vector2.ZERO, Vector2.RIGHT, true)
		area.press(&"strike", Vector2.RIGHT))
	clock += moveset.charge_time + 0.3
	area.at(clock, area.steer.bind(Vector2.ZERO, Vector2.RIGHT, false))
	area.period = clock + charged.duration() + CALM


# A skill used once on as many foes as it is for, the weapon she carries in
# her hands.
static func one_skill(area: StageArea, what: SkillData, moveset: Moveset) -> void:
	_let_go(area, what.attack, moveset, &"skill", 7)
	area.hero.motor.equip_skills([what])


# A special move let loose in a crowd.
static func one_special(area: StageArea, what: SpecialData, moveset: Moveset) -> void:
	_let_go(area, what.attack, moveset, &"special", 14)
	area.hero.equip_special(what)
	area.hero.special_charge = what.charge


static func _let_go(area: StageArea, attack: AttackData, moveset: Moveset, how: StringName, foes: int) -> void:
	area.enter_hero(area.middle() + Vector2(-_run_of(attack) * 0.5, 0.0), moveset)
	area.steer(Vector2.ZERO, Vector2.RIGHT)
	_crowd(area, area.hero.position, attack, foes)
	area.at(LET_GO, area.press.bind(how, Vector2.RIGHT))
	var flight := attack.projectile.distance / attack.projectile.speed if attack.projectile != null else 0.0
	area.period = LET_GO + attack.duration() + flight + CALM


# How far ahead of her an attack goes: nothing for one that strikes all round.
static func _run_of(attack: AttackData) -> float:
	if attack.projectile != null:
		return attack.projectile.distance
	return attack.reach + attack.lunge * 0.5 if attack.shape == AttackData.Shape.LINE else 0.0


# Foes where the attack will find them: down its line, or all round her. Every
# third is a rat, which most moves fell; the sentinels are thrown and stand.
static func _crowd(area: StageArea, she: Vector2, attack: AttackData, count: int) -> void:
	var run := _run_of(attack)
	for index in count:
		var spot := Vector2.RIGHT.rotated(TAU * (index + 0.5) / count) * attack.reach * (0.82 if index % 2 == 0 else 0.56)
		if run > 0.0:
			spot = Vector2(lerpf(0.3, 0.95, float(index) / maxi(1, count - 1)) * run, (index % 3 - 1) * 22.0)
		area.enter_foe(RAT if index % 3 == 1 else SENTINEL, she + spot)
