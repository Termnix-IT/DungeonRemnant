class_name CombatArea
extends Node2D

# A battlefield of the real-time fight. It holds the ground, the hero and
# the foes (its `foes` list is what her swings are measured against), the
# hit stop and the camera, and shows what the fight reports: the swing's
# painted effect, the foes' warnings on the floor, the numbers, the shake
# and the sounds. A fallen foe is kept in a pool, out of the world, and
# brought back for the next spawn of its kind, and drops experience gems
# (GemField). Blows other than the hero's swing go through deal() as hers
# do: waves (launch), blasts and chained lightning (a build's triggers),
# burns. What happens is told on `events` (CombatEvents). The open field,
# the arena and the boss hall build on it.

signal hero_fell
signal foe_fell(foe: Foe)

const HERO_SCENE := preload("res://actors/hero/hero.tscn")
const FOE_SCENE := preload("res://actors/foes/foe.tscn")
const StrikeEffect := preload("res://combat/strike_effect.gd")
const CAMERA_ZOOM := 1.3
const CAMERA_LEAD := Vector2(0, -24)
const CAMERA_SMOOTHING := 9.0
const SHAKE_PATTERN: Array[Vector2] = [Vector2(1, -0.6), Vector2(-0.8, 0.5), Vector2(0.45, 0.3), Vector2.ZERO]
const SHAKE_STEP_TIME := 0.035
const HEAVY_SHAKE := 3.0
const HURT_SHAKE := 6.0
const HURT_STOP := 0.05
# A blow pushing this hard (world px/s) is a heavy one and shakes the view.
const HEAVY_KNOCKBACK := 400.0
# How high on a body its effects and numbers show.
const BODY_MIDDLE := Vector2(0, -26)
const NUMBER_HEIGHT := Vector2(0, -58)
# An elite's numbers start this far above the top of its picture: past its
# health bar, with room for the digits.
const ELITE_NUMBER_RISE := 28.0
# Hit, death and pickup sounds closer together than this (ms) are one sound,
# so a crowd struck at once does not use up every voice.
const HIT_SOUND_GAP := 45
const DEATH_SOUND_GAP := 70
const PICKUP_SOUND_GAP := 60
# Pickups within this many msec of the last make a run, each a step higher, up to the steps.
const PICKUP_CHAIN_GAP := 450
const PICKUP_PITCH_STEP := 0.04
const PICKUP_CHAIN_STEPS := 12
# A swing's sound by its painted effect.
const SWING_SOUNDS := {&"slash": &"slash", &"heavy": &"heavy", &"magic": &"magic", &"thrust": &"thrust"}
# The dust kicked up where a dash starts, as a share of the smoke's size.
const DASH_DUST := 0.42
# Painted effects of a kind shown at once, at most: past this a crowd's hits
# and falls add no more, so the hero is never buried in smoke.
const EFFECT_CAPS := {&"hit": 8, &"death": 6}
# Budget the pictures of a chain, never its damage or events.
const MAX_BOLTS := 10
const MAX_BLASTS := 4
const CLEAVE_KILLS := 3
const DEATH_SCALE := 0.9
const HEAL_NUMBER := Color("9fe8b4")
const HEAL_OUTLINE := Color("06220f")
const BURN_NUMBER := Color("ffa45c")
const BURN_OUTLINE := Color("2a1004")
const LIGHTNING := Color(0.7, 0.88, 1.0)
# The flash where lightning strikes a foe (world px across).
const LIGHTNING_BURST := 70.0
# A special move: the world nearly stops for its cut-in, and its landing
# shakes the screen and flashes it white.
const SPECIAL_SLOW := 0.04
const SPECIAL_SHAKE := 8.0
const SPECIAL_FLASH := Color(1.0, 0.97, 0.9, 0.26)
const SPECIAL_FLASH_TIME := 0.3
# The light a blow throws on the floor, by its painted effect.
# The sparks off a blow that lands (a heavy one throws more) and off her
# when she is struck, and the motes that rise out of a foe that falls.
const HIT_SPARKS := 5
const HEAVY_SPARKS := 12
const FALL_MOTES := 7
# She kicks up dust every this many world px she runs, of this colour.
const TREAD := 38.0
const DUST := Color(0.62, 0.58, 0.5, 0.5)
const SPARK_COLOUR := Color(1.0, 0.86, 0.6)
# A foe's blow is struck in the red of its warning.
const HOSTILE_TINT := Color(1.0, 0.4, 0.3)
# How many crowd foes' blows are drawn within FOE_STRIKE_TIME of each other.
const FOE_STRIKES_SHOWN := 8
const FOE_STRIKE_TIME := 0.3
const HURT_COLOUR := Color(1.0, 0.36, 0.28)
# The burst where she is struck (world px across).
const HURT_BURST := 96.0
const FLASH_TINTS := {
	&"slash": Color(1.0, 0.92, 0.72),
	&"thrust": Color(1.0, 0.92, 0.72),
	&"heavy": Color(1.0, 0.74, 0.42),
	&"magic": Color(0.62, 0.72, 1.0),
	&"flame": Color(1.0, 0.56, 0.26),
}

