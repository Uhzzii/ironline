extends CanvasLayer

## Read-only display of the character's inventory slots along the bottom of
## the screen. Number keys 1-8 highlight a slot for now — there's no "use
## item" action yet since no item has an effect defined.

const SLOT_COUNT := 8
const SLOT_SIZE := 52.0
const SLOT_GAP := 6.0

const _IRON := Color(0.267, 0.294, 0.325)   # unselected border
const _CANDLE := Color(0.886, 0.816, 0.600) # selected border, matches train light tint

var _inventory: Inventory = null
var _slot_panels: Array = []
var _slot_labels: Array = []
var _selected := 0

func setup(inventory: Inventory) -> void:
	_inventory = inventory
	_inventory.changed.connect(_refresh)
	_refresh()

func _ready() -> void:
	layer = 1
	_build_ui()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode
		if key >= KEY_1 and key <= KEY_8:
			_selected = key - KEY_1
			_refresh()

func _build_ui() -> void:
	var total_width := SLOT_COUNT * SLOT_SIZE + (SLOT_COUNT - 1) * SLOT_GAP
	var row := HBoxContainer.new()
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -total_width * 0.5
	row.offset_right = total_width * 0.5
	row.offset_top = -100.0
	row.offset_bottom = -100.0 + SLOT_SIZE
	row.add_theme_constant_override("separation", int(SLOT_GAP))
	add_child(row)

	for i in SLOT_COUNT:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		row.add_child(panel)

		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(label)

		_slot_panels.append(panel)
		_slot_labels.append(label)

	_refresh()

func _refresh() -> void:
	for i in SLOT_COUNT:
		var slot = _inventory.slots[i] if _inventory != null and i < _inventory.slots.size() else null
		var label: Label = _slot_labels[i]
		label.text = "%s\nx%d" % [slot["name"], slot["quantity"]] if slot != null else ""
		_style_slot(_slot_panels[i], i == _selected)

func _style_slot(panel: PanelContainer, selected: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.1, 0.12, 0.75)
	style.set_border_width_all(2)
	style.border_color = _CANDLE if selected else _IRON
	panel.add_theme_stylebox_override("panel", style)
