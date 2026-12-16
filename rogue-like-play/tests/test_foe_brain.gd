extends SceneTree

# Foes' attacks and minds, stepped by hand at 60 Hz (their own physics is
# off): the dashing rat's pounce with its warning on the floor, a hit
# breaking off its wind-up, a dash making the pounce miss for good; the
# raging charger choosing its slam up close and its charge from afar,
# chasing beyond both, and holding its wind-up through hits (super
# armour); a plain sentinel that never attacks; and thinking less often
# off screen.

const FRAME := 1.0 / 60.0
var failures := 0
var checks := 0
var area: CombatArea
var hero: Hero


func _initialize() -> void:
	call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func spawn(data: FoeData, offset: Vector2) -> Foe:
	var foe := area.spawn_foe(data, hero.global_position + offset)
	foe.set_physics_process(false)
	foe.brain.cooldown = 0.0
	return foe


# Steps inside physics frames, where its moves take effect.
func run(foe: Foe, seconds: float) -> void:
	for index in roundi(seconds / FRAME):
		await physics_frame
		foe.step(FRAME)


# Steps until it starts an attack (a crowd's foes think on staggered
# frames), at most a few frames.
func until_attack(foe: Foe) -> void:
	for index in Foe.FAR_THINK_FRAMES + 1:
		await physics_frame
		foe.step(FRAME)
		if foe.attack != null:
			return


# Whole again and out of any dash (she is not stepped here, so a dash's
# untouchable time would never run out).
func fresh_hero() -> void:
	hero.health = Combatant.new(100, 0, 0.8)
	hero.motor = HeroMotor.new(hero.motor.tuning, hero.motor.moveset)


func test_melee_contact() -> void:
	fresh_hero()
	var guard := spawn(load("res://data/foes/stone_gate_warden.tres"), Vector2(80, 0))
	guard.brain.cooldown = 2.0
	# A secondary blast can also name the hero as its source.
	guard.receive(DamageInfo.make(10.0, Vector2.RIGHT, 0.0, hero))
	check(guard._contact_left == 0.0, "Indirect damage cannot hold off contact")
	hero.motor.step(HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), FRAME)
	hero.motor.step(HeroInput.new(), hero.motor.attack.windup + FRAME)
	hero._land_hits()
	check(guard._contact_left > 0.0, "Connecting a swing holds off the warden's touch")
	guard.global_position = hero.global_position + Vector2(40, 0)
	guard._touch()
	check(hero.health.hp == 100 and not hero.health.protected(), "The opening belongs to the struck foe alone")
	guard.begin_attack(guard.data.attacks[0], Vector2.LEFT)
	guard._land_attack()
	check(hero.health.hp < 100, "Holding back a touch cannot block a telegraphed strike")
	guard.receive(DamageInfo.make(10000.0, Vector2.RIGHT))
	fresh_hero()
	guard = spawn(load("res://data/foes/deep_guardian.tres"), Vector2(80, 0))
	var swing := hero.motor.moveset.charged
	hero.motor._start_swing(swing, HeroMotor.SKILL, Vector2.RIGHT)
	hero.motor.step(HeroInput.new(), swing.windup + FRAME)
	hero._land_hits()
	check(guard.health.hp < guard.health.max_hp and guard._contact_left == 0.0, "A skill cannot grant contact protection")
	hero.motor._start_swing(swing, HeroMotor.CHARGED, Vector2.RIGHT)
	hero.motor.step(HeroInput.new(), swing.windup + FRAME)
	hero._land_hits()
	check(guard._contact_left > 0.0, "A direct charged hit earns the same opening")
	guard.receive(DamageInfo.make(10000.0, Vector2.RIGHT))
	for id in ["stone_gate_warden", "deep_guardian", "summoning_priest", "master_of_echoes", "raging_charger"]:
		fresh_hero()
		var foe := spawn(load("res://data/foes/%s.tres" % id), Vector2(40, 0))
		var hit := DamageInfo.make(12.0, Vector2.RIGHT, 0.0, hero)
		hit.weapon_hit = true
		foe.receive(hit)
		foe._touch()
		if id == "raging_charger":
			check(hero.health.hp < 100, "Earlier elites keep their contact pressure")
		else:
			check(hero.health.hp == 100, "%s allows the follow-up" % id)
			foe.brain.cooldown = 1.0
			foe.global_position = hero.global_position + Vector2(150, 0)
			await run(foe, foe.data.melee_contact_delay + FRAME)
			foe.global_position = hero.global_position + Vector2(40, 0)
			foe._touch()
			check(hero.health.hp < 100, "%s hurts by touch again after the opening" % id)
			foe.receive(hit)
			check(foe._contact_left >= foe.data.contact_cooldown, "A strike never shortens the longer contact cooldown")
		foe.receive(DamageInfo.make(10000.0, Vector2.RIGHT))


