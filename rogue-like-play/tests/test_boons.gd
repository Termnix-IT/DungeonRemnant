extends SceneTree

# The run's build: the boons and their data, the offer (requirements,
# last ranks, weights), the stats, how swings are shaped (never changing the
# data), the skill and the shortened charge, then each boon at work in a
# CombatArea (shock and its chain, burn and its spreading burst, the spin
# after a dash, the wave of the third swing), gems and levels, the sandbox's
# level-up pause, and a new run starting bare.

const FRAME := 1.0 / 60.0
var failures := 0
var checks := 0
var area: CombatArea
var hero: Hero
var sentinel: FoeData


func _initialize() -> void:
	call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func boon(build: BuildState, id: StringName) -> BoonData:
	return build.find(id)


# A foe that stands still where it is put.
func still(offset: Vector2) -> Foe:
	var foe := area.spawn_foe(sentinel, hero.global_position + offset)
	foe.set_physics_process(false)
	return foe


# Steps the hero inside physics frames; a press counts on the first only.
func drive(input: HeroInput, seconds: float) -> void:
	for index in roundi(seconds / FRAME):
		await physics_frame
		var frame_input := input if index == 0 else HeroInput.make(input.move, input.aim, false, input.strike_held, false, false)
		hero.step(frame_input, FRAME)


func clear_foes() -> void:
	for foe in area.foes.duplicate():
		foe.receive(DamageInfo.make(100000.0, Vector2.RIGHT))
	area.gems.clear()


func test_hands() -> void:
	for source: StringName in [&"thunder_blade", &"thunder_art", &"thunder_step", &"thunder_charge", &"thunder_riposte"]:
		var build := RunState.new(7).build
		build.take(build.find(source))
		check(build.can_take(build.find(&"chain_lightning")) and build.can_take(build.find(&"discharge")), "Both payoffs accept " + String(source))
		var preview := build.without(source)
		check(not preview.can_take(preview.find(&"discharge")) and build.rank(source) == 1, "Trade preview cannot rely on a card being surrendered")
	var completions := 0
	var valid := true
	for seed_value in range(1, 101):
		var run := RunState.new(seed_value)
		var hand := run.next_offer()
		valid = valid and hand.any(func(b: BoonData): return not run.build.partner(b.id).is_empty())
		run.rerolls_left = 1
		var other := run.reroll()
		valid = valid and other.size() == 3 and other.all(func(b: BoonData): return b not in hand)
		run.build.take(run.build.find(&"shockwave"))
		hand = run.next_offer()
		if run.build.find(&"crescent_cut") in hand:
			completions += 1
		valid = valid and hand.any(func(b: BoonData): return b.id not in [&"shockwave", &"crescent_cut"])
	check(valid, "Every opener has a path, rerolls are fresh and a pivot remains available")
	check(completions > 25 and completions < 80, "Completing a pair is favoured but not forced")
	var small := RunState.new(12)
	small.build = BuildState.new([small.build.find(&"afterimage"), small.build.find(&"gale_blade")])
	small.rerolls_left = 1
	check(small.next_offer().size() == 2 and small.available_rerolls() == 0 and small.reroll().is_empty() and small.rerolls_left == 1, "A spent pool costs no reroll")
	var almost := RunState.new(10)
	almost.build = BuildState.new([almost.build.find(&"shockwave"), almost.build.find(&"crescent_cut"), almost.build.find(&"gale_step"), almost.build.find(&"brute_force")])
	var old := almost.next_offer()
	almost.rerolls_left = 1
	var new_hand := almost.reroll()
	check(new_hand.size() == 3 and new_hand.filter(func(b: BoonData): return b not in old).size() == 1, "A near-empty pool uses its last fresh card before repeats")