var ground: AreaGround
# The foes' warnings: over the ground, under the actors.
var marks: Node2D
var actors: Node2D
var effects: Node2D
# The small lights that fly off blows, falls and gains.
var sparks: SparkField
# Which way the next blade's trail is swept (1 or -1): they alternate.
var _swing_turn := 1.0
var _foe_strikes := 0
# Where she last kicked up dust.
var _trod_at := Vector2.ZERO
var popups: DamagePopups
# How many special moves this area has staged (the first gets the cut-in in
# full).
var specials_shown := 0
var gems: GemField
var events: CombatEvents
var hit_stop: HitStop
var camera: Camera2D
# The camera stays where it is put (a boss's entrance moves it) instead of following her.
var camera_held := false
var hero: Hero
var foes: Array[Foe] = []
var kills := 0
var shake_scale := 1.0
# Spawns since the area opened, and foes brought back from the pool.
var spawned := 0
var reused := 0
# The foes that came into the area, by FoeData.id (for the encyclopedia).
var met: Dictionary = {}
# A difficulty step's hold on the foes it brings in: their health this many
# times their data's, and a boss's second phase this much sooner.
var foe_hp := 1.0
var boss_rage := 0.0
var _shake: Tween
var _shake_strength := 0.0
var _bolts := 0
var _blasts := 0
var _hit_count := 0
var _heavy_hit := false
var _fall_count := 0
var _elite_fell := false
var _last_hit_sound := -HIT_SOUND_GAP
var _last_death_sound := -DEATH_SOUND_GAP
var _last_pickup_sound := -PICKUP_SOUND_GAP
# How many pickups in the current run, and when the last came.
var pickup_chain := 0
var _last_pickup := -PICKUP_CHAIN_GAP
var _effects_shown: Dictionary = {}
# Retired foes by their FoeData, kept under a node that neither processes
# nor collides.
var _pool: Dictionary = {}
var _pool_holder: Node


func _ready() -> void:
	ground = AreaGround.new()
	ground.name = "Ground"
	add_child(ground)
	marks = Node2D.new()
	marks.name = "Marks"
	marks.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(marks)
	gems = GemField.new()
	gems.name = "Gems"
	gems.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(gems)
	actors = Node2D.new()
	actors.name = "Actors"
	actors.y_sort_enabled = true
	actors.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(actors)
	effects = Node2D.new()
	effects.name = "Effects"
	effects.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(effects)
	sparks = SparkField.new()
	sparks.name = "Sparks"
	# The sparks fly on while the world is stopped (a boss's entrance, a
	# level's cards): they are light, and what threw them has happened.
	sparks.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sparks)
	popups = DamagePopups.new()
	popups.name = "Popups"
	add_child(popups)
	events = CombatEvents.new()
	events.name = "Events"
	add_child(events)
	hit_stop = HitStop.new()
	hit_stop.name = "HitStop"
	add_child(hit_stop)
	camera = Camera2D.new()
	camera.name = "Camera"
	camera.zoom = Vector2.ONE * CAMERA_ZOOM
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = CAMERA_SMOOTHING
	add_child(camera)
	_pool_holder = Node.new()
	_pool_holder.name = "Pool"
	_pool_holder.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_pool_holder)
	gems.collected.connect(_on_gem_collected)
	StrikeEffect.warm()