func test_rage() -> void:
	for id in ["ruin_king", "gale_wolf_king", "summoning_priest", "master_of_echoes"]:
		fresh_hero()
		var data: FoeData = load("res://data/foes/%s.tres" % id)
		var boss := spawn(data, Vector2(150, 0))
		boss.rng.seed = 21
		boss.receive(DamageInfo.make(data.max_hp * 0.6, Vector2.RIGHT))
		var signature := data.phase_two_attacks[0]
		boss.brain.step(boss, data.phase_two_cooldown)
		check(boss.attack == signature and boss.telegraph != null, "%s opens rage with a warned signature in range" % id)
		boss._run_attack(signature.duration() + FRAME)
		boss.global_position = hero.global_position + Vector2(20, 0)
		var motion := boss.brain.step(boss, FRAME)
		boss._touch()
		check(motion == Vector2.ZERO and hero.health.hp == 100 and boss.brain.recovering(boss), "%s leaves a safe opening after its signature" % id)
		boss.global_position = hero.global_position + Vector2(150, 0)
		boss.brain.step(boss, data.phase_two_cooldown)
		check(not boss.brain.recovering(boss) and boss.attack in data.attacks, "%s resumes with a different fitting move" % id)
		if id == "ruin_king":
			var second := boss.attack
			boss._cancel_attack()
			boss.brain.step(boss, data.phase_two_cooldown)
			check(boss.attack in data.attacks and boss.attack != second, "The king uses both close attacks before repeating the great quake")
		boss.receive(DamageInfo.make(100000.0, Vector2.RIGHT))
	fresh_hero()
	var priest := spawn(load("res://data/foes/summoning_priest.tres"), Vector2(80, 0))
	priest.brain.attack_finished(priest)
	var chase := priest.brain.step(priest, 1.55 - FRAME)
	check(priest.attack == null and chase != Vector2.ZERO, "The priest pursues through the longer first-phase opening")
	priest.brain.step(priest, FRAME * 1.1)
	check(priest.attack in priest.data.attacks, "The priest can start the next warning after 1.55 seconds")
	priest._cancel_attack()
	priest.receive(DamageInfo.make(priest.data.max_hp * 0.6, Vector2.RIGHT))
	priest.brain.step(priest, 1.0)
	check(priest.attack in priest.data.attacks, "The priest uses a close move while too near for the spear")
	priest._cancel_attack()
	check(is_equal_approx(priest.brain.cooldown, 0.6), "The enraged priest keeps its faster cadence")
	priest.global_position = hero.global_position + Vector2(240, 0)
	priest.brain.step(priest, 1.0)
	check(priest.attack == priest.data.phase_two_attacks[0], "The spear comes as soon as the range fits")
	priest.receive(DamageInfo.make(100000.0, Vector2.RIGHT))


