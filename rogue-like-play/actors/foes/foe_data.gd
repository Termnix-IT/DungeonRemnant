class_name FoeData
extends Resource

# An enemy of the real-time fight. Distances are world px, times seconds.

@export var id: StringName
@export var display_name := "敵"
# A boss's title, told over its name as it arrives (BossIntro).
@export var epithet := ""
# How it fights and where it is met, for the encyclopedia.
@export_multiline var description := ""
# Which illustration rig draws it (EnemySprites.rig_path).
@export var visual_id := "basic"
# Drawn from its rig baked into frames (FoeFrames), for foes that come in
# crowds; otherwise the rig itself is drawn.
@export var baked := false
# How much larger than its rig's own size it is drawn (and its body made).
@export_range(0.5, 4.0) var size_scale := 1.0
# Its picture is drawn in this colour, so a kin of another foe that shares
# its rig reads as its own (a status's tint goes over it).
@export var tint := Color.WHITE
# An elite wears a ring at its feet and a health bar over its head.
@export var elite := false
@export_range(1, 100000) var max_hp := 30
@export_range(0, 1000) var defense := 0
@export_range(0.0, 1000.0) var speed := 95.0
@export_range(10.0, 20000.0) var acceleration := 900.0
# A walking speed picked per foe within this share either side of speed, so
# a crowd spreads out rather than marching in step.
@export_range(0.0, 0.5) var speed_spread := 0.12
@export_range(0, 10000) var contact_damage := 8
@export_range(0.0, 2000.0) var contact_knockback := 260.0
# The least time between two touches that hurt.
@export_range(0.05, 5.0) var contact_cooldown := 0.9
# Time a direct weapon hit holds off this foe's touch, even through
# super armour. Its warned attacks still land.
@export_range(0.0, 1.0) var melee_contact_delay := 0.0
@export_range(4.0, 128.0) var hit_radius := 14.0
# How much of a blow's push it shrugs off, 0 to 1.
@export_range(0.0, 1.0) var knockback_resist := 0.0
# How long a hit stops it walking. Zero is super armour: a hit never stops
# it, nor breaks off the wind-up of its attack.
@export_range(0.0, 2.0) var hitstun := 0.22
# It flinches while it walks, but a hit never breaks off its attack once the
# wind-up has begun: its blow has to be seen coming and stepped out of.
@export var steady_windup := false
@export_range(0, 10000) var exp_reward := 1
# Echo its fall adds to the run's (an elite's; the crowd gives none), before
# the run's own shares (RunState.echo_reward).
@export_range(0, 1000) var echo_reward := 0
# Its attacks, each with the range it is used at (AttackData.use_from and
# use_until); the first that fits is used. None: it only chases and touches.
@export var attacks: Array[AttackData] = []
# A swing's damage before its AttackData.damage_scale.
@export_range(0.0, 10000.0) var power := 10.0
# The least time from the end of one attack to the start of the next.
@export_range(0.0, 20.0) var attack_cooldown := 1.0
# An attack with an AttackData.projectile shoots it at the hero as its blow
# comes, instead of striking where the foe stands (a ranged foe).

@export_group("Specials")
# Every this many seconds while the hero is within summon_range, it calls
# summon_count of `summon` (the Boss group's) around itself, keeping at most
# summon_limit of its own alive. Zero: never (a boss calls its own at its
# second phase instead).
@export_range(0.0, 60.0) var summon_every := 0.0
@export_range(50.0, 2000.0) var summon_range := 650.0
@export_range(1, 30) var summon_limit := 4
# Its attack is its end: as the blow comes it bursts, and is gone without a gem.
@export var bursts := false

@export_group("Boss")
# A boss's health is shown across the top of the screen.
@export var boss := false
# At or below this share of its health it enters its second phase: its
# phase_two_attacks join the others, it walks phase_two_speed times as fast,
# rests phase_two_cooldown between attacks, and calls summon_count of
# `summon` to its side. Zero: one phase only.
@export_range(0.0, 1.0) var phase_two_at := 0.0
@export var phase_two_attacks: Array[AttackData] = []
@export_range(0.1, 3.0) var phase_two_speed := 1.3
@export_range(0.0, 20.0) var phase_two_cooldown := 0.6
@export var summon: FoeData
@export_range(0, 30) var summon_count := 0
