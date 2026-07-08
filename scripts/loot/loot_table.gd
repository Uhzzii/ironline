extends RefCounted
class_name LootTable

## Weighted item pools per POI type. Empty for now — item entries are added
## here later. Each entry will look like {"name": "Scrap Metal", "weight": 5,
## "min": 1, "max": 3}.
const POOLS := {
	"town": [],
	"graveyard": [],
	"gas_station": [],
	"scrap_yard": [],
}

# Rolls the items found inside a container of the given POI type. Called at
# the moment a container is opened, not at world generation time.
static func roll(poi_type: String) -> Array:
	var pool: Array = POOLS.get(poi_type, [])
	if pool.is_empty():
		return []
	# TODO: weighted random draw once pools have entries.
	return []