func _process(_delta: float) -> void:
	# The camera follows her picture, which moves every drawn frame, not her
	# body, which moves on physics frames (TickSmoothing).
	if hero != null and not camera_held:
		camera.global_position = hero.drawn_position() + CAMERA_LEAD
	# Her light goes where she goes, and the foes far from it are drawn darker.
	if hero != null:
		ground.follow(hero.drawn_position(), camera.get_screen_center_position())


# Enemy lighting follows the physics tick. Positions still interpolate
# on every rendered frame, including high-refresh displays.
func _shade_foes() -> void:
	for foe in foes:
		if foe.on_screen and foe.view != null:
			var shade := ground.shade_at(foe.global_position)
			foe.view.modulate = Color(shade, shade, minf(1.0, shade * 1.05))


func _physics_process(delta: float) -> void:
	if hero != null and hero.health.alive() and not get_tree().paused:
		_shade_foes()
		gems.step(hero.global_position, delta)
		# Dust kicked up behind her as she runs, a puff every few steps.
		var moved := hero.global_position - _trod_at
		if moved.length() > TREAD:
			_trod_at = hero.global_position
			if moved.length() < TREAD * 3.0:
				sparks.burst(hero.global_position, 2, DUST, -moved, 0.8, Vector2(14.0, 44.0), Vector2(0.22, 0.42), 3.4, 0.25)


# `tuning` replaces the scene's (a run's, with its lasting upgrades), and
# `moveset` the scene's sword (the weapon the run is fought with).
func spawn_hero(at: Vector2, tuning: HeroTuning = null, moveset: Moveset = null) -> Hero:
	hero = HERO_SCENE.instantiate()
	if tuning != null:
		hero.tuning = tuning
	if moveset != null:
		hero.moveset = moveset
	hero.area = self
	hero.position = at
	actors.add_child(hero)
	# Keep her silhouette above the packed front row and below attack art.
	hero.view.z_index = 1
	hero.fell.connect(_on_hero_fell)
	camera.global_position = at + CAMERA_LEAD
	camera.reset_smoothing()
	return hero


func spawn_foe(data: FoeData, at: Vector2) -> Foe:
	spawned += 1
	met[data.id] = true
	var kept: Array = _pool.get(data, [])
	var foe: Foe
	if not kept.is_empty():
		foe = kept.pop_back()
		reused += 1
		_pool_holder.remove_child(foe)
		foe.hp_scale = foe_hp
		foe.rage_shift = boss_rage if data.boss else 0.0
		foe.revive(at)
	else:
		foe = FOE_SCENE.instantiate()
		foe.data = data
		foe.hp_scale = foe_hp
		foe.rage_shift = boss_rage if data.boss else 0.0
		foe.position = at
		foe.fell.connect(_on_foe_fell)
		foe.retired.connect(_on_foe_retired)
	foe.target = hero
	foe.area = self
	actors.add_child(foe)
	foes.append(foe)
	return foe


# Every foe leaves without falling (the area is cleared).
func dismiss_foes() -> void:
	for foe in foes:
		foe.vanish()
	foes.clear()


func pooled(data: FoeData) -> int:
	return (_pool.get(data, []) as Array).size()


# The world rectangle the camera shows now.
func view_rect() -> Rect2:
	var size := get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - size * 0.5, size)


func show_telegraph(attack: AttackData, origin: Vector2, facing: Vector2, weight: float = 0.0) -> Telegraph:
	var telegraph := Telegraph.new()
	telegraph.setup(attack, origin, facing, weight)
	marks.add_child(telegraph)
	return telegraph


# A blow from the hero's side landing on a foe: it is dealt, shown, and told
# (a burn's tick is shown smaller and told to no one). The health lost.
func deal(foe: Foe, info: DamageInfo) -> int:
	if foe == null or foe.dying:
		return 0
	var lost := foe.receive(info)
	if info.flinch:
		report_hit(foe, lost, info)
		events.attack_hit.emit(foe, info)
		if hero != null:
			hero.charge_special(hero.tuning.special_per_hit)
	elif lost > 0:
		popups.show_number(str(lost), number_spot(foe), BURN_NUMBER, BURN_OUTLINE, DamagePopups.FONT_SIZE - 6, not (foe.data.elite or foe.data.boss))
	return lost


