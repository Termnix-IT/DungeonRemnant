extends SceneTree

# The hero's real-time rules (HeroMotor), stepped at a fixed 60 Hz with
# made-up input: walking, the dash and its untouchable time, the combo and
# its buffer, cancels, the charge, and falling.

const FRAME := 1.0 / 60.0
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func make_motor() -> HeroMotor:
	return HeroMotor.new(preload("res://data/hero/mio.tres"), preload("res://data/movesets/sword.tres"))


# Steps for `seconds` with `input`; a press in it counts on the first frame
# only, a hold on every frame. Returns how far motion() carried her.
func hold(motor: HeroMotor, input: HeroInput, seconds: float) -> Vector2:
	var travelled := Vector2.ZERO
	var frames := roundi(seconds / FRAME)
	for index in frames:
		var frame_input := input
		if index > 0:
			frame_input = HeroInput.make(input.move, input.aim, false, input.strike_held, false)
		motor.step(frame_input, FRAME)
		travelled += motor.motion() * FRAME
	return travelled


func idle() -> HeroInput:
	return HeroInput.new()


func test_dash_buffer() -> void:
	var strike := HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true)
	var dash := HeroInput.make(Vector2.UP, Vector2.ZERO, false, false, true)
	var skill := HeroInput.make(Vector2.ZERO, Vector2.ZERO, false, false, false, true)
	var special := idle()
	special.special_pressed = true
	var burst: SpecialData = load("res://data/specials/echo_burst.tres")
	for follow: HeroInput in [strike, skill, special]:
		var motor := make_motor()
		motor.special_attack = burst.attack
		motor.step(strike, FRAME)
		motor.step(dash, FRAME)
		motor.step(follow, FRAME)
		var cancel := motor.attack.dash_after
		for frame in ceili(cancel / FRAME):
			if motor.state_time + FRAME >= cancel:
				break
			motor.step(idle(), FRAME)
		check(motor.state == HeroMotor.State.ATTACK and motor.swing_serial == 1, "A queued dash respects the swing's cancel time")
		motor.step(idle(), FRAME)
		check(motor.state == HeroMotor.State.DASH and motor.invulnerable(), "The first legal frame belongs to the dash even after a strike, skill or unready special")
		hold(motor, idle(), motor.tuning.dash_time + FRAME)
		if follow == special:
			check(motor.state == HeroMotor.State.FREE and motor.swing_serial == 1, "An unready special cannot trigger a follow-up")
		else:
			var expected := HeroMotor.SKILL if follow == skill else 0
			check(motor.swing_serial == 2 and motor.combo_index == expected, "The later attack follows the dash once")

	var motor := make_motor()
	motor.step(strike, FRAME)
	motor.step(strike, FRAME)
	motor.step(dash, FRAME)
	hold(motor, idle(), 0.4)
	check(motor.state == HeroMotor.State.FREE and motor.swing_serial == 1, "A dash discards the earlier combo press")

	motor = make_motor()
	motor.step(HeroInput.make(Vector2.RIGHT, Vector2.ZERO, true, true, true), FRAME)
	check(motor.state == HeroMotor.State.DASH and motor.swing_serial == 0, "Dash wins a simultaneous strike")
	hold(motor, HeroInput.make(Vector2.ZERO, Vector2.ZERO, false, true), motor.moveset.charge_time + 0.1)
	check(motor.charging() and motor.charge_progress() == 1.0, "The new strike held through the dash charges")
	motor.step(idle(), FRAME)
	check(motor.attack == motor.moveset.charged and motor.swing_serial == 2, "Releasing the held follow-up delivers the charge")

	motor = make_motor()
	motor.special_attack = burst.attack
	motor.special_ready = true
	motor.step(strike, FRAME)
	motor.step(dash, FRAME)
	motor.step(special, FRAME)
	hold(motor, idle(), 0.11)
	check(motor.state == HeroMotor.State.DASH and motor.special_ready, "A ready special respects a pending dash cancel")
	hold(motor, idle(), motor.tuning.dash_time)
	check(motor.combo_index == HeroMotor.SPECIAL and not motor.special_ready, "The special fires after the dash")

	var double_dash: HeroTuning = motor.tuning.duplicate()
	double_dash.dash_charges = 2
	motor = HeroMotor.new(double_dash, motor.moveset)
	motor.step(dash, FRAME)
	hold(motor, idle(), motor.tuning.dash_time + 0.1)
	check(motor.state == HeroMotor.State.FREE and motor.dash_charges == 1, "One press spends only one of two dashes")
	motor.step(dash, FRAME)
	motor.step(dash, FRAME)
	motor.step(strike, FRAME)
	hold(motor, idle(), motor.tuning.dash_time)
	check(motor.combo_index == 0 and motor.swing_serial == 1, "Without a dash charge the follow-up is not blocked")

	motor = HeroMotor.new(double_dash, motor.moveset)
	motor.step(dash, FRAME)
	motor.step(dash, FRAME)
	motor.step(strike, FRAME)
	hold(motor, idle(), motor.tuning.dash_time)
	check(motor.dash_charges == 0 and motor.state == HeroMotor.State.DASH, "A second buffered dash fires before its follow-up")
	hold(motor, idle(), motor.tuning.dash_time)
	check(motor.combo_index == 0 and motor.swing_serial == 1, "The follow-up survives the second dash")

	# Queue one frame either side of the buffer limit during a longer swing.
	for early in [true, false]:
		motor = make_motor()
		motor.step(skill, FRAME)
		var deadline := ceili(motor.attack.dash_after / FRAME) - ceili(motor.tuning.input_buffer / FRAME)
		hold(motor, idle(), FRAME * (deadline - 1 if early else deadline))
		motor.step(HeroInput.make(Vector2.UP, Vector2.ZERO, true, false, true), FRAME)
		hold(motor, idle(), motor.tuning.input_buffer)
		check((motor.state == HeroMotor.State.DASH) == (not early), "A dash must still be buffered at the cancel frame")
		hold(motor, idle(), motor.tuning.dash_time)
		check(motor.swing_serial == (1 if early else 2), "Only a timely press follows the dash, even at the end of the buffer")


