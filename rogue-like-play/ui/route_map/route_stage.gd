class_name RouteStage
extends RefCounted

# What stands for an area of a route on the gates of the route's choice: the
# foe that leads it, and an event's object. Nothing here is a node: the
# screens draw these as they like.

# Each event's object (built by tools/build_route_stages.py).
const PROPS := "res://art/ui/route/prop_%s.png"


# An event's object, or null when it has none.
static func prop_for(id: StringName) -> Texture2D:
	var path := PROPS % id
	return load(path) if ResourceLoader.exists(path) else null


# The foe that stands for an area, so the kind of fight reads at a glance:
# the boss; a field's horde by the kind met most; an arena by its last
# wave's first, the one the waves build up to. Every fight of a chapter
# shares its elite, so a field showing it would make them all look alike.
static func leader(area: AreaData) -> FoeData:
	if area.boss != null:
		return area.boss
	if area.spawn_table != null:
		var kinds := _by_weight(area.spawn_table)
		return kinds[0] if not kinds.is_empty() else area.spawn_table.elite
	for index in range(area.waves.size() - 1, -1, -1):
		if not area.waves[index].foes.is_empty():
			return area.waves[index].foes[0]
	return null


# The one that comes with it: a field's next most met kind, else the first
# other kind it comes with.
static func company(area: AreaData) -> FoeData:
	var first := leader(area)
	if area.boss != null or first == null:
		return null
	var kinds: Array[FoeData] = []
	if area.spawn_table != null:
		kinds = _by_weight(area.spawn_table)
	for wave in area.waves:
		kinds.append_array(wave.foes)
	for kind in kinds:
		if kind != null and kind != first:
			return kind
	return null


# A field's kinds, the most met first (a tie keeps the table's order).
static func _by_weight(table: SpawnTable) -> Array[FoeData]:
	var entries := table.entries.filter(func(entry: SpawnEntry) -> bool: return entry != null and entry.foe != null)
	var order := range(entries.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return entries[a].weight > entries[b].weight or (entries[a].weight == entries[b].weight and a < b))
	var kinds: Array[FoeData] = []
	for index in order:
		kinds.append(entries[index].foe)
	return kinds
