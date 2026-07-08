extends RefCounted
class_name LootTable

## Weighted item pools per POI type. Each entry is a roll "recipe":
## {"name": String, "weight": int, "min": int, "max": int, "value": int}.
## Most pools are still empty — item entries are added here as they're
## designed. "value" is a flat per-item worth for a future trading/economy
## system; items with no meaningful value yet should still set it (0 if
## truly none) rather than omit it, so nothing silently has no value.
const POOLS := {
	"town": [],
	"graveyard": [],
	"gas_station": [],
	"scrap_yard": [],
	"rock": [
		{"name": "Stone", "weight": 10, "min": 1, "max": 3, "value": 1},
		{"name": "Coal", "weight": 6, "min": 1, "max": 2, "value": 3},
		{"name": "Gold", "weight": 1, "min": 1, "max": 1, "value": 15},
	],
}

# Rolls the items found inside a container of the given POI type. Called at
# the moment a container is opened, not at world generation time. A single
# weighted pick from the pool — a rock yields one material, not a mixed bag.
static func roll(poi_type: String) -> Array:
	var pool: Array = POOLS.get(poi_type, [])
	if pool.is_empty():
		return []
	var entry := _weighted_pick(pool)
	if entry.is_empty():
		return []
	var quantity := randi_range(int(entry.get("min", 1)), int(entry.get("max", 1)))
	return [{"name": entry["name"], "quantity": quantity, "value": int(entry.get("value", 0))}]

static func _weighted_pick(pool: Array) -> Dictionary:
	var total_weight := 0
	for entry: Dictionary in pool:
		total_weight += int(entry.get("weight", 1))
	if total_weight <= 0:
		return {}
	var pick := randi_range(1, total_weight)
	var cumulative := 0
	for entry: Dictionary in pool:
		cumulative += int(entry.get("weight", 1))
		if pick <= cumulative:
			return entry
	return pool[-1]