# A shot in flight: the hero's (striking foes) or, `hostile`, a foe's
# (striking her).
func launch(shot: ProjectileData, from: Vector2, toward: Vector2, power: float, hostile: bool = false) -> Projectile:
	var wave := Projectile.new()
	effects.add_child(wave)
	wave.launch(shot, self, from, toward, power, hostile)
	return wave


# A foe called in by a summoner, where it says: a puff of the wave marks'
# colour, then the foe.
func summon(data: FoeData, at: Vector2) -> Foe:
	if not ground.is_open(at, 10.0):
		return null
	var ring := GroundRing.new()
	marks.add_child(ring)
	ring.start(at, 40.0, &"magic")
	return spawn_foe(data, at)


# A burster going up: a heavy burst of light where it stood, and a jolt.
func report_burst(foe: Foe) -> void:
	_effect(&"heavy", foe.global_position + BODY_MIDDLE * 0.4, Vector2.RIGHT, 1.3)
	shake(HEAVY_SHAKE * 0.5)
	GameAudio.play(self, &"burst", -16.0)


# Every foe whose body is inside the circle takes the blow.
func blast(center: Vector2, radius: float, power: float, knockback: float, inflicts: Array[StringName], effect: StringName) -> void:
	if _blasts < MAX_BLASTS:
		_show_blast(center, radius, effect)
	for foe in foes.duplicate():
		if foe.dying or foe.global_position.distance_to(center) > radius + foe.hit_radius:
			continue
		var info := DamageInfo.make(power, foe.global_position - center, knockback, hero)
		info.inflicts = inflicts
		deal(foe, info)


func _show_blast(center: Vector2, radius: float, effect: StringName) -> void:
	_blasts += 1
	var tint: Color = FLASH_TINTS.get(effect, FLASH_TINTS[&"heavy"])
	if effect == &"flame":
		Vfx.flame(effects, center + BODY_MIDDLE * 0.3, radius, Color(1, 1, 1, 0.72))
	else:
		Vfx.burst(effects, center + BODY_MIDDLE * 0.4, radius * 1.5, Color(tint, 0.6), effect, Vector2.ZERO, 1.0)
	# What it covered, on the floor.
	var covered := GroundRing.new()
	covered.tree_exited.connect(func(): _blasts -= 1)
	marks.add_child(covered)
	covered.start(center, radius, effect)
	ground.flash(center, radius * 2.6, 0.95, FLASH_TINTS.get(effect, FLASH_TINTS[&"heavy"]), 0.34)
	if _blasts == 1:
		shake(HEAVY_SHAKE * 0.6)
		GameAudio.play(self, &"burst", -20.0)


# Lightning from `from`, jumping to the nearest foe not yet struck within
# `reach` of the last one, `jumps` times. `skip` (the foe it started from)
# is never struck.
func chain(from: Vector2, skip: Foe, jumps: int, reach: float, power: float, inflicts: Array[StringName]) -> void:
	var struck := {}
	if skip != null:
		struck[skip] = true
	var points := PackedVector2Array([from + BODY_MIDDLE])
	var at := from
	for jump in jumps:
		var next: Foe = null
		var nearest := reach
		for foe in foes:
			if foe.dying or struck.has(foe):
				continue
			var distance := foe.global_position.distance_to(at)
			if distance <= nearest:
				nearest = distance
				next = foe
		if next == null:
			break
		struck[next] = true
		at = next.global_position
		points.append(at + BODY_MIDDLE)
		var info := DamageInfo.make(power, at - from, 60.0, hero)
		info.inflicts = inflicts
		deal(next, info)
	if points.size() > 1 and _bolts < MAX_BOLTS:
		if _bolts == 0:
			GameAudio.play(self, &"zap", -20.0)
		_lightning(points)
		ground.flash(points[points.size() - 1], 200.0, 0.5, LIGHTNING, 0.2)


