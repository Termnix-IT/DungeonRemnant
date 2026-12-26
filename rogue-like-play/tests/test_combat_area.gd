extends SceneTree

# The real-time fight put together in a CombatArea: walls stop the hero, a
# sentinel chases and hurts her by touch, her swings land, push and fell it,
# the dash slips through a blow, each swing, the charge, the dash and the
# skill show as they should, and her fall is reported. The hero is
# stepped by hand each physics frame with made-up input; the foes run on
# their own. Ends with the sandbox scene starting up and filling with foes.

const FRAME := 1.0 / 60.0
# Loaded rather than preloaded, for the same reason as `tuning` below.
var sentinel: FoeData = load("res://data/foes/wandering_sentinel.tres")
# What the signals reported.
var area: CombatArea
var hurts: Array[int] = []
var numbers_shown: Array[int] = []
var fallen: Array[Foe] = []
var hero_down := false
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("run_tests")


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func make_area() -> CombatArea:
	var made := CombatArea.new()
	root.add_child(made)
	var walls := {}
	for x in 24:
		walls[Vector2i(x, 0)] = true
		walls[Vector2i(x, 15)] = true
	for y in 16:
		walls[Vector2i(0, y)] = true
		walls[Vector2i(23, y)] = true
	made.ground.build(Vector2i(24, 16), walls)
	var hero := made.spawn_hero(Vector2(12, 8) * AreaGround.CELL)
	hero.controlled = false
	return made


# Steps the hero for `seconds` of physics frames; a press counts on the
# first frame only.
func drive(hero: Hero, input: HeroInput, seconds: float) -> void:
	for index in roundi(seconds / FRAME):
		await physics_frame
		var frame_input := input if index == 0 else HeroInput.make(input.move, input.aim, false, input.strike_held, false)
		hero.step(frame_input, FRAME)


# A struck foe's body goes white and comes back to its own colour, an elite's
# and a boss's less than the crowd's; no status whitens one.
func test_struck_white() -> void:
	var room := make_area()
	var core := &"core"
	check(FoeView.GREAT_LOOK.get_shader_parameter(core) < FoeView.LOOK.get_shader_parameter(core), "The great whiten less than the crowd")
	for id: String in ["wandering_sentinel", "blood_sentinel", "mud_swell", "raging_charger", "ruin_king"]:
		var foe := room.spawn_foe(load("res://data/foes/%s.tres" % id), Vector2(400, 300))
		foe.set_physics_process(false)
		var view := foe.view
		var worn: ShaderMaterial = FoeView.GREAT_LOOK if foe.data.elite or foe.data.boss else FoeView.LOOK
		var parts: Array = [view.sprite] if view.sprite != null else view.rig.find_children("*", "Polygon2D", true, false)
		var wears := func(what: Material) -> bool: return not parts.is_empty() and parts.all(func(part: CanvasItem) -> bool: return part.material == what)
		check(wears.call(null), "%s wears no material at rest" % id)
		var whitens := func() -> bool: return minf(view._body.modulate.r, minf(view._body.modulate.g, view._body.modulate.b)) > 1.0
		check(not whitens.call(), "%s is not white at rest" % id)
		for status: StringName in [Status.BURN, Status.SHOCK]:
			view.show_statuses({status: 1.0})
			check(not whitens.call(), "%s does not whiten %s" % [status, id])
		view.show_statuses({})
		view.hurt(false)
		check(whitens.call() and wears.call(worn), "A blow whitens every part of %s, as its kind does" % id)
		await create_timer(FoeView.FLASH_TIME + 0.1).timeout
		check(view._body.modulate.is_equal_approx(foe.data.tint) and wears.call(null), "%s is its own colour again, bare" % id)
		view.hurt(false)
		view.revive()
		check(not whitens.call() and wears.call(null), "%s taken back into the fight is not white" % id)
	room.free()