func test_perfect_dodge() -> void:
	var dash := HeroInput.make(Vector2.RIGHT, Vector2.ZERO, false, false, true)
	var strike := HeroInput.make(Vector2.ZERO, Vector2.LEFT, true)
	for moveset: Moveset in [preload("res://data/movesets/sword.tres"), preload("res://data/movesets/spear.tres"), preload("res://data/movesets/hammer.tres")]:
		var motor := HeroMotor.new(preload("res://data/hero/mio.tres"), moveset)
		hold(motor, dash, motor.tuning.perfect_window)
		check(motor.try_perfect_dodge() and not motor.try_perfect_dodge(), "The last perfect frame gives one opening, even in a crowd")
		hold(motor, strike, 0.12)
		check(motor.swing_serial == 1 and motor.attack == moveset.combo.back() and motor.facing == Vector2.LEFT, "A buffered counter turns and plays this weapon's finisher")
		check(not motor.counter_ready(), "The counter spends the opening")
		hold(motor, idle(), motor.attack.duration() + FRAME)
		motor.step(strike, FRAME)
		check(motor.combo_index == 0, "The next combo starts from the beginning")

	var late := make_motor()
	hold(late, dash, late.tuning.perfect_window + FRAME)
	check(late.invulnerable() and not late.try_perfect_dodge(), "An early dash is still safe but earns no counter")
	for extra in [0, 1]:
		var motor := make_motor()
		motor.step(dash, FRAME)
		check(motor.try_perfect_dodge(), "A blow on the first frame qualifies")
		hold(motor, idle(), motor.tuning.dash_time)
		hold(motor, idle(), motor.tuning.counter_window - FRAME if extra == 0 else motor.tuning.counter_window)
		check(motor.swing_serial == 0, "No automatic attack")
		motor.step(strike, FRAME)
		check(motor.combo_index == (2 if extra == 0 else 0), "The counter closes just after the last frame measured from landing")

	for action in [&"skill", &"special", &"dash", &"fall"]:
		var motor := make_motor()
		motor.dash_charges = 2
		motor.special_attack = motor.moveset.skill
		motor.special_ready = true
		motor.step(dash, FRAME)
		motor.try_perfect_dodge()
		var input := idle()
		input.skill_pressed = action == &"skill"
		input.special_pressed = action == &"special"
		input.dash_pressed = action == &"dash"
		if action == &"fall":
			motor.fall()
		hold(motor, input, motor.tuning.dash_time + FRAME)
		check(not motor.counter_ready(), "An opening cannot survive %s" % action)
		if action == &"special":
			check(motor.invulnerable() and not motor.try_perfect_dodge(), "Special invulnerability gives no counter")


