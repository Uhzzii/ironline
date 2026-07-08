extends CanvasLayer

## Self-contained loot panel, built the same way as pause_menu.gd. Does not
## pause the game — the player can keep moving, which is what lets the
## "walked away" auto-close behave correctly.

const WALK_AWAY_DISTANCE := 140.0

var _title_label: Label
var _list_container: VBoxContainer
var _empty_label: Label
var _take_all_button: Button

var _interactable: Interactable = null
var _character: Character = null

func _ready() -> void:
	layer = 5
	_build_ui()
	hide()
	set_process(false)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if _character and _interactable \
			and _character.global_position.distance_to(_interactable.global_position) > WALK_AWAY_DISTANCE:
		close()

func open(interactable: Interactable, character: Character) -> void:
	_interactable = interactable
	_character = character
	_title_label.text = interactable.display_name
	_populate(interactable.interact())
	show()
	set_process(true)

func close() -> void:
	hide()
	set_process(false)
	_interactable = null
	_character = null

# --- UI construction ---

func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(280, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 24)
	panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(root_vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 22)
	root_vbox.add_child(_title_label)

	_gap(root_vbox, 8)

	_list_container = VBoxContainer.new()
	_list_container.add_theme_constant_override("separation", 4)
	root_vbox.add_child(_list_container)

	_empty_label = Label.new()
	_empty_label.text = "Nothing here."
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vbox.add_child(_empty_label)

	_gap(root_vbox, 8)

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(button_row)

	_take_all_button = Button.new()
	_take_all_button.text = "Take All"
	_take_all_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_take_all_button.pressed.connect(_on_take_all)
	button_row.add_child(_take_all_button)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.pressed.connect(close)
	button_row.add_child(close_btn)

func _gap(parent: Node, height: int) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	parent.add_child(spacer)

# --- Item list ---

func _populate(items: Array) -> void:
	for child in _list_container.get_children():
		child.queue_free()
	_empty_label.visible = items.is_empty()
	_take_all_button.visible = not items.is_empty()
	for item in items:
		_add_item_row(item)

func _add_item_row(item: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.set_meta("item", item)
	_list_container.add_child(row)

	var lbl := Label.new()
	lbl.text = "%s x%d" % [item.get("name", "Item"), item.get("quantity", 1)]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var take_btn := Button.new()
	take_btn.text = "Take"
	take_btn.pressed.connect(_on_take_item.bind(row))
	row.add_child(take_btn)

func _on_take_item(row: Control) -> void:
	var item: Dictionary = row.get_meta("item")
	_character.inventory.add_item(item.get("name", "Item"), item.get("quantity", 1), item.get("value", 0))
	# queue_free() is deferred, so check the count before removal.
	if _list_container.get_child_count() <= 1:
		_empty_label.visible = true
		_take_all_button.visible = false
	row.queue_free()

func _on_take_all() -> void:
	for row in _list_container.get_children():
		var item: Dictionary = row.get_meta("item")
		_character.inventory.add_item(item.get("name", "Item"), item.get("quantity", 1), item.get("value", 0))
		row.queue_free()
	_empty_label.visible = true
	_take_all_button.visible = false