func test_mid_run_hands() -> void:
	var run := RunState.new(21)
	var build := run.build
	var sources := [build.find(&"thunder_blade"), build.find(&"hellfire")]
	var piece := build.find(&"crescent_cut")
	var element_hands: Array[int] = []
	var valid := true
	# Count repeated picks, not just the number of different cards.
	var picks := [&"blade_speed", &"brute_force", &"long_reach", &"shockwave"]
	for held in range(1, 15):
		build.take(build.find(picks[(held - 1) % picks.size()]))
		if held < 4:
			continue
		var guaranteed := true
		for i in 40:
			var hand := run.next_offer()
			guaranteed = guaranteed and (sources[0] in hand or sources[1] in hand)
			valid = valid and hand.size() == 3 and hand[0] != hand[1] and hand[1] != hand[2] and hand[0] != hand[2]
		if guaranteed:
			element_hands.append(held)
	check(element_hands == [5, 9, 13] and valid, "Only the three mid-run hands ensure a missing element, with three distinct choices")
	build.ranks = {&"hellfire": 1, &"blade_speed": 3, &"brute_force": 3, &"shockwave": 2}
	var healing := true
	var healers := [build.find(&"life_feast"), build.find(&"healing_form")]
	for i in 40:
		var hand := run.next_offer()
		healing = healing and (healers[0] in hand or healers[1] in hand)
	check(healing, "At nine ranks a build with an element but no recovery can still choose healing")
	build.ranks = {&"shockwave": 2, &"crescent_cut": 1, &"gale_blade": 1, &"afterimage": 1}
	var ordinary := false
	for i in 40:
		var hand := run.next_offer()
		ordinary = ordinary or (sources[0] not in hand and sources[1] not in hand)
	check(ordinary, "Two completed evolutions leave the spare slot free")
	build.ranks = {&"shockwave": 2, &"hellfire": 1, &"blade_speed": 2}
	var focused := true
	var narrow_can_miss := false
	for i in 40:
		var hand := run.next_offer()
		focused = focused and hand.any(func(b: BoonData): return build.rank(b.id) == 0 and not build.partner(b.id).is_empty())
		var redraw := build.offer(run.rng, 3, [], hand)
		focused = focused and redraw.all(func(b: BoonData): return b not in hand)
		var narrow := build.offer(run.rng, 2)
		narrow_can_miss = narrow_can_miss or (narrow.size() == 2 and piece not in narrow)
		focused = focused and piece in build.offer(run.rng, 3, [], [], true)
		focused = focused and piece not in build.offer(run.rng, 3, [&"crescent_cut"])
	check(focused and narrow_can_miss, "Evolution support respects fresh rerolls, reduced hands, elite priority and trade exclusions")


func test_elite_hands() -> void:
	var valid := true
	for seed_value in range(1, 101):
		var run := RunState.new(seed_value)
		run.build.take(run.build.find(&"crescent_cut"))
		run.elite_blessings = 1
		var hand := run.next_offer()
		valid = valid and run.build.find(&"shockwave") in hand and hand.size() == 3
		valid = valid and hand.any(func(b: BoonData): return b.id not in [&"shockwave", &"crescent_cut"])
		var fresh := run.reroll()
		valid = valid and fresh.size() == 3 and fresh.all(func(b: BoonData): return b not in hand)
	check(valid, "Elite hands guarantee an evolution and leave a pivot. The free redraw offers new cards")
	var levels := RunState.new(8)
	levels.build.take(levels.build.find(&"hellfire"))
	levels.rerolls_left = 1
	levels.elite_blessings = 1
	levels.progression.pending_choices = 2
	var first := levels.next_offer()
	check(levels.build.find(&"spreading_flame") in first and levels.free_reroll, "Without a wave pair, bring a newly unlocked payoff")
	var redrawn := levels.reroll()
	check(not levels.free_reroll and levels.rerolls_left == 1 and levels.available_rerolls() == 1, "Free redraw goes before lasting rerolls")
	check(not levels.choose(first[0].id) and levels.progression.pending_choices == 2, "A discarded hand cannot spend a level")
	check(levels.choose(redrawn[0].id) and not levels.blessed_hand, "Choosing ends the blessing")
	levels.next_offer()
	check(not levels.free_reroll and levels.progression.pending_choices == 1 and levels.available_rerolls() == 1, "A chained level does not inherit the free redraw")
	var reward := RunState.new(2)
	reward.rerolls_left = 2
	reward.elite_blessings = 2
	reward.lasting[&"offer_count"] = 1.0
	reward.progression.pending_choices = 1
	reward.build.take(reward.build.find(&"blade_speed"))
	var hand := reward.next_offer(true)
	check(reward.build.find(&"blade_speed") in hand and hand.size() == 3 and reward.available_rerolls() == 1, "Area rewards can favour a rank, with only their own free redraw")
	var other := reward.reroll()
	check(other.size() == 3 and reward.reroll().is_empty() and reward.rerolls_left == 2, "No fourth card or paid reroll on an area reward")
	check(reward.choose(other[0].id) and reward.progression.pending_choices == 1 and reward.elite_blessings == 1, "An area pick consumes neither a level nor the next blessing")
	check(reward.next_offer().size() == 4 and reward.free_reroll, "Another area's blessing can wait for a four-card level")
	var small := RunState.new(1)
	var blade := small.build.find(&"blade_speed")
	small.build = BuildState.new([blade])
	small.elite_blessings = 1
	check(small.next_offer().size() == 1 and small.available_rerolls() == 0 and small.reroll().is_empty(), "No empty redraw in a one-card pool")
	small.build.ranks[blade.id] = blade.max_level
	small.elite_blessings = 1
	check(small.next_offer(true).is_empty() and small.elite_blessings == 1 and not small.blessed_hand, "An exhausted pool cannot spend a blessing")