# Preserve the paths first. Only the first few contacts get bright bursts.
func _lightning(points: PackedVector2Array) -> void:
	for index in range(1, mini(points.size(), MAX_BOLTS - _bolts + 1)):
		_bolts += 1
		var bolt := Vfx.bolt(effects, points[index - 1], points[index], Color(LIGHTNING, 0.8))
		bolt.tree_exited.connect(func(): _bolts -= 1)
		if _bolts <= 4:
			Vfx.burst(effects, points[index], LIGHTNING_BURST, Color(LIGHTNING, 0.48), &"magic", points[index] - points[index - 1], 0.2)


func report_swing(by: Hero, attack: AttackData, facing: Vector2) -> void:
	var middle := by.global_position + BODY_MIDDLE * 0.6
	_strike_effect(middle, by.global_position, attack, facing, FLASH_TINTS.get(attack.effect, FLASH_TINTS[&"slash"]), 1.0, &"", by.motor.moveset.id == &"sword")
	var pitch := 1.0
	if by.motor.combo_index == HeroMotor.CHARGED:
		pitch = 0.79
	elif by.motor.combo_index == by.moveset.combo.size() - 1:
		pitch = 0.88
	elif by.motor.combo_index >= 0:
		pitch = 1.04 + 0.08 * by.motor.combo_index
	GameAudio.play(self, SWING_SOUNDS.get(attack.effect, &"slash"), -18.0, pitch)
	# The blade's light on the floor.
	var lit := middle if attack.shape == AttackData.Shape.CIRCLE else middle + facing * attack.reach * 0.45
	ground.flash(lit, attack.reach * 1.7, 0.3, FLASH_TINTS.get(attack.effect, FLASH_TINTS[&"slash"]), 0.16)


# A foe's blow, at the moment it comes: the same shapes as hers, in the
# red of its warning and fainter, so a blow is seen to be struck as well
# as warned of. (A shot is its own sight.)
func report_foe_strike(foe: Foe, attack: AttackData, facing: Vector2) -> void:
	if attack.projectile != null:
		return
	var grand := foe.data.boss or foe.data.elite
	# A crowd striking together is not drawn blow by blow past a few at a
	# time: the warnings tell of the rest, and the screen stays readable.
	if not grand:
		if _foe_strikes >= FOE_STRIKES_SHOWN:
			return
		_foe_strikes += 1
		get_tree().create_timer(FOE_STRIKE_TIME, false).timeout.connect(func(): _foe_strikes -= 1)
	_strike_effect(foe.global_position + BODY_MIDDLE * 0.6, foe.global_position, attack, facing, HOSTILE_TINT, 0.9 if grand else 0.6, &"hostile")


# What a blow looks like as it is struck, by its shape: an arc is a blade's
# trail swept round it, one way and then the other on alternate blows; a
# line is a thrust's streak; a round blow is a whole turn of the trail (or,
# for a spell or fire, its burst) and a shock over the floor out to its
# reach. `strength` fades it (a foe's is fainter than hers). `sword`: her
# sword's own cuts are filmed ones (SheetEffect).
func _strike_effect(middle: Vector2, feet: Vector2, attack: AttackData, facing: Vector2, tint: Color, strength: float, ring_kind: StringName = &"", sword := false) -> void:
	var heavy := attack.effect == &"heavy" or attack.knockback >= HEAVY_KNOCKBACK
	var colour := Color(tint, strength)
	_swing_turn = -_swing_turn
	match attack.shape:
		AttackData.Shape.LINE:
			Vfx.lance(effects, middle, facing, attack.reach, maxf(attack.width * 1.6, 34.0), colour)
		AttackData.Shape.CIRCLE:
			if attack.effect == &"flame":
				Vfx.flame(effects, middle, attack.reach, Color(1.0, 1.0, 1.0, strength))
			elif attack.effect == &"magic":
				Vfx.burst(effects, middle, attack.reach * 1.45, Color(colour, colour.a * 0.85), &"magic", Vector2.ZERO, 0.6)
			else:
				Vfx.slash(effects, middle, facing, attack.reach, 360.0, colour, _swing_turn, 1.0 if heavy else 0.5)
			var ring := GroundRing.new()
			marks.add_child(ring)
			ring.start(feet, attack.reach, ring_kind if ring_kind != &"" else attack.effect)
		_:
			if attack.effect == &"thrust":
				Vfx.lance(effects, middle, facing, attack.reach, attack.reach * 0.5, colour)
			elif sword and attack.effect == &"slash":
				SheetEffect.slash(effects, middle, facing, attack.reach, attack.arc_degrees, colour, _swing_turn, 1.0 if heavy else 0.0)
			else:
				Vfx.slash(effects, middle, facing, attack.reach, attack.arc_degrees, colour, _swing_turn, 1.0 if heavy else 0.0)


