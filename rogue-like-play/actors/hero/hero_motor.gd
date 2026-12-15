class_name HeroMotor
extends RefCounted

# The hero's body in real time, as rules: walking with weight, the dash and
# its untouchable moment, the combo, the charge and the buffer that keeps a
# press made while busy. It knows nothing of nodes or drawing; Hero feeds it
# a HeroInput every physics frame and moves by motion(), and tests step it
# with any delta they like.
#
# A strike starts a swing at once. Held past the swing's end it becomes a
# charge, counted from the press, let loose as the charged attack when
# released after charge_time; released sooner, nothing more happens. A
# strike pressed during a swing continues the combo from combo_after on; a
# dash cuts a swing short from dash_after on, and a charge at any time. A
# skill comes out when free, or cuts a swing short as a dash does, and then
# rests for its cooldown. There are two skill slots (skill_1, skill_2), each
# with its own attack and rest; the moveset's skill fills the first until
# equip_skills sets them. The special move comes out at any time but a dash
# (including its pending cancel) once Hero says its gauge is full
# (special_ready), cutting whatever she was doing, and she is untouchable
# until it ends. A swing is shaped as it starts by `shaper` (the run's
# build), if set; the special move never is.

signal swing_started(attack: AttackData)
signal skill_used(attack: AttackData)
signal special_used(attack: AttackData)
signal dashed(direction: Vector2)
signal dash_ended(direction: Vector2)
signal charge_ready

enum State { FREE, ATTACK, CHARGE, DASH, DOWN }
enum Press { NONE, STRIKE, SKILL, SPECIAL }
# combo_index for a swing that is not of the combo.
const CHARGED := -1
const SKILL := -2
const SPECIAL := -3

var tuning: HeroTuning
var moveset: Moveset
var state := State.FREE
# Seconds since the current state began (into the swing, for an attack).
var state_time := 0.0
# The walking part of the motion; motion() adds the lunge and any push.
var velocity := Vector2.ZERO
var facing := Vector2.RIGHT
var attack: AttackData
# Counts swings, so a target is hit once per swing (Hero keeps who was hit).
var swing_serial := 0
# The swing of the combo now playing, or CHARGED or SKILL.
var combo_index := -1
var dash_charges := 1
# Seconds since the last dash ended (after-dash boons read it).
var since_dash := INF
# Each skill slot's attack (null: empty), its rest, and the rest left.
var skill_attacks: Array[AttackData] = [null, null]
var skill_cooldowns: Array[float] = [0.0, 0.0]
var skill_cooldowns_left: Array[float] = [0.0, 0.0]
# Each slot's emblem (EmblemIcons key), for the HUD; empty: the moveset's.
var skill_emblems: Array[String] = ["", ""]
# The special move's attack (null: none set), and whether its gauge is full
# (set by Hero every frame).
var special_attack: AttackData
var special_ready := false
# The first slot's rest left.
var skill_cooldown_left: float:
	get:
		return skill_cooldowns_left[0]
	set(value):
		skill_cooldowns_left[0] = value
# (attack, kind, combo index, seconds since a dash) -> the swing to play;
# kind is &"combo", &"charged" or &"skill". Unset, swings play as written.
var shaper: Callable
# The charge's time is moveset.charge_time times this.
var charge_scale := 1.0
# Her walking and dashing speed, and her skills' rest, times these (the build's).
var speed_scale := 1.0
var cooldown_scale := 1.0

# A dash has its own lifetime. A later attack can follow it, never replace it.
var _dash_left := 0.0
var _counter_armed := false
var _buffered := Press.NONE
# The slot a buffered skill press is for.
var _skill_slot := 0
var _buffer_left := 0.0
var _holding := false
var _hold_time := 0.0
var _charge_announced := false
var _combo_grace_left := 0.0
var _recharge_left := 0.0
var _invulnerable_left := 0.0
var _dash_direction := Vector2.ZERO
var _lunge := Vector2.ZERO
var _push := Vector2.ZERO


func _init(hero_tuning: HeroTuning, hero_moveset: Moveset) -> void:
	tuning = hero_tuning
	moveset = hero_moveset
	dash_charges = tuning.dash_charges
	skill_attacks[0] = moveset.skill
	skill_cooldowns[0] = moveset.skill_cooldown


# The skills set in the slots (SkillData or null each), in place of the
# moveset's.
func equip_skills(slots: Array) -> void:
	for index in skill_attacks.size():
		var skill: SkillData = slots[index] if index < slots.size() else null
		skill_attacks[index] = skill.attack if skill != null else null
		skill_cooldowns[index] = skill.cooldown if skill != null else 0.0
		skill_cooldowns_left[index] = 0.0
		skill_emblems[index] = skill.emblem if skill != null else ""