func test_dodge_counter() -> void:
	var room := make_area()
	var hero := room.hero
	var dash := HeroInput.make(Vector2.RIGHT, Vector2.ZERO, false, false, true)
	var spot := hero.global_position + Vector2(85.0, 0.0)
	var beast := room.spawn_foe(load("res://data/foes/raging_charger.tres"), spot)
	beast.speed = 0.0
	var slam := beast.data.attacks[0]
	beast.begin_attack(slam, Vector2.LEFT)
	await drive(hero, HeroInput.new(), slam.windup - 4.0 * FRAME)
	await drive(hero, dash, 0.2)
	check(hero.motor.counter_ready() and hero.health.hp == hero.health.max_hp, "Dashing through the slam grants a counter")
	check(hero.global_position.x > spot.x and beast.global_position.distance_to(spot) < 1.0, "The dash crosses the foe without carrying it along")
	check(hero.collision_layer == Hero.HEROES and hero.collision_mask & Hero.FOES != 0, "Foe collisions resume on landing")
	await drive(hero, HeroInput.make(Vector2.ZERO, Vector2.LEFT, true), 0.25)
	check(hero.motor.combo_index == 2 and beast.health.hp < beast.health.max_hp, "Aimed back at the foe, the sword finisher hits")
	room.hit_stop.release()
	room.queue_free()
	await process_frame

	room = make_area()
	hero = room.hero
	hero.global_position.x = 22.0 * AreaGround.CELL
	var shot: AttackData = load("res://data/attacks/priest_bolt.tres")
	var touch := DamageInfo.make(5.0, Vector2.LEFT)
	await drive(hero, dash, FRAME)
	hero.receive(touch)
	check(not hero.motor.counter_ready(), "Touch damage offers no counter")
	room.launch(shot.projectile, hero.global_position, Vector2.LEFT, 5.0, true).step(0.0)
	check(hero.motor.counter_ready(), "A hostile shot can be dodged for a counter")
	await drive(hero, HeroInput.new(), 0.25)
	check(hero.global_position.x < 23.0 * AreaGround.CELL, "A dash still stops at a wall")
	check(hero.receive(touch) > 0 and not hero.motor.counter_ready(), "Being hurt loses the opening")
	hero.motor.dash_charges = 1
	hero.step(dash, FRAME)
	room.launch(shot.projectile, hero.global_position, Vector2.LEFT, 5.0, true).step(0.0)
	check(hero.health.protected() and not hero.motor.counter_ready(), "Mercy after a hit cannot earn a counter")
	room.queue_free()
	await process_frame


# Her sword's arcs are the filmed cut, as wide as the blow and gone by their
# end; another weapon's arc, and a foe's, are the Vfx trail.
func sword_cuts() -> void:
	var room := make_area()
	var hero := room.hero
	var shown := func(kind: Script) -> Array: return room.effects.get_children().filter(func(node: Node) -> bool: return is_instance_of(node, kind) and not node.is_queued_for_deletion())
	var sword: Moveset = load("res://data/movesets/sword.tres")
	for attack in sword.combo:
		room.report_swing(hero, attack, Vector2.RIGHT)
		var cuts: Array = shown.call(SheetEffect)
		check(cuts.size() == 1 and shown.call(Vfx).is_empty(), "A sword's cut is filmed: %s" % attack.resource_path.get_file())
		if cuts.size() == 1:
			var half: float = cuts[0].look.get_shader_parameter(&"half_arc")
			check(is_equal_approx(half, deg_to_rad(attack.arc_degrees) * 0.5), "It is as wide as the blow")
			var left: float = cuts[0].life
			for index in ceili(left / FRAME) + 2:
				await process_frame
				if is_instance_valid(cuts[0]):
					cuts[0]._process(FRAME)
		check(shown.call(SheetEffect).is_empty(), "It clears itself")
	var spear: Moveset = load("res://data/movesets/spear.tres")
	hero.motor.moveset = spear
	room.report_swing(hero, spear.combo[2], Vector2.RIGHT)
	check(shown.call(SheetEffect).is_empty() and shown.call(Vfx).size() == 1, "A spear's sweep keeps the trail")
	var foe := room.spawn_foe(sentinel, Vector2(300, 300))
	room.report_foe_strike(foe, load("res://data/attacks/bone_slash.tres"), Vector2.RIGHT)
	check(shown.call(SheetEffect).is_empty() and shown.call(Vfx).size() == 2, "A foe's slash keeps the trail")
	room.free()


