class_name UpgradeLayout
extends RefCounted

# Where the lasting upgrades stand round the lantern (UpgradeTree), worked out
# from the upgrades alone: which branch each is on and which one it grows from
# (MetaUpgrade.branch and .parent). One added to the list gets a place of its
# own, and its neighbours make room; nothing is placed by hand.
#
# The root is at (0, 0). Each branch grows out to one side of it (SIDES), in
# rows across that side, one for each step from the root. A branch not named
# there takes the side with the fewest. On a branch, an upgrade stands beyond
# the one it grows from, in the middle of those that grow from it, which keep
# the list's order. Of several branches on one side the first stands straight
# out from the root, and the others lean away beside it.
#
# Each side keeps to its own quarter (see _rows): a row too wide for it moves
# further out. So no branch ever stands on, or draws its lines over, another.

const SIDES := {
	&"body": Vector2.LEFT, &"skill": Vector2.UP, &"weapon": Vector2.UP,
	&"growth": Vector2.RIGHT, &"special": Vector2.DOWN,
}
# The branches' order, round the root from the left as a clock goes.
const ORDER: Array[StringName] = [&"body", &"skill", &"weapon", &"growth", &"special"]
# For a branch without a side, of those with as few.
const SPARE_SIDES: Array[Vector2] = [Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT, Vector2.UP]
# To the left and right, and up and down: from the root to the first row, from
# a row to the next, and between two upgrades in a row.
const FIRST := {true: 152.0, false: 114.0}
const ROW := {true: 100.0, false: 92.0}
const COLUMN := {true: 92.0, false: 104.0}
# How much further out than wide a row to the left or right is at least.
const APART := 116.0


# Upgrade id -> its place.
static func lay_out(upgrades: Array[MetaUpgrade]) -> Dictionary:
	var grown := {}
	var top: MetaUpgrade = null
	for upgrade in upgrades:
		if upgrade.parent.is_empty():
			top = upgrade
			continue
		if not grown.has(upgrade.parent):
			grown[upgrade.parent] = []
		grown[upgrade.parent].append(upgrade)
	var places := {}
	if top == null:
		return places
	places[top.id] = Vector2.ZERO
	var taken := sides(upgrades)
	for side: Vector2 in SPARE_SIDES:
		var shoots := []
		for branch in branches(upgrades):
			for first: MetaUpgrade in grown.get(top.id, []):
				if first.branch == branch and taken[branch] == side:
					shoots.append(_grow(first, grown))
		if not shoots.is_empty():
			_place(side, _beside(shoots), places)
	return places


# The branches there are, as a clock goes round the root.
static func branches(upgrades: Array[MetaUpgrade]) -> Array[StringName]:
	var found: Array[StringName] = []
	for branch in ORDER:
		if upgrades.any(func(upgrade: MetaUpgrade) -> bool: return upgrade.branch == branch and not upgrade.parent.is_empty()):
			found.append(branch)
	for upgrade in upgrades:
		if not upgrade.parent.is_empty() and not found.has(upgrade.branch):
			found.append(upgrade.branch)
	return found


# Branch -> the side it grows to.
static func sides(upgrades: Array[MetaUpgrade]) -> Dictionary:
	var taken := {}
	var spare: Array[StringName] = []
	for branch in branches(upgrades):
		if SIDES.has(branch):
			taken[branch] = SIDES[branch]
		else:
			spare.append(branch)
	for branch in spare:
		var side := SPARE_SIDES[0]
		for other in SPARE_SIDES:
			if taken.values().count(other) < taken.values().count(side):
				side = other
		taken[branch] = side
	return taken


# An upgrade and all that grows from it, in columns and rows: its own place at
# (0, 0), rows outward as y, and how far to each side every row reaches.
static func _grow(upgrade: MetaUpgrade, grown: Dictionary) -> Dictionary:
	var shoot := {places = {upgrade.id: Vector2.ZERO}, left = [0.0], right = [0.0]}
	var set_out := []
	var left: Array = []
	var right: Array = []
	for next: MetaUpgrade in grown.get(upgrade.id, []):
		var part := _grow(next, grown)
		var at := _clear_of(right, part.left)
		for row in part.left.size():
			if row < left.size():
				left[row] = minf(left[row], part.left[row] + at)
				right[row] = part.right[row] + at
			else:
				left.append(part.left[row] + at)
				right.append(part.right[row] + at)
		set_out.append([part, at])
	if set_out.is_empty():
		return shoot
	var middle: float = (set_out.front()[1] + set_out.back()[1]) * 0.5
	for pair: Array in set_out:
		for id: StringName in pair[0].places:
			shoot.places[id] = pair[0].places[id] + Vector2(pair[1] - middle, 1.0)
	for row in left.size():
		shoot.left.append(left[row] - middle)
		shoot.right.append(right[row] - middle)
	return shoot