func step(input: HeroInput, delta: float) -> void:
	_push = _push * exp(-tuning.push_decay * delta)
	if _push.length() < 1.0:
		_push = Vector2.ZERO
	_lunge = Vector2.ZERO
	if state == State.DOWN:
		velocity = velocity.move_toward(Vector2.ZERO, tuning.deceleration * delta)
		return
	_tick(delta)
	_read(input, delta)
	match state:
		State.FREE:
			_free(input, delta)
		State.ATTACK:
			_attacking(input, delta)
		State.CHARGE:
			_charging(input, delta)
		State.DASH:
			_dashing(delta)


# Where she goes this frame, in world px per second.
func motion() -> Vector2:
	return velocity + _lunge + _push


func invulnerable() -> bool:
	return _invulnerable_left > 0.0


# Only a blow that actually touches her can offer a counter. Several blows
# on the same dash still give her just one opening.
func try_perfect_dodge() -> bool:
	if state != State.DASH or not invulnerable() or _counter_armed:
		return false
	if state_time > tuning.perfect_window and not is_equal_approx(state_time, tuning.perfect_window):
		return false
	_counter_armed = true
	return true


func counter_ready() -> bool:
	return _counter_armed


func cancel_counter() -> void:
	_counter_armed = false


# Whether the swing now playing can hit this frame.
func hitting() -> bool:
	return state == State.ATTACK and attack != null and attack.hitting(state_time)


# How full the charge is, 0 to 1, while the strike is held.
func charge_progress() -> float:
	if not _holding or charge_time() <= 0.0:
		return 0.0
	return clampf(_hold_time / charge_time(), 0.0, 1.0)


func charge_time() -> float:
	return moveset.charge_time * charge_scale


func charging() -> bool:
	return state == State.CHARGE


# How far the next dash has come back, 0 to 1 (1 with every dash ready).
func dash_recharge() -> float:
	if dash_charges >= tuning.dash_charges or tuning.dash_cooldown <= 0.0:
		return 1.0
	return clampf(1.0 - _recharge_left / tuning.dash_cooldown, 0.0, 1.0)


func push(impulse: Vector2) -> void:
	_push += impulse


func fall() -> void:
	cancel_counter()
	state = State.DOWN
	state_time = 0.0
	_holding = false
	_dash_left = 0.0
	_buffered = Press.NONE


func _tick(delta: float) -> void:
	_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
	for index in skill_cooldowns_left.size():
		skill_cooldowns_left[index] = maxf(0.0, skill_cooldowns_left[index] - delta)
	_combo_grace_left = maxf(0.0, _combo_grace_left - delta)
	# Freeze both buffers through the last dash frame. Give a follow-up
	# one chance on the first free frame before its timer runs again.
	if state != State.DASH and since_dash > 0.0:
		_dash_left = maxf(0.0, _dash_left - delta)
		if _buffered != Press.NONE:
			_buffer_left -= delta
			if _buffer_left <= 0.0:
				_buffered = Press.NONE
	if state != State.DASH:
		since_dash += delta
		if _counter_armed and since_dash > tuning.counter_window and not is_equal_approx(since_dash, tuning.counter_window):
			cancel_counter()
		if dash_charges < tuning.dash_charges:
			_recharge_left -= delta
			if _recharge_left <= 0.0:
				dash_charges += 1
				_recharge_left = tuning.dash_cooldown if dash_charges < tuning.dash_charges else 0.0


func _read(input: HeroInput, delta: float) -> void:
	# Discard an older combo press. A simultaneous press is a new follow-up.
	if input.dash_pressed:
		_dash_left = tuning.input_buffer
		_buffered = Press.NONE
	if input.strike_pressed:
		_press(Press.STRIKE)
		_holding = true
		_hold_time = 0.0
		_charge_announced = false
	elif _holding:
		if input.strike_held:
			_hold_time += delta
		else:
			_holding = false
	if input.skill_pressed:
		_skill_slot = 0
		_press(Press.SKILL)
	if input.skill_2_pressed:
		_skill_slot = 1
		_press(Press.SKILL)
	if input.special_pressed:
		_press(Press.SPECIAL)


func _press(kind: Press) -> void:
	_buffered = kind
	_buffer_left = tuning.input_buffer


func _take(kind: Press) -> bool:
	if _buffered != kind:
		return false
	_buffered = Press.NONE
	_buffer_left = 0.0
	return true


func _dash_ready(input: HeroInput) -> bool:
	return dash_charges > 0 and (input.dash_pressed or _dash_left > 0.0)


func _free(input: HeroInput, delta: float) -> void:
	if _dash_ready(input):
		_start_dash(input, delta)
		return
	if _special_go():
		_start_special(input.aim)
		return
	if _skill_ready():
		_start_skill(input.aim)
		return
	if _take(Press.STRIKE):
		var index := 0
		if counter_ready():
			index = moveset.combo.size() - 1
		elif _combo_grace_left > 0.0 and combo_index >= 0:
			index = (combo_index + 1) % moveset.combo.size()
		_start_swing(moveset.combo[index], index, input.aim)
		return
	_walk(input.move, tuning.max_speed * speed_scale, delta)
	if input.move.length() > 0.1:
		facing = input.move.normalized()


