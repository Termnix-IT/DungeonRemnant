class_name MetaUpgrade
extends Resource

# A lasting upgrade bought at the base with echo, kept from run to run: one
# node of the upgrade tree. Its effect (per_rank per rank) is one of the
# hero's figures applied to her tuning at a run's start (max_hp, defense,
# hurt_mercy, dash_charges, dash_cooldown, move_speed), a rule a run reads
# from RunState.lasting (echo_rate, last_stand, heal_share, gem_pull,
# start_boon, exp_rate, reroll, offer_count, level_heal, level_burst,
# level_ward, level_haste, skill_cooldown, special_charge, special_power),
# or a skill, special move or weapon learned (skill_unlock, special_unlock,
# weapon_unlock: its `grants`). Favouring new ways to fight over bigger numbers.

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
# The price of each rank in turn; its length is the number of ranks.
@export var costs: Array[int] = []
@export var effect: StringName
@export var per_rank := 1.0
# Its medallion (EmblemIcons key).
@export var emblem := ""
# Where it grows on the tree: its branch (&"body", &"growth", &"skill",
# &"special", &"weapon") and the upgrade it grows from (empty for the root).
# Its place on the page follows from these (UpgradeLayout).
@export var branch: StringName
@export var parent: StringName
# A skill_unlock's skill (SkillData.id), a special_unlock's special move
# (SpecialData.id) or a weapon_unlock's weapon (Moveset.id): held from its
# first rank on. Such an upgrade has no description: the page tells what the
# thing itself does.
@export var grants: StringName
# The figure the upgrades page tells: `figure` holding the value at a rank,
# (figure_base + per_rank * rank) * figure_scale. Empty: the description only.
@export var figure := ""
@export var figure_base := 0.0
@export var figure_scale := 1.0
# How finely the figure's numbers are told: 0.1 for a reach in cells (a
# distance's pixels times 1 / AreaGround.CELL), where finer would be noise.
@export var figure_snap := 0.01


func max_rank() -> int:
	return costs.size()


# The price of the next rank from `rank`, or -1 when it is full.
func price(rank: int) -> int:
	return costs[rank] if rank >= 0 and rank < costs.size() else -1


# The figure's number at `rank` ("130").
func figure_value(rank: int) -> String:
	return _number((figure_base + per_rank * rank) * figure_scale)


# The figure as the page tells it at `rank`: {lead, before, after, unit}, what
# it is ("最大HP"), its value now and with the next rank ("115", "130") and
# what follows a value ("秒"). A sign belongs to the values. There is no value
# now for one that starts from nothing, nor with every rank held, where
# `after` is the value held. Empty for an upgrade with no figure.
func figure_parts(rank: int) -> Dictionary:
	if figure.is_empty():
		return {}
	var shown := tr(figure)
	var at := shown.find("%s")
	var lead := shown.left(at)
	var mark := lead.right(1) if lead.right(1) in ["+", "-"] else ""
	var full := rank >= max_rank()
	var before := "" if full or (rank <= 0 and is_zero_approx(figure_base * figure_scale)) else mark + figure_value(rank)
	return {
		lead = lead.trim_suffix(mark).strip_edges(), before = before,
		after = mark + figure_value(rank if full else rank + 1), unit = shown.substr(at + 2).replace("%%", "%"),
	}


# Whether the description only says again what the figure line tells: it
# names no number but the figure's own (its value at the ranks shown, or a
# rank's gain). Such a description is left off the page; one that tells
# what the upgrade does beyond its number ("光の衝撃") stays.
func description_restates_figure(rank: int) -> bool:
	if figure.is_empty():
		return false
	var told := [_number(absf(per_rank * figure_scale)), figure_value(maxi(rank, 1))]
	if rank < max_rank():
		told.append(figure_value(rank + 1))
	var numbers := RegEx.create_from_string("\\d+(?:\\.\\d+)?").search_all(description)
	if numbers.is_empty():
		return false
	for found in numbers:
		if not found.get_string() in told:
			return false
	return true


func _number(raw: float) -> String:
	var value := snappedf(raw, figure_snap)
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else str(value)