# A special move let loose: the world nearly stops while its cut-in plays,
# a burst of light rises from her and its chord rings.
func report_special(by: Hero, move: SpecialData) -> void:
	# In full the first time in this area, quickly after that.
	var quick := specials_shown > 0
	specials_shown += 1
	hit_stop.hold(SpecialCutIn.total_time(quick), SPECIAL_SLOW)
	var cut_in := SpecialCutIn.new()
	cut_in.name = "SpecialCutIn"
	add_child(cut_in)
	cut_in.present(move, quick)
	_effect(&"level_up", by.global_position + BODY_MIDDLE * 0.5, Vector2.RIGHT, 1.2)
	GameAudio.play(self, &"special", -12.0)


# Its blow landing: a hard shake, a white flash and a heavy boom.
func report_special_impact(by: Hero, attack: AttackData) -> void:
	shake(SPECIAL_SHAKE)
	ground.flash(by.global_position, 760.0, 1.5, Color(1.0, 0.94, 0.8), 0.55)
	var flash := CanvasLayer.new()
	flash.layer = 4
	add_child(flash)
	var white := ColorRect.new()
	white.color = SPECIAL_FLASH
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.add_child(white)
	var fade := white.create_tween().set_ignore_time_scale(true)
	fade.tween_property(white, "color:a", 0.0, SPECIAL_FLASH_TIME)
	fade.tween_callback(flash.queue_free)
	Vfx.burst(effects, by.global_position + BODY_MIDDLE * 0.5, maxf(attack.reach * 1.6, 260.0), FLASH_TINTS[&"heavy"], &"heavy", Vector2.ZERO, 1.0)
	if attack.shape == AttackData.Shape.CIRCLE:
		var ring := GroundRing.new()
		marks.add_child(ring)
		ring.start(by.global_position, attack.reach, &"heavy")
	GameAudio.play(self, &"burst", -10.0)
	GameAudio.play(self, &"heavy", -12.0)


# A dash: dust kicked up at her feet and the rush of it.
func report_dash(by: Hero, direction: Vector2) -> void:
	_effect(&"death", by.global_position - direction * 10.0, Vector2.RIGHT, DASH_DUST)
	GameAudio.play(self, &"dash", -20.0)


func report_perfect_dodge(by: Hero) -> void:
	Vfx.burst(effects, by.global_position + BODY_MIDDLE, 112.0, HeroView.COUNTER_GOLD, &"magic", by.motor.facing, 0.3)
	GameAudio.play(self, &"charge", -17.0, 1.4)


# Her charge is full.
func report_charge_ready(_by: Hero) -> void:
	GameAudio.play(self, &"charge", -22.0)


# Where a struck body's number starts: over its head, and for an elite over
# its health bar (FoeView draws it above the head), which the number would
# otherwise climb through.
func number_spot(target: Node2D) -> Vector2:
	var foe := target as Foe
	if foe != null and foe.data != null and foe.data.elite and foe.view != null:
		return target.global_position + Vector2(0, minf(NUMBER_HEIGHT.y, -foe.view.height - ELITE_NUMBER_RISE))
	return target.global_position + NUMBER_HEIGHT