func _attacking(input: HeroInput, delta: float) -> void:
	state_time += delta
	var next := combo_index + 1
	if _dash_ready(input):
		if state_time >= attack.dash_after:
			_start_dash(input, delta)
			return
	elif combo_index != SPECIAL and _special_go():
		_start_special(input.aim)
		return
	elif state_time >= attack.dash_after and _skill_ready():
		_start_skill(input.aim)
		return
	elif _buffered == Press.STRIKE and combo_index >= 0 and next < moveset.combo.size() and state_time >= attack.combo_after:
		_take(Press.STRIKE)
		_start_swing(moveset.combo[next], next, input.aim)
		return
	_walk(input.move, tuning.max_speed * speed_scale * attack.move_scale, delta)
	if attack.hitting(state_time) and attack.active > 0.0:
		_lunge = facing * attack.lunge / attack.active
	if state_time >= attack.duration():
		_combo_grace_left = moveset.combo_grace if combo_index >= 0 else 0.0
		state_time = 0.0
		state = State.CHARGE if _holding and combo_index >= 0 and moveset.charged != null else State.FREE


func _charging(input: HeroInput, delta: float) -> void:
	state_time += delta
	if _dash_ready(input):
		_start_dash(input, delta)
		return
	if _special_go():
		_start_special(input.aim)
		return
	_walk(input.move, tuning.max_speed * speed_scale * tuning.charge_move_scale, delta)
	if input.aim.length() > 0.1:
		facing = input.aim.normalized()
	elif input.move.length() > 0.1:
		facing = input.move.normalized()
	if not _charge_announced and _hold_time >= charge_time():
		_charge_announced = true
		charge_ready.emit()
	if _holding:
		return
	if _hold_time >= charge_time():
		_start_swing(moveset.charged, CHARGED, input.aim)
	else:
		state = State.FREE
		state_time = 0.0


func _dashing(delta: float) -> void:
	state_time += delta
	velocity = _dash_direction * tuning.dash_distance / tuning.dash_time
	if state_time >= tuning.dash_time:
		state = State.FREE
		state_time = 0.0
		since_dash = 0.0
		# She comes out of it running, not stopped dead.
		velocity = _dash_direction * tuning.max_speed
		dash_ended.emit(_dash_direction)


func _start_swing(next: AttackData, index: int, aim: Vector2) -> void:
	cancel_counter()
	attack = next
	if shaper.is_valid() and index != SPECIAL:
		var kind := &"skill" if index == SKILL else (&"charged" if index == CHARGED else &"combo")
		attack = shaper.call(next, kind, index, since_dash)
	combo_index = index
	if aim.length() > 0.1:
		facing = aim.normalized()
	state = State.ATTACK
	state_time = 0.0
	swing_serial += 1
	if index == SPECIAL:
		special_used.emit(attack)
	elif index == SKILL:
		skill_used.emit(attack)
	else:
		swing_started.emit(attack)


func _skill_ready() -> bool:
	return _buffered == Press.SKILL and skill_attacks[_skill_slot] != null and skill_cooldowns_left[_skill_slot] <= 0.0


func _start_skill(aim: Vector2) -> void:
	_take(Press.SKILL)
	_holding = false
	skill_cooldowns_left[_skill_slot] = skill_cooldowns[_skill_slot] * cooldown_scale
	_start_swing(skill_attacks[_skill_slot], SKILL, aim)


func _special_go() -> bool:
	return _buffered == Press.SPECIAL and special_attack != null and special_ready


func _start_special(aim: Vector2) -> void:
	_take(Press.SPECIAL)
	_holding = false
	special_ready = false
	_start_swing(special_attack, SPECIAL, aim)
	_invulnerable_left = maxf(_invulnerable_left, attack.duration())


func _start_dash(input: HeroInput, delta: float) -> void:
	cancel_counter()
	_dash_left = 0.0
	_dash_direction = input.move.normalized() if input.move.length() > 0.1 else facing
	facing = _dash_direction
	dash_charges -= 1
	if _recharge_left <= 0.0:
		_recharge_left = tuning.dash_cooldown
	_invulnerable_left = tuning.dash_invulnerable
	# Drop the old charge but keep a newly held follow-up.
	if _buffered != Press.STRIKE:
		_holding = false
	combo_index = -1
	state = State.DASH
	# The frame it starts on already carries her, so it counts.
	state_time = delta
	velocity = _dash_direction * tuning.dash_distance / tuning.dash_time
	dashed.emit(_dash_direction)


func _walk(move: Vector2, speed: float, delta: float) -> void:
	var target := move.limit_length(1.0) * speed
	var rate := tuning.acceleration if target.length() > 0.0 else tuning.deceleration
	velocity = velocity.move_toward(target, rate * delta)