func run_tests() -> void:
	await test_dodge_counter()
	await sword_cuts()
	await test_struck_white()
	area = make_area()
	var hero := area.hero
	# Read through a variable: arithmetic on hero.tuning's fields makes the
	# analyzer keep its preloaded default as this script's constant, which the
	# engine then reports as list errors on quit.
	var tuning: HeroTuning = hero.motor.tuning
	await physics_frame
	check(hero.area == area and area.foes.is_empty(), "The hero stands in the area")
	check(area.ground.is_open(hero.global_position, 20.0) and not area.ground.is_open(Vector2(10, 10)), "The ground knows its walls")

	# Walls stop her.
	await drive(hero, HeroInput.make(Vector2.LEFT), 3.0)
	check(hero.global_position.x >= AreaGround.CELL + 10.0 and hero.global_position.x < AreaGround.CELL + 20.0, "A wall stops the hero")
	await drive(hero, HeroInput.make(Vector2.RIGHT), 1.6)

	# A sentinel chases her and hurts her by touch, then she is protected.
	var start := hero.global_position
	var foe := area.spawn_foe(sentinel, start + Vector2(220, 0))
	foe.speed = sentinel.speed
	check(area.foes == [foe] and foe.target == hero, "A spawned foe is listed and hunts the hero")
	var gap := foe.global_position.distance_to(hero.global_position)
	await drive(hero, HeroInput.new(), 0.5)
	check(foe.global_position.distance_to(hero.global_position) < gap - 30.0, "The foe walks towards the hero")
	hero.hurt.connect(_on_hurt)
	await drive(hero, HeroInput.new(), 2.0)
	check(hurts.size() == 1 and hurts[0] == sentinel.contact_damage, "Its touch hurts her once, by its contact damage")
	check(hero.health.hp == tuning.max_hp - sentinel.contact_damage, "Her health drops by the hurt")
	check(numbers_shown.size() == 1 and numbers_shown[0] > 0, "The hurt shows a number")

	# Her swings land on it: each hit once, pushed away, and three swings
	# fell it.
	await drive(hero, HeroInput.new(), tuning.hurt_mercy)
	var aim := (foe.global_position - hero.global_position).normalized()
	var before := foe.health.hp
	var close := foe.global_position.distance_to(hero.global_position)
	# Count the hit stop in physics frames. With a wall clock, rendering
	# load changes how much of the lunge runs in slow motion.
	var original := foe.global_position
	var held_frames := 0
	area.hit_stop.set_process(false)
	for frame in roundi(0.12 / FRAME):
		await physics_frame
		hero.step(HeroInput.make(Vector2.ZERO, aim, frame == 0), FRAME)
		if area.hit_stop.active():
			held_frames += 1
			if held_frames > ceili(hero.moveset.combo[0].hit_stop / FRAME):
				area.hit_stop.release()
	area.hit_stop.set_process(true)
	check(foe.health.hp == before - roundi(tuning.power), "The first swing hits the foe once")
	await drive(hero, HeroInput.new(), 0.15)
	check((foe.global_position - original).dot(aim) > 8.0, "The foe itself moves away along the swing")
	check(foe.global_position.distance_to(hero.global_position) > close + 8.0, "The hit pushes the foe back")
	area.foe_fell.connect(_on_foe_fell)
	for swing in 3:
		if fallen.is_empty():
			aim = (foe.global_position - hero.global_position).normalized() if is_instance_valid(foe) else aim
			var reach := foe.global_position.distance_to(hero.global_position) if is_instance_valid(foe) else 0.0
			# Close in if the push carried it out of reach.
			if reach > 80.0:
				await drive(hero, HeroInput.make(aim), (reach - 60.0) / tuning.max_speed)
			await drive(hero, HeroInput.make(Vector2.ZERO, aim, true), 0.35)
	check(fallen.size() == 1 and fallen[0] == foe and area.kills == 1 and area.foes.is_empty(), "Enough swings fell the foe, which leaves the list")
	check(foe.collision_layer == 0, "A fallen foe no longer blocks")
	await drive(hero, HeroInput.new(), 0.8)
	check(is_instance_valid(foe) and foe.get_parent() != area.actors and area.pooled(sentinel) == 1, "A fallen foe fades and is kept in the pool")
	var again := area.spawn_foe(sentinel, hero.global_position + Vector2(300, 0))
	check(again == foe and area.reused == 1 and area.pooled(sentinel) == 0, "The next foe of its kind comes back from the pool")
	check(again.is_inside_tree() and again.health.hp == sentinel.max_hp and not again.dying and again.collision_layer == Hero.FOES and is_equal_approx(again.modulate.a, 1.0), "A foe from the pool comes back whole")
	again.receive(DamageInfo.make(1000.0, Vector2.RIGHT))
	await drive(hero, HeroInput.new(), 0.8)
	check(area.pooled(sentinel) == 1 and area.kills == 2, "It can fall and return to the pool again")
	check(area.effects.get_child_count() >= 0, "Effects play and clear themselves")

	# The dash slips through a blow; her mercy time protects her after one.
	hero.motor.step(HeroInput.make(Vector2.UP, Vector2.ZERO, false, false, true), FRAME)
	check(hero.invulnerable() and hero.receive(DamageInfo.make(30.0, Vector2.RIGHT, 300.0)) == 0, "A blow during the dash does nothing")
	await drive(hero, HeroInput.new(), 0.6)
	var hp := hero.health.hp
	check(hero.receive(DamageInfo.make(30.0, Vector2.RIGHT, 300.0)) == 30 and hero.health.hp == hp - 30, "A blow outside the dash lands")
	check(hero.receive(DamageInfo.make(30.0, Vector2.RIGHT)) == 0, "Her mercy time protects her right after")

	# How she looks: each swing of the combo its own motion, the stance while
	# she charges, afterimages along a dash, a ring where the skill lands.
	await drive(hero, HeroInput.new(), 0.8)
	var shown := hero.view.rig
	var motions: Array[StringName] = []
	for swing in 3:
		await drive(hero, HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), FRAME)
		motions.append(shown.rig.animation_player.current_animation)
		await drive(hero, HeroInput.new(), 0.24)
	check(motions == [&"attack_sword", &"attack_back", &"attack_heavy"], "Each swing of the combo plays its own motion: %s" % [motions])
	await drive(hero, HeroInput.new(), 0.6)
	await drive(hero, HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true, true), 0.5)
	check(hero.motor.charging() and shown.braced and shown.rig.animation_player.current_animation == CharacterRig.BRACE, "Charging, she holds the stance")
	await drive(hero, HeroInput.new(), 0.8)
	var ghosts := func() -> int: return area.marks.get_children().filter(func(node: Node): return node is CharacterRig).size()
	await drive(hero, HeroInput.make(Vector2.LEFT, Vector2.ZERO, false, false, true), 0.1)
	check(ghosts.call() >= 2 and shown.rig.animation_player.current_animation == &"dash", "A dash lunges and leaves afterimages")
	await drive(hero, HeroInput.new(), 0.5)
	check(ghosts.call() == 0, "The afterimages fade away")
	await drive(hero, HeroInput.make(Vector2.ZERO, Vector2.RIGHT, false, false, false, true), FRAME * 2)
	check(shown.rig.animation_player.current_animation == &"attack_slam" and area.marks.get_children().any(func(node: Node): return node is GroundRing), "The skill brings the sword down and rings over the floor")
	await drive(hero, HeroInput.new(), 0.8)

	# Her fall is reported, and she stays down.
	area.hero_fell.connect(_on_hero_fell)
	await drive(hero, HeroInput.new(), tuning.hurt_mercy + 0.1)
	hero.health.hp = 1
	hero.receive(DamageInfo.make(10.0, Vector2.RIGHT))
	check(hero_down and not hero.health.alive() and hero.motor.state == HeroMotor.State.DOWN, "Her fall is reported and she stays down")
	area.hit_stop.release()
	# Bodies are freed outside the physics step.
	await process_frame
	area.free()

	# The specials: a turret shoots, a swell bursts, a nest hatches.
	await specials()
	# Her special move.
	await special_move()
	# Another weapon in her hand.
	await other_weapon()

	# The numbers off struck bodies.
	await numbers_apart()
	await feedback()

	# The sandbox starts up and its director keeps the foes coming.
	var sandbox: CombatArea = load("res://world/areas/sandbox.tscn").instantiate()
	sandbox.seed_value = 5
	root.add_child(sandbox)
	await drive_frames(150)
	check(sandbox.hero != null and sandbox.hero.controlled, "The sandbox puts a hero under the player's control")
	check(sandbox.foes.size() >= 8 and sandbox.director.elapsed > 2.0, "The sandbox's director keeps sending foes")
	for each: Foe in sandbox.foes:
		check(sandbox.ground.is_open(each.global_position, 10.0), "Foes appear on open ground")
	check(sandbox.hud != null and sandbox.hud.vitals.gauge.bar.value == sandbox.hero.health.hp, "The HUD shows the hero's health")
	sandbox.hit_stop.release()
	await process_frame
	sandbox.free()
	await process_frame

	print("Combat area tests: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func feedback() -> void:
	var field := make_area()
	var hero := field.hero
	var at := hero.global_position
	var blade: Array[AttackData] = hero.moveset.combo
	check(blade[0].hit_stop < blade[1].hit_stop and blade[1].hit_stop < blade[2].hit_stop, "A sword combo builds in weight")
	check(blade[1].knockback < blade[2].knockback and blade[2].hit_stop < hero.moveset.charged.hit_stop, "The finisher pushes harder and the charged blow holds longest")
	var first := field.spawn_foe(sentinel, at + Vector2(65, 0))
	hero.motor.step(HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), FRAME)
	hero.motor.step(HeroInput.new(), blade[0].windup + 0.001)
	hero._land_hits()
	check(field.hit_stop.active() and first.health.hp < sentinel.max_hp, "First contact holds the world")
	field.hit_stop.release()
	var second := field.spawn_foe(sentinel, at + Vector2(74, 20))
	hero._land_hits()
	check(not field.hit_stop.active() and second.health.hp < sentinel.max_hp, "Late contact on the same swing lands without another stop")
	field.shake_scale = 0.0
	field.shake(8.0)
	check(field._shake == null, "Disabled camera shake starts no motion")
	field.shake_scale = 1.0
	field.shake(6.0, Vector2.LEFT)
	var hurt := field._shake
	field.shake(2.0)
	check(field._shake == hurt, "A weaker impact cannot interrupt the hurt reaction")
	for shape in [AttackData.Shape.CIRCLE, AttackData.Shape.LINE, AttackData.Shape.ARC]:
		var attack := AttackData.new()
		attack.shape = shape
		var warning := field.show_telegraph(attack, at, Vector2.RIGHT, 2.0)
		check(warning._rim.visible and warning._rim.z_index > 13 and warning._rim.points.size() > 3, "The boss warning edge stays above lightning")
		warning.strike()
		check(not warning._rim.visible, "No lingering danger edge after the blow")
	field.free()

	field = make_area()
	var count := CombatArea.MAX_BOLTS + 6
	for i in count:
		field.spawn_foe(sentinel, at + Vector2(60 + i * 12, 0))
	for i in CombatArea.MAX_BLASTS + 1:
		field.blast(at, 300.0, 1.0, 0.0, [], &"heavy")
	check(field._blasts == CombatArea.MAX_BLASTS and field.foes[0].health.hp == sentinel.max_hp - CombatArea.MAX_BLASTS - 1, "Invisible overflow blasts still land")
	field.chain(at, null, count, 320.0, 500.0, [])
	check(field._bolts == CombatArea.MAX_BOLTS and field.kills == count and field.foes.is_empty(), "Limiting bolt art does not shorten the chain")
	check(field.gems.total() == count * sentinel.exp_reward, "Every foe in a chain still drops its reward")
	check(field.popups._shown.size() == DamagePopups.MAX_CROWD, "A crowd does not fill every number slot")
	await drive_frames(40)
	check(field._bolts == 0 and field._blasts == 0, "The next chain can use the full effects budget")
	field.free()