func report_hit(target: Node2D, lost: int, info: DamageInfo) -> void:
	var foe := target as Foe
	var priority := foe != null and (foe.data.elite or foe.data.boss)
	if lost > 0:
		popups.dealt_to(target, lost, number_spot(target), priority)
	# Resolve one impact sound after all the targets of the blow are known.
	if _hit_count == 0:
		_play_impact.call_deferred()
	_hit_count += 1
	var heavy := info.knockback >= HEAVY_KNOCKBACK
	if heavy and not _heavy_hit:
		_heavy_hit = true
		shake(HEAVY_SHAKE, info.direction)
		ground.flash(target.global_position, 190.0, 0.5, SPARK_COLOUR, 0.18)
	if priority or _hit_count <= EFFECT_CAPS[&"hit"]:
		_effect(&"hit", target.global_position + BODY_MIDDLE, info.direction, 1.1 if heavy else 0.82)
		sparks.burst(target.global_position + BODY_MIDDLE, HEAVY_SPARKS if heavy else HIT_SPARKS, SPARK_COLOUR, info.direction, 0.55, Vector2(90.0, 300.0 if heavy else 220.0))


func _play_impact() -> void:
	var now: int = HitStop.clock.call() / 1000
	if now - _last_hit_sound >= HIT_SOUND_GAP:
		_last_hit_sound = now
		if _heavy_hit:
			GameAudio.play(self, &"heavy", -18.0, 0.88)
		GameAudio.play(self, &"hit", -16.0 if _heavy_hit else -19.0, 0.82 if _heavy_hit else 1.08)
	_hit_count = 0
	_heavy_hit = false


func report_hero_hurt(by: Hero, lost: int, _info: DamageInfo) -> void:
	popups.taken(lost, by.global_position + NUMBER_HEIGHT)
	hit_stop.request(HURT_STOP)
	shake(HURT_SHAKE, _info.direction)
	sparks.burst(by.global_position + BODY_MIDDLE, HEAVY_SPARKS, HURT_COLOUR, _info.direction, 1.0, Vector2(80.0, 240.0))
	Vfx.burst(effects, by.global_position + BODY_MIDDLE, HURT_BURST, HURT_COLOUR, &"hit", _info.direction, 0.6)
	ground.flash(by.global_position, 230.0, 0.6, HURT_COLOUR, 0.22)
	GameAudio.play(self, &"heavy", -15.0, 0.67)


func shake(strength: float, direction: Vector2 = Vector2.ZERO) -> void:
	strength *= shake_scale
	if strength <= 0.0:
		return
	if _shake != null and _shake.is_running():
		if strength < _shake_strength:
			return
		_shake.kill()
	_shake_strength = strength
	_shake = create_tween()
	_shake.set_ignore_time_scale(true)
	var turn := 0.0 if direction.is_zero_approx() else direction.angle() - SHAKE_PATTERN[0].angle()
	for index in SHAKE_PATTERN.size():
		var falloff := 1.0 - float(index) / SHAKE_PATTERN.size()
		_shake.tween_property(camera, "offset", SHAKE_PATTERN[index].rotated(turn) * strength * falloff, SHAKE_STEP_TIME)


func _on_foe_fell(foe: Foe) -> void:
	foes.erase(foe)
	kills += 1
	gems.drop(foe.global_position, foe.data.exp_reward)
	_effect(&"death", foe.global_position + BODY_MIDDLE * 0.7, Vector2.RIGHT, DEATH_SCALE)
	# What it held goes out of it: motes of the echo rising, the colour of
	# the gem it leaves; more of them, and a light on the floor, for one
	# that mattered.
	var worth := GemField.kind_of(foe.data.exp_reward)
	var grand := foe.data.elite or foe.data.boss
	if _fall_count == 0:
		_play_falls.call_deferred()
	_fall_count += 1
	_elite_fell = _elite_fell or foe.data.elite
	if grand or _fall_count <= EFFECT_CAPS[&"death"]:
		sparks.burst(foe.global_position + BODY_MIDDLE * 0.6, FALL_MOTES * (3 if grand else 1), [GemField.SMALL, GemField.MIDDLE, GemField.LARGE][worth], Vector2.UP, 1.3, Vector2(30.0, 150.0 if grand else 110.0), Vector2(0.35, 0.8), 4.5, 1.0)
	if grand:
		ground.flash(foe.global_position, 420.0, 0.9, GemField.LARGE, 0.45)
		Vfx.burst(effects, foe.global_position + BODY_MIDDLE * 0.6, 220.0, GemField.LARGE, &"heavy", Vector2.ZERO, 1.0)
	foe_fell.emit(foe)
	events.enemy_killed.emit(foe)
	if hero != null:
		hero.charge_special(hero.tuning.special_per_kill)


