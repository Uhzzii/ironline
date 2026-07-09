extends RefCounted
class_name LootTable

## Weighted item pools per POI type. Each entry is a roll "recipe":
## {"name": String, "weight": int, "min": int, "max": int, "value": int}.
## "value" is a flat per-item worth for a future trading/economy system;
## items with no meaningful value yet should still set it (0 if truly none)
## rather than omit it, so nothing silently has no value.
## See documentation/ItemList.md for the full design rationale behind these
## entries (rarity tiers, lore, and which future systems each item hooks into).

## Setting-wide finds layered into every themed pool below (not a poi_type of
## its own — nothing spawns an interactable with poi_type "universal") so
## every container can plausibly hold generic debris on top of its theme.
const UNIVERSAL_POOL := [
	{"name": "Rail Scrip", "weight": 10, "min": 2, "max": 6, "value": 1},
	{"name": "Rusted Nails", "weight": 9, "min": 1, "max": 5, "value": 1},
	{"name": "Candle Stub", "weight": 9, "min": 1, "max": 2, "value": 2},
	{"name": "Tattered Cloth", "weight": 8, "min": 1, "max": 3, "value": 1},
	{"name": "Iron Washer", "weight": 8, "min": 1, "max": 4, "value": 1},
	{"name": "Bandage Roll", "weight": 8, "min": 1, "max": 2, "value": 3},
	{"name": "Glass Shard", "weight": 7, "min": 1, "max": 3, "value": 1},
	{"name": "Matchbook", "weight": 7, "min": 1, "max": 2, "value": 2},
	{"name": "Length of Rope", "weight": 6, "min": 1, "max": 2, "value": 3},
	{"name": "Empty Fuel Tin", "weight": 6, "min": 1, "max": 2, "value": 2},
	{"name": "Tarnished Coin", "weight": 5, "min": 1, "max": 3, "value": 4},
	{"name": "Waterlogged Letter", "weight": 5, "min": 1, "max": 1, "value": 1},
	{"name": "Sewing Kit", "weight": 4, "min": 1, "max": 1, "value": 5},
	{"name": "Whetstone", "weight": 3, "min": 1, "max": 1, "value": 7},
	{"name": "Signal Flare", "weight": 3, "min": 1, "max": 1, "value": 9},
	{"name": "Cracked Pocket Mirror", "weight": 2, "min": 1, "max": 1, "value": 6},
	{"name": "Bone Charm", "weight": 2, "min": 1, "max": 1, "value": 8},
	{"name": "Strange Key", "weight": 1, "min": 1, "max": 1, "value": 12},
]

const TOWN_ITEMS := [
	{"name": "Tinned Rations", "weight": 9, "min": 1, "max": 3, "value": 2},
	{"name": "Faded Photograph", "weight": 7, "min": 1, "max": 1, "value": 2},
	{"name": "Pocket Watch", "weight": 4, "min": 1, "max": 1, "value": 9},
	{"name": "Bloodstained Diary", "weight": 2, "min": 1, "max": 1, "value": 6},
	{"name": "Wedding Ring", "weight": 1, "min": 1, "max": 1, "value": 20},
]

const GRAVEYARD_ITEMS := [
	{"name": "Bone Fragments", "weight": 9, "min": 1, "max": 4, "value": 1},
	{"name": "Grave Dirt", "weight": 8, "min": 1, "max": 3, "value": 1},
	{"name": "Mourning Veil", "weight": 6, "min": 1, "max": 2, "value": 3},
	{"name": "Silver Locket", "weight": 3, "min": 1, "max": 1, "value": 10},
	{"name": "Cracked Headstone Shard", "weight": 1, "min": 1, "max": 1, "value": 16},
]

const GAS_STATION_ITEMS := [
	{"name": "Sump Oil", "weight": 10, "min": 1, "max": 4, "value": 2},
	{"name": "Jerky Twist", "weight": 8, "min": 1, "max": 2, "value": 2},
	{"name": "Cinder Distillate", "weight": 7, "min": 1, "max": 2, "value": 6},
	{"name": "Spark Cell", "weight": 4, "min": 1, "max": 1, "value": 8},
	{"name": "Faded Road Atlas", "weight": 1, "min": 1, "max": 1, "value": 12},
]

const SCRAP_YARD_ITEMS := [
	{"name": "Twisted Rail Plate", "weight": 10, "min": 1, "max": 3, "value": 2},
	{"name": "Rivet Bundle", "weight": 8, "min": 1, "max": 4, "value": 1},
	{"name": "Cracked Gear", "weight": 6, "min": 1, "max": 2, "value": 4},
	{"name": "Welding Torch Head", "weight": 2, "min": 1, "max": 1, "value": 10},
	{"name": "Salvaged Axle", "weight": 1, "min": 1, "max": 1, "value": 18},
]

const POOLS := {
	"town": UNIVERSAL_POOL + TOWN_ITEMS,
	"graveyard": UNIVERSAL_POOL + GRAVEYARD_ITEMS,
	"gas_station": UNIVERSAL_POOL + GAS_STATION_ITEMS,
	"scrap_yard": UNIVERSAL_POOL + SCRAP_YARD_ITEMS,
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