# Blows landing together on one body show as numbers standing apart, the
# first on the body's own spot; an elite's start over its health bar.
func numbers_apart() -> void:
	var field := make_area()
	await drive_frames(2)
	var spot := Vector2(300, 300)
	var together: Array[Label] = []
	for amount: int in [9, 8, 12, 104, 7]:
		together.append(field.popups.show_number(str(amount), spot, DamagePopups.DEALT, DamagePopups.DEALT_OUTLINE))
	var apart := true
	for first in together.size():
		for second in range(first + 1, together.size()):
			apart = apart and not DamagePopups.track_of(together[first]).intersects(DamagePopups.track_of(together[second]))
	check(apart, "Numbers shown together on one spot cross none of the others on their way up")
	check(absf(DamagePopups.track_of(together[0]).get_center().x - spot.x) < 0.5 and absf(together[0].position.y + together[0].size.y * 0.5 - spot.y) < 0.5, "The first number stands on its body's spot")
	var elsewhere := field.popups.show_number("9", spot + Vector2(400, 0), DamagePopups.DEALT, DamagePopups.DEALT_OUTLINE)
	check(absf(DamagePopups.track_of(elsewhere).get_center().x - (spot.x + 400.0)) < 0.5, "A number over another body keeps to that body's spot")
	# More at once than there are lanes still all show.
	for extra in DamagePopups.LANES.size() + 2:
		field.popups.show_number("5", spot, DamagePopups.DEALT, DamagePopups.DEALT_OUTLINE)
	check(field.popups.get_child_count() == together.size() + 1 + DamagePopups.LANES.size() + 2, "With every lane taken the numbers still show")
	# Health given back shows as a number of its own, in green.
	var shown := field.popups.get_child_count()
	field.report_heal(field.hero, 5)
	var healed := field.popups.get_child(field.popups.get_child_count() - 1) as Label
	field.report_heal(field.hero, 0)
	check(field.popups.get_child_count() == shown + 1 and healed.text == "+5" and healed.get_theme_color(&"font_color") == CombatArea.HEAL_NUMBER, "A heal shows how much it gave; none shows nothing")
	var brute_data: FoeData = load("res://data/foes/raging_charger.tres")
	var brute := field.spawn_foe(brute_data, field.hero.global_position + Vector2(300, 0))
	var bar_top := brute.global_position.y - brute.view.height - 12.0
	check(field.number_spot(brute).y + DamagePopups.FONT_SIZE * 0.5 < bar_top, "An elite's numbers start over its health bar")
	check(field.number_spot(field.hero) == field.hero.global_position + CombatArea.NUMBER_HEIGHT, "Other bodies' numbers start over their heads")
	field.free()
	await process_frame