func test_follow_up_ranks() -> void:
	var sword: Moveset = load("res://data/movesets/sword.tres")
	var build := RunState.new(7).build
	for id: StringName in [&"combo_mastery", &"afterimage"]:
		build.take(build.find(id))
		build.take(build.find(id))
	var opener := sword.combo[0]
	var last := sword.combo.back() as AttackData
	check(is_equal_approx(build.shape(opener, &"combo", 0).damage_scale, opener.damage_scale), "No bonus for an ordinary opener")
	check(is_equal_approx(build.shape(last, &"combo", 2).damage_scale, last.damage_scale * 1.55), "A second mastery rank rewards finishing the combo")
	check(is_equal_approx(build.shape(opener, &"combo", 0, 0.6).damage_scale, opener.damage_scale * 1.35), "The second afterimage rank rewards an attack inside the window")
	check(is_equal_approx(build.shape(last, &"combo", 2, 0.601).damage_scale, last.damage_scale * 1.55), "A late finisher only gets mastery")
	check(is_equal_approx(build.shape(last, &"combo", 2, 0.2).damage_scale, last.damage_scale * 1.55 * 1.35), "A counter can earn both bonuses")


func test_evolutions() -> void:
	var sword: Moveset = load("res://data/movesets/sword.tres")
	var build := RunState.new(23).build
	for id: StringName in [&"shockwave", &"rending_charge", &"gale_blade"]:
		var other := build.partner(id)
		check(build.partner(other) == id and build.evolution(id) == build.evolution(other) and not build.evolution(id).is_empty(), "Either card explains the same evolution")
		build.take(build.find(other))
		build.take(build.find(id))
	var finish := build.shape(sword.combo[2], &"combo", 2)
	check(finish.projectile.extra_angles == PackedFloat32Array([90, 180, -90]), "Four paths close the combo")
	build.give_up(&"crescent_cut")
	check(build.shape(sword.combo[2], &"combo", 2).projectile.extra_angles.is_empty(), "Giving up the partner restores one wave")
	build.take(build.find(&"crescent_cut"))
	build.take(build.find(&"spirit_blade"))
	build.take(build.find(&"thunder_blade"))
	build.take(build.find(&"hellfire"))
	var opener := build.shape(sword.combo[0], &"combo", 0, 0.6)
	check(opener.extra_projectiles.size() == 1 and opener.extra_projectiles[0].extra_angles == PackedFloat32Array([180]), "Spirit blade and both dash blades coexist at the dash boundary")
	check(build.shape(sword.combo[0], &"combo", 0, 0.601).extra_projectiles.is_empty(), "No dash wave outside the window")
	check(opener.projectile.inflicts.has(Status.BURN) and opener.extra_projectiles[0].inflicts.has(Status.SHOCK), "All matching waves inherit elements")
	var original: ProjectileData = build.find(&"gale_blade").effects[0].projectile
	check(original.inflicts.is_empty() and original.extra_angles.is_empty(), "No mutation of shared shot data")
	area = CombatArea.new()
	root.add_child(area)
	area.ground.build(Vector2i(40, 30), {})
	hero = area.spawn_hero(Vector2(20, 15) * AreaGround.CELL)
	hero.controlled = false
	var wave := build.shape(sword.charged, &"charged").projectile
	var target := still(Vector2(16, -13))
	target.health = Combatant.new(1000)
	hero._launch_wave(wave)
	var hits := 0
	for child in area.effects.get_children():
		if child is Projectile:
			child.step(FRAME)
			hits += 1
	check(hits == 3 and target.health.hp == 1000 - roundi(hero.power() * wave.damage_scale), "Overlapping fan shots damage one target only once")
	check(target.has_status(Status.SHOCK) and target.has_status(Status.BURN), "Distant hits carry both statuses")
	area.free()


