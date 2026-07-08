extends Node
class_name Inventory

## Simple slot-based inventory. Each slot is either null (empty) or a
## {"name": String, "quantity": int, "value": int} dictionary. No item
## icons or types yet — those arrive with the first real loot items.

signal changed

const SLOT_COUNT := 8

var slots: Array = []

func _init() -> void:
	slots.resize(SLOT_COUNT)

# Stacks onto a matching slot if one exists, otherwise fills the first empty
# slot. Returns false if the inventory is full and the item couldn't fit.
# value is per-item-type worth (see LootTable) — 0 for anything that doesn't
# have one defined yet, not omitted, so every slot has the field.
func add_item(item_name: String, quantity: int, value: int = 0) -> bool:
	for slot in slots:
		if slot != null and slot["name"] == item_name:
			slot["quantity"] += quantity
			changed.emit()
			return true
	var empty_idx := slots.find(null)
	if empty_idx == -1:
		return false
	slots[empty_idx] = {"name": item_name, "quantity": quantity, "value": value}
	changed.emit()
	return true

func remove_slot(index: int) -> void:
	if index >= 0 and index < slots.size():
		slots[index] = null
		changed.emit()