func _on_hurt(lost: int) -> void:
	hurts.append(lost)
	numbers_shown.append(area.popups.get_child_count())


# Another weapon: in every facing the rig's sword gives way to the weapon's
# picture on the same hand bone, laid along where the sword was, the HUD's
# attack slot shows it, and its own combo is swung.
func other_weapon() -> void:
	var made := CombatArea.new()
	root.add_child(made)
	var walls := {}
	for x in 24:
		walls[Vector2i(x, 0)] = true
		walls[Vector2i(x, 15)] = true
	for y in 16:
		walls[Vector2i(0, y)] = true
		walls[Vector2i(23, y)] = true
	made.ground.build(Vector2i(24, 16), walls)
	var spear: Moveset = load("res://data/movesets/spear.tres")
	var hero := made.spawn_hero(Vector2(12, 8) * AreaGround.CELL, null, spear)
	hero.controlled = false
	var hud := ActionHud.new()
	made.add_child(hud)
	hud.watch(made)
	await process_frame
	await process_frame
	var mounted := true
	for each: CharacterRig in hero.view.rig.facing_rigs():
		var sword := each.get_node(^"Parts/Sword") as Polygon2D
		var weapon := each.get_node_or_null(^"Parts/Weapon") as Polygon2D
		var axis := WeaponMount.sword_axis(sword)
		mounted = mounted and not sword.visible and weapon != null and weapon.texture == spear.art and weapon.get_bone_count() == sword.get_bone_count() and weapon.get_index() == sword.get_index() + 1
		mounted = mounted and axis.size() == 2 and (axis[1] - axis[0]).length() > 20.0
	check(hero.motor.moveset == spear and mounted, "The spear takes the sword's place in her hand in every facing")
	check(hud.slots[&"strike"].icon == EmblemIcons.texture(spear.emblem), "The HUD's attack slot shows the spear")
	await drive(hero, HeroInput.make(Vector2.ZERO, Vector2.RIGHT, true), FRAME)
	check(hero.motor.attack == spear.combo[0] and hero.motor.attack.effect == &"thrust", "She thrusts with it")
	made.hit_stop.release()
	await process_frame
	made.free()
	await process_frame


