class_name FoeCatalog
extends RefCounted

# Every foe the encyclopedia lists, in its order: the crowd, the elites, the
# bosses. A foe counts as met once it has come into an area during a run
# (MetaProgress.met, keyed by FoeData.id).

const FOES: Array[FoeData] = [
	preload("res://data/foes/wandering_sentinel.tres"),
	preload("res://data/foes/dashing_rat.tres"),
	preload("res://data/foes/mud_swell.tres"),
	preload("res://data/foes/crystal_turret.tres"),
	preload("res://data/foes/brood_nest.tres"),
	preload("res://data/foes/moss_sentinel.tres"),
	preload("res://data/foes/gale_rat.tres"),
	preload("res://data/foes/spore_swell.tres"),
	preload("res://data/foes/spore_cannon.tres"),
	preload("res://data/foes/skeleton.tres"),
	preload("res://data/foes/wisp.tres"),
	preload("res://data/foes/echo_wraith.tres"),
	preload("res://data/foes/mourning_bell.tres"),
	preload("res://data/foes/echo_sentinel.tres"),
	preload("res://data/foes/echo_gale_rat.tres"),
	preload("res://data/foes/echo_skeleton.tres"),
	# The stronger kin, met only at the higher difficulty steps.
	preload("res://data/foes/blood_sentinel.tres"),
	preload("res://data/foes/blood_rat.tres"),
	preload("res://data/foes/blood_moss_sentinel.tres"),
	preload("res://data/foes/blood_gale_rat.tres"),
	preload("res://data/foes/blood_skeleton.tres"),
	preload("res://data/foes/crimson_wisp.tres"),
	preload("res://data/foes/blood_wraith.tres"),
	preload("res://data/foes/blood_bell.tres"),
	preload("res://data/foes/raging_charger.tres"),
	preload("res://data/foes/gale_warden.tres"),
	preload("res://data/foes/stone_gate_warden.tres"),
	preload("res://data/foes/deep_guardian.tres"),
	preload("res://data/foes/crystal_cannon.tres"),
	preload("res://data/foes/ruin_king.tres"),
	preload("res://data/foes/gale_wolf_king.tres"),
	preload("res://data/foes/summoning_priest.tres"),
	preload("res://data/foes/master_of_echoes.tres"),
]
const KINDS: Array[String] = ["群れ", "精鋭", "ボス"]


# 0 the crowd, 1 an elite, 2 a boss (KINDS' indices).
static func kind_of(foe: FoeData) -> int:
	if foe.boss:
		return 2
	return 1 if foe.elite else 0


# The first chapter a foe is met in, its stronger kin included: the place it
# stands in in the bestiary.
static func home(foe: FoeData) -> ChapterData:
	for chapter in Chapters.ALL:
		if Chapters.foes(chapter).has(foe) or chapter.kin.has(foe):
			return chapter
	return Chapters.ALL[0]


# The fight's theme (AreaGround.THEMES) of the first area of that chapter a
# foe comes in: the ground it is watched on. A kin comes in its fields.
static func home_theme(foe: FoeData) -> int:
	var chapter := home(foe)
	for area in chapter.areas + [chapter.boss]:
		if Chapters.area_foes(area).has(foe):
			return area.theme
	return chapter.areas[0].theme


static func kind_name(foe: FoeData) -> String:
	return TranslationServer.translate(KINDS[kind_of(foe)])