func run_tests() -> void:
	test_dash_buffer()
	test_perfect_dodge()
	var tuning: HeroTuning = preload("res://data/hero/mio.tres")
	var moveset: Moveset = preload("res://data/movesets/sword.tres")
	check(moveset.combo.size() == 3 and moveset.charged != null, "The sword has a three-swing combo and a charged attack")

	# Walking has weight both ways but reaches full speed quickly.
	var motor := make_motor()
	hold(motor, HeroInput.make(Vector2.RIGHT), 0.05)
	check(motor.velocity.x > 0.0 and motor.velocity.x < tuning.max_speed, "Walking speeds up over a few frames")
	hold(motor, HeroInput.make(Vector2.RIGHT), 0.15)
	check(is_equal_approx(motor.velocity.x, tuning.max_speed), "Walking reaches full speed")
	check(motor.facing == Vector2.RIGHT, "Walking turns her the way she goes")
	hold(motor, idle(), 0.2)
	check(motor.velocity.is_zero_approx(), "Letting go stops her")
	hold(motor, HeroInput.make(Vector2(1, 1) * 3.0), 0.3)
	check(motor.velocity.length() <= tuning.max_speed + 0.01, "A stick pushed past its edge does not walk faster")

	# The dash: its distance, untouchable time and cooldown.
	motor = make_motor()
	motor.step(HeroInput.make(Vector2.UP, Vector2.ZERO, false, false, true), FRAME)
	check(motor.state == HeroMotor.State.DASH and motor.invulnerable(), "A dash starts at once and makes her untouchable")
	check(motor.dash_charges == 0, "A dash spends its charge")
	var dashed := motor.motion() * FRAME + hold(motor, HeroInput.make(Vector2.UP), tuning.dash_time)
	check(motor.state == HeroMotor.State.FREE, "The dash ends after its time")
	check(absf(dashed.length() - tuning.dash_distance) < 20.0 and dashed.y < 0.0, "The dash carries her its distance the way she pressed")
	hold(motor, idle(), tuning.dash_invulnerable - tuning.dash_time - FRAME * 2.0)
	check(motor.invulnerable(), "The untouchable time runs a little past the dash")
	hold(motor, idle(), FRAME * 4.0)
	check(not motor.invulnerable(), "The untouchable time ends")
	motor.step(HeroInput.make(Vector2.RIGHT, Vector2.ZERO, false, false, true), FRAME)
	check(motor.state != HeroMotor.State.DASH, "No dash while its charge is coming back")
	hold(motor, idle(), tuning.dash_cooldown)
	check(motor.dash_charges == 1, "The charge comes back after the cooldown")
	check(motor.state == HeroMotor.State.FREE, "A dash pressed too early is not kept past the buffer")
	motor = make_motor()
	hold(motor, idle(), 0.1)
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.ZERO, false, false, true), FRAME)
	check(motor.state == HeroMotor.State.DASH and motor.motion().x > 0.0, "Standing still, she dashes the way she faces")

	# The combo: a press starts a swing, a press during it is kept and starts
	# the next one at combo_after.
	motor = make_motor()
	var swings := []
	motor.swing_started.connect(func(attack: AttackData): swings.append(attack))
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.UP, true), FRAME)
	check(motor.state == HeroMotor.State.ATTACK and motor.combo_index == 0 and swings.size() == 1, "A strike starts the first swing at once")
	check(motor.facing == Vector2.UP, "The swing faces the aim")
	var first: AttackData = moveset.combo[0]
	check(not motor.hitting(), "The swing does not hit during its wind-up")
	hold(motor, idle(), first.windup)
	check(motor.hitting(), "The swing hits once its wind-up is over")
	hold(motor, idle(), first.active + FRAME)
	check(not motor.hitting(), "The swing stops hitting after its active time")
	motor = make_motor()
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), FRAME)
	hold(motor, idle(), 0.03)
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.LEFT, true), FRAME)
	check(motor.combo_index == 0, "A press early in a swing waits")
	hold(motor, idle(), first.combo_after)
	check(motor.combo_index == 1 and motor.swing_serial == 2, "The waiting press starts the second swing")
	check(motor.facing == Vector2.LEFT or motor.facing == Vector2.RIGHT, "The second swing keeps a facing")
	var second: AttackData = moveset.combo[1]
	hold(motor, idle(), second.combo_after)
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.ZERO, true), FRAME)
	check(motor.combo_index == 2, "A press after combo_after starts the third swing at once")
	var third: AttackData = moveset.combo[2]
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.ZERO, true), FRAME)
	hold(motor, idle(), third.duration() + 0.05)
	check(motor.state == HeroMotor.State.FREE and motor.swing_serial == 3, "A press after the last swing is dropped once the buffer runs out")
	hold(motor, idle(), moveset.combo_grace)
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.ZERO, true), FRAME)
	check(motor.combo_index == 0, "Once the grace has passed, the combo starts over")
	hold(motor, idle(), first.duration())
	hold(motor, idle(), moveset.combo_grace * 0.5)
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.ZERO, true), FRAME)
	check(motor.combo_index == 1, "A press within the grace after a swing continues the combo")

	# Walking slows while swinging, and the swing lunges forward.
	motor = make_motor()
	motor.step(HeroInput.make(Vector2.DOWN, Vector2.RIGHT, true), FRAME)
	var lunge := hold(motor, HeroInput.make(Vector2.DOWN), first.windup + first.active)
	check(lunge.x > first.lunge * 0.5, "The swing carries her forward")
	check(motor.velocity.length() <= tuning.max_speed * first.move_scale + 0.01, "She walks slowly while swinging")

	# A dash cuts a swing short only from dash_after on.
	motor = make_motor()
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), FRAME)
	motor.step(HeroInput.make(Vector2.UP, Vector2.ZERO, false, false, true), FRAME)
	check(motor.state == HeroMotor.State.ATTACK, "A dash early in a swing waits")
	hold(motor, HeroInput.make(Vector2.UP), first.dash_after)
	check(motor.state == HeroMotor.State.DASH, "The waiting dash cuts the swing short")

	# A strike pressed during a dash comes out when it ends.
	motor = make_motor()
	motor.step(HeroInput.make(Vector2.RIGHT, Vector2.ZERO, false, false, true), FRAME)
	hold(motor, idle(), 0.08)
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.ZERO, true), FRAME)
	check(motor.state == HeroMotor.State.DASH, "A strike does not cut a dash")
	hold(motor, idle(), tuning.dash_time)
	check(motor.state == HeroMotor.State.ATTACK and motor.combo_index == 0, "The strike pressed during the dash comes out after it")
	check(motor.since_dash < 0.2, "The time since the dash is counted")

	# The charge: held past the swing it charges; released early it ends,
	# released after charge_time it lets loose the charged attack.
	motor = make_motor()
	var ready := [false]
	motor.charge_ready.connect(func(): ready[0] = true)
	hold(motor, HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true, true), first.duration() + FRAME * 2.0)
	check(motor.state == HeroMotor.State.CHARGE, "Holding the strike past the swing starts a charge")
	check(motor.charge_progress() > 0.3 and motor.charge_progress() < 1.0, "The charge is counted from the press")
	motor.step(idle(), FRAME)
	check(motor.state == HeroMotor.State.FREE and motor.swing_serial == 1 and not ready[0], "Released early, the charge ends with nothing")
	motor = make_motor()
	motor.charge_ready.connect(func(): ready[0] = true)
	hold(motor, HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true, true), moveset.charge_time + FRAME * 2.0)
	check(ready[0] and motor.charge_progress() == 1.0, "A full charge is announced")
	hold(motor, HeroInput.make(Vector2.RIGHT, Vector2.ZERO, false, true), 0.1)
	check(motor.velocity.length() <= tuning.max_speed * tuning.charge_move_scale + 0.01, "She walks slowly while charging")
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.UP), FRAME)
	check(motor.state == HeroMotor.State.ATTACK and motor.attack == moveset.charged and motor.combo_index == -1, "Released when full, the charged attack comes out")
	check(motor.facing == Vector2.UP, "The charged attack faces the aim")
	motor = make_motor()
	hold(motor, HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true, true), first.duration() + 0.1)
	motor.step(HeroInput.make(Vector2.LEFT, Vector2.ZERO, false, true, true), FRAME)
	check(motor.state == HeroMotor.State.DASH and motor.charge_progress() == 0.0, "A dash drops a charge at once")

	# A push from a blow carries her and dies away; a fallen hero stays down.
	motor = make_motor()
	motor.push(Vector2(400, 0))
	check(motor.motion().x > 300.0, "A push moves her")
	hold(motor, idle(), 1.0)
	check(motor.motion().is_zero_approx(), "A push dies away")
	motor.fall()
	hold(motor, HeroInput.make(Vector2.RIGHT, Vector2.RIGHT, true, false, true), 0.3)
	check(motor.state == HeroMotor.State.DOWN and motor.motion().is_zero_approx() and motor.swing_serial == 0, "A fallen hero does not move, swing or dash")

	# Two skill slots: each answers its own key and rests on its own.
	motor = make_motor()
	var slam: SkillData = load("res://data/skills/slam.tres")
	check(motor.skill_attacks[0] == motor.moveset.skill and motor.skill_attacks[1] == null, "Unset, the moveset's skill fills the first slot")
	motor.equip_skills([null, slam])
	var first_key := HeroInput.make()
	first_key.skill_pressed = true
	hold(motor, first_key, 0.1)
	check(motor.swing_serial == 0, "An empty slot's key does nothing")
	var other := HeroInput.make()
	other.skill_2_pressed = true
	hold(motor, other, 0.1)
	check(motor.swing_serial == 1 and motor.combo_index == HeroMotor.SKILL and absf(motor.skill_cooldowns_left[1] - (slam.cooldown - 0.1)) < 0.05 and motor.skill_cooldown_left == 0.0, "The second slot's key lets its skill loose, and only it rests")
	check(motor.skill_emblems[1] == slam.emblem, "The slot keeps its skill's emblem for the HUD")

	# The special move: nothing until its gauge is full; full, it cuts a swing
	# short, and she is untouchable through it; a press during a dash waits
	# for its end. No build ever shapes it.
	motor = make_motor()
	var burst: SpecialData = load("res://data/specials/echo_burst.tres")
	motor.special_attack = burst.attack
	var specials_used := []
	motor.special_used.connect(func(attack: AttackData): specials_used.append(attack))
	motor.shaper = func(attack: AttackData, _kind: StringName, _index: int, _since: float) -> AttackData: return attack.duplicate()
	var special_key := HeroInput.make()
	special_key.special_pressed = true
	hold(motor, special_key, 0.1)
	check(motor.swing_serial == 0 and specials_used.is_empty(), "Not full, the special's key does nothing")
	hold(motor, HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), FRAME * 3)
	motor.special_ready = true
	hold(motor, special_key, FRAME)
	check(motor.combo_index == HeroMotor.SPECIAL and motor.swing_serial == 2 and motor.attack == burst.attack and specials_used == [burst.attack], "Full, it cuts the swing short, as written")
	check(motor.invulnerable() and not motor.special_ready, "She is untouchable, and the gauge is spent")
	hold(motor, idle(), burst.attack.duration() - FRAME * 3)
	check(motor.invulnerable() and motor.state == HeroMotor.State.ATTACK, "Untouchable through all of it")
	hold(motor, idle(), 0.3)
	check(motor.state == HeroMotor.State.FREE and not motor.invulnerable(), "And not after")
	motor.special_ready = true
	hold(motor, HeroInput.make(Vector2.RIGHT, Vector2.ZERO, false, false, true), FRAME)
	hold(motor, special_key, FRAME)
	check(motor.state == HeroMotor.State.DASH and specials_used.size() == 1, "A press during a dash waits")
	hold(motor, idle(), motor.tuning.dash_time)
	check(motor.combo_index == HeroMotor.SPECIAL and specials_used.size() == 2, "And comes out at its end")

	# Another weapon: the hammer's combo is two blows long and starts over
	# after the second; the spear's charged attack is its long lunge.
	var hammer: Moveset = load("res://data/movesets/hammer.tres")
	motor = HeroMotor.new(preload("res://data/hero/mio.tres"), hammer)
	var blows: Array[AttackData] = []
	motor.swing_started.connect(func(attack: AttackData): blows.append(attack))
	var strike := HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true)
	hold(motor, strike, FRAME)
	hold(motor, idle(), hammer.combo[0].combo_after + 0.02)
	hold(motor, strike, FRAME)
	hold(motor, idle(), hammer.combo[1].duration() + 0.1)
	hold(motor, strike, FRAME)
	check(blows.size() >= 3 and blows[0] == hammer.combo[0] and blows[1] == hammer.combo[1] and blows[2] == hammer.combo[0], "The hammer's two blows, then the first again")
	var spear: Moveset = load("res://data/movesets/spear.tres")
	motor = HeroMotor.new(preload("res://data/hero/mio.tres"), spear)
	hold(motor, HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true, true), spear.charge_time + 0.3)
	hold(motor, idle(), FRAME)
	check(motor.attack == spear.charged and motor.attack.shape == AttackData.Shape.LINE and motor.attack.reach >= 300.0, "The spear's charge lets loose its long lunge")

	print("Hero motor tests: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