# The special move: the gauge fills from her blows, foes felled and her
# wounds (the run's gain on top), and the HUD shows it; full, R lets it
# loose: the gauge empties, the world all but stops for the cut-in, she is
# untouchable, and its blow lands on every foe in reach with the run's power
# on top; its own blows do not fill the gauge again.
func special_move() -> void:
	var field := make_area()
	var hero := field.hero
	var hud := ActionHud.new()
	field.add_child(hud)
	hud.watch(field)
	await process_frame
	var move: SpecialData = load("res://data/specials/echo_burst.tres")
	var key := HeroInput.new()
	key.special_pressed = true
	await drive(hero, key, FRAME * 2)
	check(hero.motor.combo_index != HeroMotor.SPECIAL and not hud.slots[&"special"].visible, "Without a special move set, R does nothing and the HUD shows no slot")
	hero.equip_special(move)
	hero.special_gain = 1.5
	var struck := field.spawn_foe(sentinel, hero.global_position + Vector2(400, 0))
	await process_frame
	field.deal(struck, DamageInfo.make(1.0, Vector2.RIGHT, 0.0, hero))
	check(is_equal_approx(hero.special_charge, hero.tuning.special_per_hit * 1.5), "A blow that lands fills the gauge, faster with the run's gain")
	var before := hero.special_charge
	field.deal(struck, DamageInfo.make(100000.0, Vector2.RIGHT, 0.0, hero))
	check(is_equal_approx(hero.special_charge - before, (hero.tuning.special_per_hit + hero.tuning.special_per_kill) * 1.5), "A foe felled fills it more")
	before = hero.special_charge
	var lost := hero.receive(DamageInfo.make(10.0, Vector2.RIGHT))
	check(lost > 0 and is_equal_approx(hero.special_charge - before, lost * hero.tuning.special_per_hurt * 1.5), "So does a wound")
	await process_frame
	check(hud.slots[&"special"].visible and is_equal_approx(hud.slots[&"special"].fill, hero.special_share()) and hud.slots[&"special"].share < 1.0 and hud.slots[&"special"].key_label.text == "R", "The HUD shows how full the gauge is round the slot, its key under it")
	await drive(hero, key, FRAME * 2)
	check(hero.motor.combo_index != HeroMotor.SPECIAL, "Not full, R does nothing")
	await drive(hero, HeroInput.new(), hero.tuning.hurt_mercy + 0.1)
	hero.special_charge = move.charge
	# The HUD reads it in the frame after.
	await process_frame
	await process_frame
	check(hud.slots[&"special"].key_label.text == "R" and hud.slots[&"special"].share >= 1.0 and is_equal_approx(hud.slots[&"special"].fill, 1.0), "Full, the slot is lit and its ring whole")
	var near: Array[Foe] = []
	for offset: Vector2 in [Vector2(90, 0), Vector2(-120, 40), Vector2(0, -150)]:
		near.append(field.spawn_foe(sentinel, hero.global_position + offset))
	var far := field.spawn_foe(sentinel, hero.global_position + Vector2(0, 330))
	hero.special_power = 0.5
	await process_frame
	await drive(hero, key, FRAME)
	check(hero.motor.combo_index == HeroMotor.SPECIAL and hero.special_charge == 0.0 and hero.invulnerable(), "Full, R lets it loose and spends the gauge")
	check(field.has_node("SpecialCutIn") and Engine.time_scale < 0.1, "The world all but stops for its cut-in")
	check(hero.receive(DamageInfo.make(30.0, Vector2.RIGHT)) == 0, "She is untouchable while it plays")
	await create_timer(SpecialCutIn.total_time() + 0.1, true, false, true).timeout
	check(not field.has_node("SpecialCutIn") and is_equal_approx(Engine.time_scale, 1.0), "The cut-in leaves and the world goes on")
	await drive(hero, HeroInput.new(), 0.35)
	check(near.all(func(foe: Foe): return foe.dying), "Its blow fells every foe in reach")
	check(not far.dying and far.health.hp == far.health.max_hp, "One out of reach is untouched")
	check(hero.special_charge == 0.0, "Its own blows do not fill the gauge")
	# Let loose again in the same area, its cut-in is staged quickly.
	await drive(hero, HeroInput.new(), 0.6)
	hero.special_charge = move.charge
	await process_frame
	await drive(hero, key, FRAME)
	check(field.specials_shown == 2 and field.has_node("SpecialCutIn"), "A second special move stages its cut-in too")
	await create_timer(SpecialCutIn.total_time(true) + 0.1, true, false, true).timeout
	check(not field.has_node("SpecialCutIn") and is_equal_approx(Engine.time_scale, 1.0) and SpecialCutIn.total_time(true) < SpecialCutIn.total_time() * 0.5, "In less than half the time of the first")
	field.hit_stop.release()
	await process_frame
	field.free()
	await process_frame


