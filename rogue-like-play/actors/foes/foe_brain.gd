class_name FoeBrain
extends RefCounted

# What a foe means to do: chase the hero, and when its cooldown is over,
# start one of its attacks (Foe.attack_list) that fits the distance, picked
# at random among those that do, with a rotation for enraged bosses.
# Avoid the last attack while another fits. The foe runs the attack itself
# (Foe.begin_attack) and reports its end.

const FIRST_ATTACK_DELAY := Vector2(0.4, 1.2)

var cooldown := 0.0
# The attack it started last (null: none yet).
var last: AttackData
# In rage, give each move a turn at a suitable range. Oldest first.
var _used: Array[AttackData] = []


func reset(foe: Foe) -> void:
	# A pack that arrives together does not strike together.
	cooldown = foe.rng.randf_range(FIRST_ATTACK_DELAY.x, FIRST_ATTACK_DELAY.y)
	last = null
	_used.clear()


# The velocity it wants to walk at, after `elapsed` seconds since it last
# thought.
func step(foe: Foe, elapsed: float) -> Vector2:
	cooldown = maxf(0.0, cooldown - elapsed)
	if recovering(foe):
		return Vector2.ZERO
	var offset := foe.target.global_position - foe.global_position
	var distance := offset.length()
	if cooldown <= 0.0 and not (foe.data.attacks.is_empty() and foe.phase == 1):
		var fitting: Array[AttackData] = []
		for attack in foe.attack_list():
			if distance >= attack.use_from and distance <= attack.use_until:
				fitting.append(attack)
		if fitting.size() > 1:
			fitting.erase(last)
		if not fitting.is_empty():
			if foe.data.boss and foe.phase == 2:
				last = _rage_move(foe, fitting)
				_used.erase(last)
				_used.append(last)
			else:
				last = fitting[foe.rng.randi_range(0, fitting.size() - 1)]
			foe.begin_attack(last, offset)
			return Vector2.ZERO
	if distance < 1.0:
		return Vector2.ZERO
	return offset / distance * foe.speed


func _rage_move(foe: Foe, fitting: Array[AttackData]) -> AttackData:
	# A distant hero can delay the signature without losing it.
	for move in foe.data.phase_two_attacks:
		if move in fitting and move not in _used:
			return move
	var fresh: Array[AttackData] = []
	for move in fitting:
		if move not in _used:
			fresh.append(move)
	if not fresh.is_empty():
		return fresh[foe.rng.randi_range(0, fresh.size() - 1)]
	for move in _used:
		if move in fitting:
			return move
	return fitting[0]


# The existing cooldown after a signature is a safe opening for a melee
# counter. Other cooldowns still let the boss pursue and hurt by touch.
func recovering(foe: Foe) -> bool:
	return cooldown > 0.0 and foe.data.boss and foe.phase == 2 and last in foe.data.phase_two_attacks


func attack_finished(foe: Foe) -> void:
	cooldown = foe.data.phase_two_cooldown if foe.phase == 2 else foe.data.attack_cooldown
