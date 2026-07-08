extends Node
class_name Inventory

## Simple slot-based inventory. Each slot is either null (empty) or a
## {"name": String, "quantity": int} dictionary. No item definitions or
## icons yet — those arrive with the first real loot items.

signal changed

const SLOT_COUNT := 8

var slots: Array = []

func _init() -> void:
	slots.resize(SLOT_COUNT)

# Stacks onto a matching slot if one exists, otherwise fills the first empty
# slot. Returns false if the inventory is full and the item couldn't fit.
func add_item(item_name: String, quantity: int) -> bool:
	for slot in slots:
		if slot != null and slot["name"] == item_name:
			slot["quantity"] += quantity
			changed.emit()
			return true
	var empty_idx := slots.find(null)
	if empty_idx == -1:
		return false
	slots[empty_idx] = {"name": item_name, "quantity": quantity}
	changed.emit()
	return true

func remove_slot(index: int) -> void:
	if index >= 0 and index < slots.size():
		slots[index] = null
		changed.emit()