func _play_falls() -> void:
	var now: int = HitStop.clock.call() / 1000
	var cleave := _fall_count >= CLEAVE_KILLS
	if _elite_fell or now - _last_death_sound >= DEATH_SOUND_GAP:
		_last_death_sound = now
		var pitch := 0.76 if _elite_fell else (1.2 if cleave else 1.0)
		GameAudio.play(self, &"death", -17.0 if _elite_fell or cleave else -22.0, pitch)
		if _elite_fell:
			GameAudio.play(self, &"burst", -18.0, 0.8)
		elif cleave:
			shake(HEAVY_SHAKE * 0.7)
	_fall_count = 0
	_elite_fell = false


# A painted effect at a point, unless its kind is at its cap.
# Health given back to her by the build: a soft light at her middle.
func report_heal(by: Hero, gained: int = 0) -> void:
	if gained <= 0:
		return
	_effect(&"heal", by.global_position + BODY_MIDDLE * 0.5, Vector2.RIGHT, 0.7)
	popups.show_number("+%d" % gained, number_spot(by), HEAL_NUMBER, HEAL_OUTLINE)


func _effect(kind: StringName, at: Vector2, direction: Vector2, size: float) -> void:
	var shown: int = _effects_shown.get(kind, 0)
	if shown >= EFFECT_CAPS.get(kind, 1000):
		return
	_effects_shown[kind] = shown + 1
	var across: float = StrikeEffect.PAINTED.get(kind, StrikeEffect.PAINTED[&"hit"])[0] * size
	var effect: Node
	match kind:
		&"hit":
			effect = Vfx.burst(effects, at, across * 1.5, Color(SPARK_COLOUR, 0.68), &"hit", direction, 0.0)
		&"heavy":
			effect = Vfx.burst(effects, at, across * 1.4, FLASH_TINTS[&"heavy"], &"heavy", direction, 1.0)
		&"magic":
			effect = Vfx.burst(effects, at, across * 1.5, FLASH_TINTS[&"magic"], &"magic", direction, 0.5)
		&"flame":
			effect = Vfx.flame(effects, at, across * 0.6)
		_:
			# Smoke, healing and the level's pillar are painted stills.
			var still := StrikeEffect.new()
			still.scale = Vector2.ONE * size
			still.position = at
			effects.add_child(still)
			var points: Array[Vector2] = [Vector2.ZERO]
			still.start(kind, points, direction)
			effect = still
	effect.tree_exited.connect(func(): _effects_shown[kind] = _effects_shown[kind] - 1)


# Gems taken in a run rise in pitch, as a string of pickups climbs in
# action games; a pause long enough lets the run start over.
func _on_gem_collected(_amount: int) -> void:
	var now := Time.get_ticks_msec()
	pickup_chain = pickup_chain + 1 if now - _last_pickup <= PICKUP_CHAIN_GAP else 0
	_last_pickup = now
	if now - _last_pickup_sound >= PICKUP_SOUND_GAP:
		_last_pickup_sound = now
		GameAudio.play(self, &"pickup", -24.0, pickup_pitch())
		# The echo taken in: a glint on her, a touch of its light on the floor.
		if hero != null:
			hero.view.gain()
			ground.flash(hero.global_position, 130.0, 0.22, GemField.SMALL, 0.14)


func pickup_pitch() -> float:
	return 1.0 + mini(pickup_chain, PICKUP_CHAIN_STEPS) * PICKUP_PITCH_STEP


func _on_foe_retired(foe: Foe) -> void:
	actors.remove_child(foe)
	_pool_holder.add_child(foe)
	if not _pool.has(foe.data):
		_pool[foe.data] = []
	_pool[foe.data].append(foe)


func _on_hero_fell() -> void:
	GameAudio.play(self, &"defeat", -16.0)
	hero_fell.emit()
