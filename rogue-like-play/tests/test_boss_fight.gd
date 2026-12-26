extends SceneTree

# The boss hall: the boss coming in on its mark with its health across the
# top, its attacks and the way it picks them, its second phase (quicker, a
# wider quake, its summons on marks), and its fall winning the hall (its
# escort leaving).

const FRAME := 1.0 / 60.0
var failures := 0
var checks := 0
var phases: Array = []


func _initialize() -> void:
	call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func wait(seconds: float) -> void:
	for index in roundi(seconds / FRAME):
		await physics_frame


# Real seconds, whether or not the world is stopped.
func real(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _on_phase(foe: Foe) -> void:
	phases.append(foe)


func run_tests() -> void:
	var hall: AreaData = load("res://data/areas/guardian_hall.tres")
	var king: FoeData = load("res://data/foes/ruin_king.tres")
	var rat: FoeData = load("res://data/foes/dashing_rat.tres")
	check(hall.kind == AreaData.Kind.BOSS and hall.boss == king and king.boss, "The boss hall holds its boss")
	check(king.attacks.size() == 3 and king.phase_two_attacks.size() == 1 and king.phase_two_at == 0.5, "Three attacks, a fourth in the second phase at half health")
	var covered := true
	for distance in range(0, 600, 10):
		if not king.attacks.any(func(attack: AttackData): return distance >= attack.use_from and distance <= attack.use_until):
			covered = false
	check(covered, "At any distance up to its charge's reach the boss has an attack")

	var run := RunState.new(9)
	var area := BattleArea.new()
	area.setup(hall, run, 9)
	root.add_child(area)
	await process_frame
	area.hero.controlled = false
	area.hero.health.max_hp = 100000
	area.hero.health.hp = 100000
	check("".join(area.objective_parts()) == "遺跡王を倒す" and area.boss_foe == null, "The goal names the boss, who is not in yet")
	# The hall opens with its boss's entrance: the world is stopped before
	# the hall's first frame, not a while into the fight.
	check(area.entrance != BattleArea.Entrance.NONE and area.entrance != BattleArea.Entrance.ACTIVE and paused and area.staging and area.choosing() and area.camera_held, "The hall opens with its entrance: the world is stopped and the camera held from the first")
	var intro: BossIntro = area.get_node_or_null("BossIntro")
	check(intro != null and intro._name.text == "遺跡王" and intro._epithet.text == king.epithet and not king.epithet.is_empty(), "It will name itself, its epithet over its name")
	var hero_spot := area.hero.global_position
	# Its clock starts once the hall's first, long frames are drawn.
	while area.entrance == BattleArea.Entrance.PREPARING:
		await process_frame
	await real(BossIntro.ARRIVE_AT * 0.6)
	check(area.entrance == BattleArea.Entrance.INTRO and area.boss_foe == null and is_instance_valid(area.sigil) and not area.hud.boss_gauge.visible, "First its omen: a sigil burns where it will stand, and it is not in yet")
	await real(BossIntro.ARRIVE_AT * 0.4 + BossIntro.RISE_TIME + 0.08)
	var boss := area.boss_foe
	check(boss != null and boss.data == king and area.foes.has(boss) and boss.global_position == area.boss_place(), "The boss comes up out of its sigil")
	check(boss.global_position.y < area.hero.global_position.y, "It comes in above her, across the hall")
	# A boss never met before plays its entrance whole: no key cuts it short.
	var early := InputEventKey.new()
	early.keycode = KEY_ENTER
	early.physical_keycode = KEY_ENTER
	early.pressed = true
	intro._input(early)
	check(not intro.skippable and area.get_node_or_null("BossIntro") == intro and area.staging, "The first sight of a boss cannot be skipped")
	var boss_spot := boss.global_position
	area.open_menu()
	check(not area.menu.visible, "No menu opens during it")
	await real(BossIntro.ROAR_AT - BossIntro.ARRIVE_AT - BossIntro.RISE_TIME - 0.08 + 0.12)
	check(area.camera.global_position.distance_to(boss_spot + CombatArea.CAMERA_LEAD) < 2.0 and boss.global_position == boss_spot and area.hero.global_position == hero_spot, "The camera settles on the boss, and neither it nor she moves")
	await process_frame
	await process_frame
	check(area.boss_named and area.hud.boss_gauge.visible and area.hud.boss_gauge.bar.value == king.max_hp, "Named in its roar, its health shows across the top")
	check(not area.is_clear(), "The hall is not won while it stands")
	await real(BossIntro.total_time() - BossIntro.ROAR_AT - 0.12 + 0.3)
	check(area.get_node_or_null("BossIntro") == null and not paused and not area.staging and not area.camera_held and area.entrance == BattleArea.Entrance.ACTIVE, "Then the camera returns to her and the fight goes on")
	check(boss.scale == Vector2.ONE and area.camera.global_position.distance_to(area.hero.global_position + CombatArea.CAMERA_LEAD) < 4.0, "The boss is its size again, the camera back on her")

	# The way it picks: at random among the attacks that fit.
	var picked := {}
	boss.set_physics_process(false)
	for draw in 60:
		boss.attack = null
		boss.brain.cooldown = 0.0
		boss.global_position = area.hero.global_position + Vector2(0, -120)
		boss.brain.step(boss, FRAME)
		if boss.attack != null:
			picked[boss.attack] = true
		boss._cancel_attack()
	check(picked.size() == 2 and picked.has(king.attacks[0]) and picked.has(king.attacks[2]), "Close up it picks between its sweep and its quake")
	boss.set_physics_process(true)

	# The second phase.
	boss.phase_changed.connect(_on_phase)
	var speed := boss.speed
	# Its escort has all come in by now (it starts with the fight), so the
	# rats counted after are its summons.
	var escort := 0
	while area.waves._queue.size() + area.waves._marks.size() > 0 and escort < 600:
		await physics_frame
		escort += 1
	var rats_before := area.foes.filter(func(foe: Foe): return foe.data == rat).size()
	boss.receive(DamageInfo.make(king.max_hp * 0.3, Vector2.UP))
	check(boss.phase == 1 and phases.is_empty(), "Above half health it keeps its first phase")
	boss.receive(DamageInfo.make(king.max_hp * 0.25, Vector2.UP))
	check(boss.phase == 2 and phases == [boss], "At half health it enters its second phase")
	check(is_equal_approx(boss.speed, speed * king.phase_two_speed) and boss.attack_list().size() == 4, "It quickens and gains its wide quake")
	# The world runs slow for a moment as it rages; the marks wait that out.
	await wait(WaveRunner.MARK_TIME + BattleArea.RAGE_SLOW_TIME + 0.2)
	var rats := area.foes.filter(func(foe: Foe): return foe.data == rat).size()
	check(rats - rats_before == king.summon_count, "Its summons come in on their marks")
	boss.receive(DamageInfo.make(king.max_hp * 0.1, Vector2.UP))
	check(phases.size() == 1, "The second phase comes once")

	# Its fall wins the hall.
	var won := [false]
	area.cleared.connect(func(): won[0] = true)
	boss.receive(DamageInfo.make(100000.0, Vector2.UP))
	await wait(0.1)
	check(area.boss_down and area.finished and area.foes.is_empty(), "Its fall wins the hall and its escort leaves")
	# The boss's gems may bring a level: its cards pause the clearing.
	# Its fall is told before the hall is left (BossOutro).
	var told := false
	for attempt in 60:
		if won[0]:
			break
		await wait(0.2)
		told = told or (is_instance_valid(area.outro) and area.outro.landed)
		while area.choosing() and area.choice.visible:
			area.choice._select(0)
			await process_frame
	check(won[0], "The hall reports its clearing")
	check(told, "Its fall was told before the hall was left")
	await process_frame
	check(not area.hud.boss_gauge.visible, "Its gauge goes")
	area.hit_stop.release()
	await process_frame
	area.free()
	await process_frame

	# A boss met on a run before: its entrance may be cut short, once it has
	# been in sight a moment.
	var again := RunState.new(9)
	again.known[king.id] = true
	area = BattleArea.new()
	area.setup(hall, again, 9)
	root.add_child(area)
	await process_frame
	area.hero.controlled = false
	for frame in BattleArea.ARRIVE_AFTER + 2:
		await process_frame
	intro = area.get_node_or_null("BossIntro")
	check(intro != null and intro.skippable and area.staging and area.entrance == BattleArea.Entrance.INTRO, "A boss met before may have its entrance skipped")
	intro._input(early)
	check(area.staging and is_instance_valid(intro) and not intro.is_queued_for_deletion(), "Not in its first moment")
	await real(BossIntro.SKIP_AFTER + 0.05)
	# One hard moment to end it in: before the boss is in at all. It is
	# brought in then, to stand where it will.
	check(area.boss_foe == null, "(the boss is not in yet)")
	intro._input(early)
	check(area.boss_foe != null and area.boss_foe.global_position == area.boss_place() and area.boss_foe.scale == Vector2.ONE and area.boss_foe.modulate == Color.WHITE and area.boss_named, "A key then ends it, even before the boss is in: it is brought in, to stand where it will")
	await process_frame
	await process_frame
	check(not area.staging and not paused and not area.camera_held and area.entrance == BattleArea.Entrance.ACTIVE and area.camera.zoom == Vector2.ONE * CombatArea.CAMERA_ZOOM and area.camera.global_position.distance_to(area.hero.global_position + CombatArea.CAMERA_LEAD) < 4.0, "The camera is back on her and the fight goes on")
	area.hit_stop.release()
	area.free()
	await process_frame
	# The other: in the middle of its roar, as it swells.
	area = BattleArea.new()
	area.setup(hall, again, 9)
	root.add_child(area)
	area.hero.controlled = false
	for frame in BattleArea.ARRIVE_AFTER + 2:
		await process_frame
	intro = area.get_node_or_null("BossIntro")
	await real(BossIntro.ROAR_AT + BossIntro.SWELL_TIME * 0.5)
	check(area.boss_foe != null and area.boss_foe.scale != Vector2.ONE, "(the roar is swelling it)")
	intro._input(early)
	await process_frame
	await process_frame
	check(not area.staging and not paused and not area.camera_held and area.boss_foe.scale == Vector2.ONE and area.boss_foe.modulate == Color.WHITE and area.camera.zoom == Vector2.ONE * CombatArea.CAMERA_ZOOM and area.camera.global_position.distance_to(area.hero.global_position + CombatArea.CAMERA_LEAD) < 4.0, "A key ends it in the middle of its roar too: it is its size and colour again")
	area.hit_stop.release()
	area.free()
	await process_frame
	print("Boss fight tests: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