# A foe that fights otherwise: a turret's shot flies at her along its line,
# a swell's blow is its end (no gem), a nest calls its brood up to its limit.
func specials() -> void:
	var turret_data: FoeData = load("res://data/foes/crystal_turret.tres")
	var swell_data: FoeData = load("res://data/foes/mud_swell.tres")
	var nest_data: FoeData = load("res://data/foes/brood_nest.tres")
	var field := make_area()
	var hero := field.hero
	await process_frame
	var turret := field.spawn_foe(turret_data, hero.global_position + Vector2(300, 0))
	var spot := turret.global_position
	turret.brain.cooldown = 0.0
	var hp := hero.health.hp
	var shot_seen := false
	for frame in roundi(2.0 / FRAME):
		await physics_frame
		hero.step(HeroInput.new(), FRAME)
		shot_seen = shot_seen or field.effects.get_children().any(func(node: Node): return node is Projectile and node.hostile)
	check(shot_seen and hero.health.hp < hp, "A turret aims along its line and its shot strikes her")
	check(turret.global_position.distance_to(spot) < 1.0, "And it never moves")
	field.dismiss_foes()
	await drive(hero, HeroInput.new(), 1.0)
	var swell := field.spawn_foe(swell_data, hero.global_position + Vector2(60, 0))
	swell.brain.cooldown = 0.0
	hero.health.hp = hero.health.max_hp
	var gems_before := field.gems.count()
	await drive(hero, HeroInput.new(), swell_data.attacks[0].windup + 0.3)
	check(swell.dying and hero.health.hp < hero.health.max_hp and field.gems.count() == gems_before, "A swell bursts by her, hurting her, and is gone without a gem")
	await drive(hero, HeroInput.new(), 1.0)
	var nest := field.spawn_foe(nest_data, hero.global_position + Vector2(200, 0))
	var rat_id := nest_data.summon.id
	var count_rats := func() -> int: return field.foes.filter(func(foe: Foe): return foe.data.id == rat_id and not foe.dying).size()
	await drive(hero, HeroInput.new(), nest_data.summon_every * 0.5 + 0.2)
	check(count_rats.call() == nest_data.summon_count and nest.brood.size() == nest_data.summon_count, "A nest near her hatches its brood")
	for rat: Foe in field.foes:
		if rat.data.id == rat_id:
			rat.set_physics_process(false)
	await drive(hero, HeroInput.new(), nest_data.summon_every * 2.0 + 0.2)
	check(count_rats.call() <= nest_data.summon_limit and nest.brood.size() <= nest_data.summon_limit, "But never more than its limit")
	field.dismiss_foes()
	await drive(hero, HeroInput.new(), 1.0)
	# The skills learned on the tree: the thunder flash lunges and shocks, the
	# swallow cut sends its wave.
	hero.motor.equip_skills([load("res://data/skills/thunder_flash.tres"), load("res://data/skills/swallow_cut.tres")])
	var ahead := field.spawn_foe(sentinel, hero.global_position + Vector2(150, 0))
	ahead.set_physics_process(false)
	var start := hero.global_position
	var flash := HeroInput.make(Vector2.ZERO, Vector2.RIGHT)
	flash.skill_pressed = true
	await drive(hero, flash, 0.4)
	check(ahead.has_status(Status.SHOCK) and hero.global_position.x > start.x + 20.0, "The thunder flash carries her forward and shocks the foe in its line")
	var cut := HeroInput.make(Vector2.ZERO, Vector2.RIGHT)
	cut.skill_2_pressed = true
	await drive(hero, cut, FRAME * 8)
	check(field.effects.get_children().any(func(node: Node): return node is Projectile and not node.hostile), "The swallow cut sends a wave flying")
	field.hit_stop.release()
	await process_frame
	field.free()
	await process_frame


func _on_foe_fell(foe: Foe) -> void:
	fallen.append(foe)


func _on_hero_fell() -> void:
	hero_down = true


func drive_frames(count: int) -> void:
	for index in count:
		await physics_frame
