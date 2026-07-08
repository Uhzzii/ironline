extends Node2D
class_name Interactable

## Attached to lootable POI structures (buildings, graves, scrap piles, etc.)
## by location_manager.gd. Tracks per-instance looted state and exposes the
## query interface character.gd uses to find and prompt for nearby loot.

const INTERACT_RADIUS := 70.0

var poi_type: String = ""
var display_name: String = "Container"
## Action word shown in the prompt ("Enter: <verb> <display_name>") — most
## containers are "search"ed, but this reads oddly for something like a
## rock, which is "break"-ed instead.
var verb: String = "search"
var looted: bool = false

func _ready() -> void:
	add_to_group("interactable")

func can_interact() -> bool:
	return not looted

func get_prompt() -> String:
	if looted:
		return ""
	return "Enter: %s %s" % [verb, display_name]

# Marks the container looted and rolls its contents. Loot is drawn here,
# not at world-gen time, so the world stays stateless.
func interact() -> Array:
	if looted:
		return []
	looted = true
	return LootTable.roll(poi_type)