func run_tests() -> void:
	sentinel = load("res://data/foes/wandering_sentinel.tres")
	test_hands()
	test_mid_run_hands()
	test_elite_hands()
	test_follow_up_ranks()
	test_evolutions()
	var run := RunState.new(7)
	var build := run.build

	# The full pool.
	var ids := {}
	for each in build.pool:
		ids[each.id] = true
		check(not each.display_name.is_empty() and not each.families.is_empty() and not each.effects.is_empty(), "A boon has a name, families and effects: " + String(each.id))
		check(EmblemIcons.texture(each.emblem_key()) != null, "A boon's emblem exists: " + String(each.id))
		check(each.effect_description(1).length() <= 20 and each.families.size() <= 2, "A boon's words and families fit its card: " + String(each.id))
		# Raising a rank tells what grows, two numbers at most.
		for rank in range(1, each.max_level):
			var gains := each.gains(rank)
			check(gains.size() in [1, 2] and gains.all(func(gain: PackedStringArray) -> bool: return gain.size() == 3 and not gain[0].is_empty() and gain[1] != gain[2]), "Raising %s from rank %d tells what grows" % [each.id, rank])
	check(build.pool.size() == 32 and ids.size() == 32, "Thirty-two boons, each its own id")
	# What grows is told in the language shown, in English too.
	TranslationServer.set_locale("en")
	var foreign: Array[String] = []
	for each in build.pool:
		for rank in range(1, each.max_level):
			var gain := "".join(each.gains(rank).map(func(part: PackedStringArray) -> String: return "".join(part)))
			for index in gain.length():
				var code := gain.unicode_at(index)
				# Kana or kanji left in it.
				if (code >= 0x3040 and code <= 0x30ff) or (code >= 0x4e00 and code <= 0x9fff):
					foreign.append(String(each.id))
					break
	TranslationServer.set_locale("ja")
	check(foreign.is_empty(), "Raising a rank tells what grows in English too: %s" % [foreign.slice(0, 5)])
	check(not build.can_take(build.find(&"discharge")), "Discharge waits for a source of shock")

	# The offer: three different boons, requirements and last ranks respected.
	var offer := build.offer(run.rng)
	check(offer.size() == 3 and offer[0] != offer[1] and offer[1] != offer[2] and offer[0] != offer[2], "An offer is three different boons")
	var never_chain := true
	for draw in 60:
		for each in build.offer(run.rng):
			if each.id == &"chain_lightning":
				never_chain = false
	check(never_chain, "Chain lightning is not offered before a source of shock")
	check(build.take(boon(build, &"thunder_blade")) and build.rank(&"thunder_blade") == 1, "Taking a boon raises its rank")
	check(not build.take(boon(build, &"thunder_blade")), "A boon is not taken past its last rank")
	var chain_offered := false
	var blade_offered := false
	for draw in 60:
		for each in build.offer(run.rng):
			chain_offered = chain_offered or each.id == &"chain_lightning"
			blade_offered = blade_offered or each.id == &"thunder_blade"
	check(chain_offered and not blade_offered, "Once its need is held a boon is offered, and a full one no more")
	var first := RunState.new(99)
	var second := RunState.new(99)
	check(first.build.offer(first.rng) == second.build.offer(second.rng), "The same seed offers the same boons")

	# Stats.
	build.take(boon(build, &"blade_speed"))
	build.take(boon(build, &"blade_speed"))
	build.take(boon(build, &"great_charge"))
	check(is_equal_approx(build.stat(&"attack_speed"), 0.24) and is_equal_approx(build.stat(&"charge_time"), -0.15), "Stats add up by rank")

	# Shaping swings: copies changed, the data never.
	var moveset: Moveset = load("res://data/movesets/sword.tres")
	var swing: AttackData = moveset.combo[0]
	var shaped := build.shape(swing, &"combo", 0)
	check(shaped != swing and swing.inflicts.is_empty() and Status.SHOCK in shaped.inflicts, "A lightning blade shocks with a copy; the data is untouched")
	check(is_equal_approx(shaped.windup, swing.windup / 1.24) and is_equal_approx(shaped.recovery, swing.recovery / 1.24), "Blade speed shortens a combo swing")
	var skill := build.shape(moveset.skill, &"skill", HeroMotor.SKILL)
	check(Status.SHOCK in skill.inflicts and is_equal_approx(skill.windup, moveset.skill.windup), "The skill is shocked too but not quickened")
	var charged := build.shape(moveset.charged, &"charged", -1)
	check(is_equal_approx(charged.reach, moveset.charged.reach * 1.25) and charged.damage_scale > moveset.charged.damage_scale, "The great charge widens the charged attack")
	build.take(boon(build, &"afterimage"))
	check(is_equal_approx(build.shape(swing, &"combo", 0, 0.3).arc_degrees, 300.0), "Just after a dash a swing becomes the wide afterimage")
	check(is_equal_approx(build.shape(swing, &"combo", 0, 1.0).arc_degrees, swing.arc_degrees) and is_equal_approx(build.shape(swing, &"combo", 0).reach, swing.reach), "Long after a dash it is a plain swing")
	build.take(boon(build, &"shockwave"))
	check(build.shape(moveset.combo[2], &"combo", 2).projectile != null and build.shape(moveset.combo[1], &"combo", 1).projectile == null, "Only the third swing sends a wave")
	build.take(boon(build, &"shockwave"))
	var wave_data: ProjectileData = boon(build, &"shockwave").effects[0].projectile
	check(is_equal_approx(build.shape(moveset.combo[2], &"combo", 2).projectile.distance, wave_data.distance + 100.0) and is_equal_approx(wave_data.distance, 340.0), "A higher rank sends the wave farther; the data is untouched")
	# The closing swing is the last of the weapon held: the hammer's second
	# takes what the sword's third does, so no boon is dead in her hand.
	var hammer: Moveset = load("res://data/movesets/hammer.tres")
	var maul := RunState.new(7).build
	maul.combo_length = hammer.combo.size()
	for id: StringName in [&"shockwave", &"crescent_cut", &"combo_mastery"]:
		maul.take(boon(maul, id))
	var closing := maul.shape(hammer.combo[1], &"combo", 1)
	var opening := maul.shape(hammer.combo[0], &"combo", 0)
	check(closing.projectile != null and closing.reach > hammer.combo[1].reach and closing.damage_scale > hammer.combo[1].damage_scale, "The hammer's second swing closes its combo: the wave, the reach and the weight are its")
	check(opening.projectile == null and is_equal_approx(opening.reach, hammer.combo[0].reach) and is_equal_approx(opening.damage_scale, hammer.combo[0].damage_scale), "Its first swing is left as it is")
	var blade := RunState.new(7).build
	blade.take(boon(blade, &"crescent_cut"))
	check(is_equal_approx(blade.shape(moveset.combo[2], &"combo", 2).arc_degrees, 360.0) and is_equal_approx(blade.shape(moveset.combo[1], &"combo", 1).arc_degrees, moveset.combo[1].arc_degrees), "The sword's third swing still closes its combo")

	# The motor: the skill, its cooldown, and a charge the build shortens.
	var motor := HeroMotor.new(load("res://data/hero/mio.tres"), moveset)
	var used := []
	motor.skill_used.connect(func(attack: AttackData): used.append(attack))
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.UP, false, false, false, true), FRAME)
	check(motor.state == HeroMotor.State.ATTACK and motor.combo_index == HeroMotor.SKILL and used.size() == 1, "Q lets the skill loose")
	check(is_equal_approx(motor.skill_cooldown_left, moveset.skill_cooldown), "The skill rests for its cooldown")
	for frame in 60:
		motor.step(HeroInput.new(), FRAME)
	motor.step(HeroInput.make(Vector2.ZERO, Vector2.UP, false, false, false, true), FRAME)
	check(used.size() == 1, "The skill cannot be used again while it rests")
	motor = HeroMotor.new(load("res://data/hero/mio.tres"), moveset)
	motor.charge_scale = 0.5
	for frame in roundi(moveset.charge_time * 0.5 / FRAME) + 2:
		motor.step(HeroInput.make(Vector2.ZERO, Vector2.RIGHT, frame == 0, true), FRAME)
	check(motor.charge_progress() == 1.0, "A charge shortened by the build is full sooner")

	# In a CombatArea: each boon at work.
	area = CombatArea.new()
	root.add_child(area)
	area.ground.build(Vector2i(40, 30), {})
	hero = area.spawn_hero(Vector2(20, 15) * AreaGround.CELL)
	hero.controlled = false
	run = RunState.new(3)
	hero.use_build(run.build)
	await process_frame
	var bare := hero.motor.shaper.call(moveset.combo[0], &"combo", 0, INF) as AttackData
	check(bare.inflicts.is_empty(), "A new run's build changes nothing")
	run.build.take(run.build.find(&"thunder_blade"))
	var target := still(Vector2(60, 0))
	await drive(HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), 0.15)
	check(target.has_status(Status.SHOCK), "A lightning blade's swing shocks its target")
	# Once its flinch is over it walks at its shocked pace.
	for frame in 40:
		await physics_frame
		target.step(FRAME)
	check(absf(target.walk.length() - target.speed * (1.0 - Status.SHOCK_SLOW)) < 1.0, "A shocked foe walks slower")
	# Its chain: a shocked foe's fall sends lightning to the foes near it.
	run.build.take(run.build.find(&"chain_lightning"))
	var near_a := still(Vector2(60, 140))
	var near_b := still(Vector2(160, 0))
	var far := still(Vector2(900, 0))
	await process_frame
	area.deal(target, DamageInfo.make(1000.0, Vector2.RIGHT))
	check(near_a.health.hp < sentinel.max_hp and near_b.health.hp < sentinel.max_hp, "Lightning chains from a shocked foe's fall to those near it")
	check(near_a.has_status(Status.SHOCK) and far.health.hp == sentinel.max_hp, "The chain shocks what it strikes and reaches no farther than its jumps")
	clear_foes()
	await drive(HeroInput.new(), 1.0)

	# Burn: ticks without a flinch, and a burning foe's fall bursts into fire.
	run.build.take(run.build.find(&"hellfire"))
	var burning := still(Vector2(70, 0))
	var beside := still(Vector2(110, 40))
	await drive(HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), 0.15)
	check(burning.has_status(Status.BURN), "Hellfire sets its target burning")
	var hp_before := burning.health.hp
	for frame in 40:
		await physics_frame
		burning.step(FRAME)
	check(burning.health.hp < hp_before and burning._stun_left <= 0.0, "A burn takes health over time without a flinch")
	beside.statuses.clear()
	beside.health = Combatant.new(1000)
	burning.apply_status(Status.BURN, 10.0)
	area.deal(burning, DamageInfo.make(1000.0, Vector2.RIGHT))
	check(beside.health.hp < 1000 and beside.has_status(Status.BURN), "A burning foe's fall bursts and spreads the fire")
	clear_foes()
	await drive(HeroInput.new(), 1.0)

	# The whirlwind after a dash.
	run.build.take(run.build.find(&"whirlwind"))
	# Where the dash down will end, a foe waits.
	var around := still(Vector2(40, hero.tuning.dash_distance + 20.0))
	var hp_around := around.health.hp
	await drive(HeroInput.make(Vector2.DOWN, Vector2.ZERO, false, false, true), 0.25)
	check(around.health.hp < hp_around, "A dash's end spins a blade around her")
	clear_foes()
	await drive(HeroInput.new(), 1.0)

	# The wave of the third swing reaches a foe out of the swing's reach.
	run.build.take(run.build.find(&"shockwave"))
	var distant := still(Vector2(260, 0))
	var hp_distant := distant.health.hp
	for swing_index in 3:
		await drive(HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), 0.14)
	await drive(HeroInput.new(), 0.6)
	check(distant.health.hp < hp_distant, "The third swing's wave strikes a foe far ahead")
	clear_foes()
	await drive(HeroInput.new(), 1.0)

	# The newer boons: a second swing that hits harder by rank, quicker steps
	# and skills, a blast when she is hurt, and health from a kill.
	var plain_second := hero.motor.shaper.call(moveset.combo[1], &"combo", 1, INF) as AttackData
	run.build.take(run.build.find(&"follow_up"))
	var heavier := hero.motor.shaper.call(moveset.combo[1], &"combo", 1, INF) as AttackData
	run.build.take(run.build.find(&"follow_up"))
	var heaviest := hero.motor.shaper.call(moveset.combo[1], &"combo", 1, INF) as AttackData
	check(is_equal_approx(heavier.damage_scale, plain_second.damage_scale * 1.35) and is_equal_approx(heaviest.damage_scale, plain_second.damage_scale * 1.55), "The follow-up's second swing hits harder, more by rank")
	run.build.take(run.build.find(&"gale_step"))
	run.build.take(run.build.find(&"keen_art"))
	await drive(HeroInput.new(), FRAME)
	check(is_equal_approx(hero.motor.speed_scale, 1.08) and is_equal_approx(hero.motor.cooldown_scale, 0.88), "The gale quickens her steps and the keen art her skills")
	run.build.take(run.build.find(&"riposte"))
	var close := still(Vector2(80, 0))
	var hp_close := close.health.hp
	hero.health.hp = hero.health.max_hp
	hero.receive(DamageInfo.make(5.0, Vector2.LEFT, 0.0, close))
	check(close.health.hp < hp_close, "Hurt, she throws the foes around her back with the riposte")
	# A foe felled by the riposte its own blow woke ends its attack there
	# (it had none left to finish, which once stopped its step with an error).
	# Once the riposte has rested from the blow before.
	await drive(HeroInput.new(), 2.3)
	var pouncer: FoeData = load("res://data/foes/dashing_rat.tres")
	var striker := area.spawn_foe(pouncer, hero.global_position + Vector2(24, 0))
	striker.set_physics_process(false)
	striker.health.hp = 1
	hero.health.hp = hero.health.max_hp
	striker.begin_attack(pouncer.attacks[0], Vector2.LEFT)
	var steps := 0
	while not striker.dying and steps < 240:
		striker.step(FRAME)
		steps += 1
	check(striker.dying and striker.attack == null and hero.health.hp < hero.health.max_hp, "A foe felled by the riposte its own blow woke ends its attack there")
	var feast := TriggerBoon.new()
	feast.action = TriggerBoon.Action.HEAL
	feast.heal = 3
	var wounded := hero.health.hp
	run.build._fire(feast, 2, null)
	check(hero.health.hp == mini(hero.health.max_hp, wounded + feast.heal_amount(2)) and feast.heal_amount(2) == 4, "A heal gives health back, more by rank")
	clear_foes()
	await drive(HeroInput.new(), 1.0)

	# Gems: a fall drops one; near her it flies in and brings a level.
	var levels := RunState.new(5)
	var gained := []
	area.gems.collected.connect(func(amount: int): gained.append(amount))
	var spot := hero.global_position + Vector2(400, 0)
	area.gems.drop(spot, 3)
	check(area.gems.hops[0] > 0.0 and area.gems.drifts[0].length() >= GemField.SPRAY_SPEED.x, "A dropped gem springs out of the foe")
	for frame in 60:
		area.gems.step(hero.global_position, FRAME)
	check(area.gems.count() == 1 and gained.is_empty() and area.gems.hops[0] == 0.0 and area.gems.drifts[0] == Vector2.ZERO, "It settles a little way off, beyond her pull, and stays put")
	check(area.gems.positions[0].distance_to(spot) > 5.0 and area.gems.positions[0].distance_to(spot) < 40.0, "It slid a short way")
	area.gems.drop(hero.global_position + Vector2(60, 0), 5)
	for frame in 30:
		area.gems.step(hero.global_position, FRAME)
	check(gained == [5] and area.gems.count() == 1, "A gem within her pull flies to her and is collected")
	var first_pitch := area.pickup_pitch()
	for pickup in 20:
		area._on_gem_collected(1)
	check(area.pickup_pitch() > first_pitch and is_equal_approx(area.pickup_pitch(), 1.0 + CombatArea.PICKUP_CHAIN_STEPS * CombatArea.PICKUP_PITCH_STEP), "Gems taken in a run climb in pitch, up to a ceiling")
	area._last_pickup -= CombatArea.PICKUP_CHAIN_GAP + 1
	area._on_gem_collected(1)
	check(area.pickup_pitch() == 1.0, "After a pause the run starts over")
	for index in GemField.MAX_GEMS + 20:
		area.gems.drop(Vector2(index, 0), 1)
	check(area.gems.count() == GemField.MAX_GEMS and area.gems.total() == 3 + GemField.MAX_GEMS + 20, "Past the cap, gems merge and none are lost")
	check(levels.gain(levels.progression.required_exp()) and levels.progression.pending_choices == 1, "Enough experience brings a level and a waiting choice")
	var picks := levels.next_offer()
	check(levels.choose(picks[0].id) and levels.progression.pending_choices == 0 and levels.build.rank(picks[0].id) == 1, "Choosing a card takes the boon and spends the choice")
	check(not levels.choose(picks[1].id), "Nothing is taken without a waiting choice")
	# The healing form answers a skill that lands, not one swung at the air,
	# once for each use; thirst halves what any healing gives.
	clear_foes()
	var mender := RunState.new(5)
	hero.use_build(mender.build)
	mender.build.take(mender.build.find(&"healing_form"))
	hero.health.hp = 50
	area.events.skill_used.emit(moveset.skill)
	check(hero.health.hp == 50, "A skill swung at the air heals nothing")
	var struck := still(Vector2(60, 0))
	struck.health = Combatant.new(1000)
	area.deal(struck, DamageInfo.make(1.0, Vector2.RIGHT, 0.0, hero))
	check(hero.health.hp == 52, "The skill landing on a foe gives health back")
	area.deal(struck, DamageInfo.make(1.0, Vector2.RIGHT, 0.0, hero))
	check(hero.health.hp == 52, "Once for each use of a skill")
	mender.build.step(6.0)
	hero.health.mending = mender.mending()
	area.events.skill_used.emit(moveset.skill)
	mender.build.step(BuildState.SKILL_HIT_TIME + 0.1)
	area.deal(struck, DamageInfo.make(1.0, Vector2.RIGHT, 0.0, hero))
	check(hero.health.hp == 52 and is_equal_approx(hero.health.mending, 1.0), "A blow landing long after the skill is not the skill's")
	mender.take_curse(&"thirst")
	hero.health.mending = mender.mending()
	area.events.skill_used.emit(moveset.skill)
	area.deal(struck, DamageInfo.make(1.0, Vector2.RIGHT, 0.0, hero))
	check(hero.health.hp == 53 and is_equal_approx(mender.mending(), RunState.THIRST), "Thirst halves what a healing gives")
	mender.hp = 10
	check(mender.heal(0.4, 100) == 20 and mender.hp == 30, "And what a heal between areas gives")
	area.hit_stop.release()
	await process_frame
	area.free()
	await process_frame

	# Giving a boon up (the shelf of memories) and giving it back; an offer
	# can leave out the boons named.
	var trading := BuildState.new(RunState.BOONS)
	var speed_boon := trading.find(&"blade_speed")
	trading.take(speed_boon)
	trading.take(speed_boon)
	check(trading.give_up(&"blade_speed") == 2 and trading.rank(&"blade_speed") == 0 and trading.give_up(&"blade_speed") == 0, "A boon is given up with all its ranks, and only once")
	trading.restore(&"blade_speed", 2)
	check(trading.rank(&"blade_speed") == 2, "And can be given back at its rank")
	var draw := RandomNumberGenerator.new()
	draw.seed = 3
	var left_out: Array[StringName] = [&"brute_force", &"gale_step"]
	var fair := true
	for attempt in 40:
		fair = fair and trading.offer(draw, 3, left_out).all(func(boon: BoonData): return not left_out.has(boon.id))
	check(fair, "An offer leaves out the boons it is told to")

	# The sandbox: a level pauses the world for the cards; a pick resumes it.
	var sandbox: CombatArea = load("res://world/areas/sandbox.tscn").instantiate()
	sandbox.seed_value = 8
	root.add_child(sandbox)
	await process_frame
	sandbox._on_gems(sandbox.run.progression.required_exp())
	await create_timer(BattleArea.LEAD_TIME + 0.05, true, false, true).timeout
	check(paused and sandbox.choosing(), "A level-up pauses the fight and shows the cards")
	sandbox.choice._select(0)
	check(not paused and not sandbox.choosing() and sandbox.run.build.owned().size() == 1, "Picking a card takes the boon and resumes the fight")
	sandbox.hit_stop.release()
	await process_frame
	sandbox.free()
	await process_frame
	check(RunState.new().build.owned().is_empty() and RunState.new().progression.level == 1, "A new run starts with no boons at level 1")
	print("Boon tests: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