# As near as a part can come to those before it, a column apart in every row
# they share.
static func _clear_of(right: Array, left: Array) -> float:
	var at := 0.0
	for row in mini(right.size(), left.size()):
		at = maxf(at, right[row] - left[row] + 1.0)
	return at


# The branches of one side as one: the first in the middle, the next beside it
# to the right, the one after to the left, and so on, each leaning a column
# further away with every row.
static func _beside(shoots: Array) -> Dictionary:
	var whole: Dictionary = shoots[0]
	for index in range(1, shoots.size()):
		var way := 1.0 if index % 2 == 1 else -1.0
		var part: Dictionary = shoots[index]
		var leaning := {}
		for id: StringName in part.places:
			leaning[id] = part.places[id] + Vector2(way * part.places[id].y, 0.0)
		var left: Array = []
		var right: Array = []
		for row in part.left.size():
			left.append(part.left[row] + way * row)
			right.append(part.right[row] + way * row)
		var near := _clear_of(whole.right, left) if way > 0.0 else -_clear_of(right, whole.left)
		for id: StringName in leaning:
			whole.places[id] = leaning[id] + Vector2(near, 0.0)
			# The first of the branch stays next to the one before it, however
			# far aside the rest has to spread: the way from the root is short.
			if part.places[id] == Vector2.ZERO:
				_near_first(whole, id, way)
		for row in left.size():
			if row == 0:
				whole.left[0] += minf(0.0, way)
				whole.right[0] += maxf(0.0, way)
			elif row < whole.left.size():
				whole.left[row] = minf(whole.left[row], left[row] + near)
				whole.right[row] = maxf(whole.right[row], right[row] + near)
			else:
				whole.left.append(left[row] + near)
				whole.right.append(right[row] + near)
	return whole


# Puts a branch's first upgrade a column from the outermost first so far.
static func _near_first(whole: Dictionary, id: StringName, way: float) -> void:
	whole.places[id] = Vector2((whole.right[0] if way > 0.0 else whole.left[0]) + way, 0.0)


# Puts a side's upgrades in their places.
static func _place(side: Vector2, whole: Dictionary, places: Dictionary) -> void:
	var level := side.y == 0.0
	var across := Vector2.DOWN if level else Vector2.RIGHT
	var aside := _balance(level, whole)
	var outs := _rows(level, whole, aside)
	for id: StringName in whole.places:
		var at: Vector2 = whole.places[id]
		places[id] = side * outs[int(at.y)] + across * (at.x + aside) * COLUMN[level]


# How many columns a side is moved over: none as long as it has room, and else
# toward having its middle straight out, as far as brings its rows nearer.
static func _balance(level: bool, whole: Dictionary) -> float:
	var best := 0.0
	var nearest: float = _rows(level, whole, 0.0).back()
	var middle: float = -(whole.left.min() + whole.right.max()) * 0.5
	for step in range(1, int(absf(middle) * 2.0) + 1):
		var aside := step * 0.5 * signf(middle)
		var far: float = _rows(level, whole, aside).back()
		if far < nearest - COLUMN[level] * 0.25:
			nearest = far
			best = aside
	return best


# How far out each row of a side stands: as far as it is wide, those to the
# left and right APART more. The quarters so made only touch at the root, and
# lie wider apart than two upgrades need.
static func _rows(level: bool, whole: Dictionary, aside: float) -> Array:
	var outs := []
	for row in whole.left.size():
		var wide: float = maxf(-whole.left[row] - aside, whole.right[row] + aside) * COLUMN[level]
		var least: float = FIRST[level] if row == 0 else outs[row - 1] + ROW[level]
		outs.append(maxf(least, wide + (APART if level else 0.0)))
	return outs