func run_tests() -> void:
	var rat: FoeData = load("res://data/foes/dashing_rat.tres")
	var charger: FoeData = load("res://data/foes/raging_charger.tres")
	var sentinel: FoeData = load("res://data/foes/wandering_sentinel.tres")
	area = CombatArea.new()
	root.add_child(area)
	area.ground.build(Vector2i(40, 30), {})
	hero = area.spawn_hero(Vector2(20, 15) * AreaGround.CELL)
	hero.controlled = false
	await process_frame

	# The rat's pounce: chosen in its range, warned of, then a leap that lands once.
	var pounce: AttackData = rat.attacks[0]
	var foe := spawn(rat, Vector2(120, 0))
	await until_attack(foe)
	check(foe.attack == pounce and foe.telegraph != null and foe.telegraph.get_parent() == area.marks, "In range, the rat starts its pounce and its warning goes down")
	var start := foe.global_position
	await run(foe, pounce.windup * 0.5)
	check(foe.telegraph.progress > 0.3 and foe.telegraph.progress < 0.7, "The warning fills as the wind-up runs")
	check(foe.global_position.distance_to(start) < 4.0, "It holds still while winding up")
	var warning := foe.telegraph
	var hp := hero.health.hp
	await run(foe, pounce.windup * 0.5 + pounce.active)
	check(foe.telegraph == null and is_instance_valid(warning) and warning._struck, "The warning flashes when the blow comes")
	check(foe.global_position.distance_to(hero.global_position) < 120.0 - 40.0, "The pounce carries it at her")
	check(hero.health.hp == hp - roundi(rat.power * pounce.damage_scale), "The pounce lands once, for its damage")
	await run(foe, pounce.recovery + FRAME * 2.0)
	check(foe.attack == null and foe.brain.cooldown > rat.attack_cooldown - 0.1, "After the attack, the cooldown starts")
	foe.receive(DamageInfo.make(1000.0, Vector2.RIGHT))

	# A hit during the wind-up breaks it off.
	fresh_hero()
	foe = spawn(rat, Vector2(-130, 0))
	await until_attack(foe)
	warning = foe.telegraph
	await run(foe, 0.1)
	foe.receive(DamageInfo.make(1.0, Vector2.LEFT, 100.0))
	check(foe.attack == null and foe.telegraph == null and warning.is_queued_for_deletion(), "A hit breaks off the wind-up and its warning")
	hp = hero.health.hp
	await run(foe, 0.6)
	check(hero.health.hp == hp, "A broken-off pounce does no harm")
	foe.receive(DamageInfo.make(1000.0, Vector2.RIGHT))

	# A wraith holds its wind-up through a hit: its lunge has to be dodged.
	fresh_hero()
	var wraith: FoeData = load("res://data/foes/echo_wraith.tres")
	foe = spawn(wraith, Vector2(200, 0))
	await until_attack(foe)
	var lunge := foe.attack
	await run(foe, 0.2)
	foe.receive(DamageInfo.make(1.0, Vector2.RIGHT, 100.0))
	check(wraith.steady_windup and foe.attack == lunge and foe.telegraph != null and foe._stun_left <= 0.0, "A hit does not break off a wraith's wind-up")
	foe.receive(DamageInfo.make(1000.0, Vector2.RIGHT))
	foe = spawn(wraith, Vector2(600, 0))
	await run(foe, 0.1)
	foe.receive(DamageInfo.make(1.0, Vector2.RIGHT, 100.0))
	check(foe.attack == null and foe._stun_left > 0.0, "Walking, it flinches like the rest of the crowd")
	foe.receive(DamageInfo.make(1000.0, Vector2.RIGHT))

	# A boss in reach of two of its attacks never uses one twice running.
	fresh_hero()
	var king_data: FoeData = load("res://data/foes/ruin_king.tres")
	var king := spawn(king_data, Vector2(100, 0))
	king.set_physics_process(false)
	var chosen: Array[AttackData] = []
	for turn in 14:
		king._cancel_attack()
		king.brain.cooldown = 0.0
		king.brain.step(king, FRAME)
		chosen.append(king.attack)
	var repeated := false
	for turn in range(1, chosen.size()):
		repeated = repeated or chosen[turn] == chosen[turn - 1]
	check(chosen.all(func(attack: AttackData) -> bool: return attack != null) and not repeated, "With two attacks in reach, a boss never uses the same one twice running")
	king._cancel_attack()
	king.receive(DamageInfo.make(100000.0, Vector2.RIGHT))

	# A dash through the pounce makes it miss for good.
	fresh_hero()
	foe = spawn(rat, Vector2(0, 120))
	await until_attack(foe)
	await run(foe, pounce.windup - FRAME * 2.0)
	hero.motor.step(HeroInput.make(Vector2.ZERO, Vector2.ZERO, false, false, true), FRAME)
	hp = hero.health.hp
	await run(foe, pounce.active + pounce.recovery)
	check(hero.health.hp == hp, "A pounce met by a dash misses")
	foe.receive(DamageInfo.make(1000.0, Vector2.RIGHT))
	await process_frame

	# The charger: its slam up close, its charge from afar, a chase beyond.
	fresh_hero()
	var slam: AttackData = charger.attacks[0]
	var charge: AttackData = charger.attacks[1]
	foe = spawn(charger, Vector2(80, 0))
	await until_attack(foe)
	check(foe.attack == slam, "Up close the charger slams")
	await run(foe, slam.windup * 0.5)
	foe.receive(DamageInfo.make(30.0, Vector2.RIGHT, 100.0))
	check(foe.attack == slam and foe.telegraph != null, "Its super armour holds the wind-up through a hit")
	hp = hero.health.hp
	await run(foe, slam.windup * 0.5 + slam.active)
	check(hero.health.hp == hp - roundi(charger.power * slam.damage_scale), "The slam lands on her within its circle")
	foe.receive(DamageInfo.make(10000.0, Vector2.RIGHT))
	fresh_hero()
	foe = spawn(charger, Vector2(-300, 0))
	await until_attack(foe)
	check(foe.attack == charge and foe.telegraph.attack.shape == AttackData.Shape.LINE, "From afar the charger charges, warned by a lane")
	start = foe.global_position
	hp = hero.health.hp
	await run(foe, charge.windup + charge.active)
	check(foe.global_position.x > start.x + 150.0, "The charge carries it at her")
	check(hero.health.hp == hp - roundi(charger.power * charge.damage_scale), "The charge runs her down once")
	foe.receive(DamageInfo.make(10000.0, Vector2.RIGHT))
	foe = spawn(charger, Vector2(0, -600))
	start = foe.global_position
	await run(foe, 0.5)
	check(foe.attack == null and foe.global_position.y > start.y + 15.0, "Beyond both ranges it walks towards her")
	foe.receive(DamageInfo.make(10000.0, Vector2.RIGHT))

	# A sentinel only chases.
	foe = spawn(sentinel, Vector2(100, 0))
	await run(foe, 1.0)
	check(foe.attack == null and area.marks.get_child_count() == 0 or foe.attack == null, "A sentinel never attacks")

	# Off screen, a foe thinks every few frames but loses no time over it.
	foe.brain.cooldown = 1.0
	foe.on_screen = false
	await run(foe, 0.5)
	check(absf(foe.brain.cooldown - 0.5) <= Foe.FAR_THINK_FRAMES * FRAME + 0.001, "Thinking less often off screen still counts all the time passed")
	foe.receive(DamageInfo.make(10000.0, Vector2.RIGHT))

	await test_melee_contact()
	test_rage()
	area.hit_stop.release()
	await process_frame
	area.free()
	await process_frame
	print("Foe brain tests: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
