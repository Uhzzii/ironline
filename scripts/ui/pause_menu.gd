extends CanvasLayer

var _main_panel: VBoxContainer
var _options_panel: VBoxContainer
var _loot_ui = null

func setup(loot_ui: Node) -> void:
	_loot_ui = loot_ui

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build_ui()
	hide()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# The loot panel handles its own Escape-to-close; don't also toggle pause.
		if _loot_ui and _loot_ui.visible:
			return
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()

func open() -> void:
	_show_main()
	show()
	get_tree().paused = true

func close() -> void:
	hide()
	get_tree().paused = false

# --- UI construction ---

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.65)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 32)
	panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	margin.add_child(root_vbox)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	root_vbox.add_child(title)

	_gap(root_vbox, 12)

	_main_panel = VBoxContainer.new()
	_main_panel.add_theme_constant_override("separation", 8)
	root_vbox.add_child(_main_panel)
	_add_button(_main_panel, "Resume", _on_resume)
	_add_button(_main_panel, "Options", _on_options)
	_add_button(_main_panel, "Quit",   _on_quit)

	_options_panel = VBoxContainer.new()
	_options_panel.add_theme_constant_override("separation", 10)
	_options_panel.hide()
	root_vbox.add_child(_options_panel)

	var opts_title := Label.new()
	opts_title.text = "OPTIONS"
	opts_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	opts_title.add_theme_font_size_override("font_size", 20)
	_options_panel.add_child(opts_title)

	_gap(_options_panel, 8)

	# Fullscreen toggle
	var fs_row := HBoxContainer.new()
	_options_panel.add_child(fs_row)
	_row_label(fs_row, "Fullscreen")
	var fs_check := CheckButton.new()
	fs_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs_check.toggled.connect(_on_fullscreen_toggled)
	fs_row.add_child(fs_check)

	# Master volume slider
	var vol_row := HBoxContainer.new()
	_options_panel.add_child(vol_row)
	_row_label(vol_row, "Volume")
	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	vol_slider.custom_minimum_size = Vector2(120, 0)
	vol_slider.value_changed.connect(_on_volume_changed)
	vol_row.add_child(vol_slider)

	_gap(_options_panel, 8)
	_add_button(_options_panel, "Back", _show_main)

func _add_button(parent: Node, label: String, callback: Callable) -> void:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(0, 44)
	btn.pressed.connect(callback)
	parent.add_child(btn)

func _row_label(parent: Node, text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(lbl)

func _gap(parent: Node, height: int) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	parent.add_child(spacer)

# --- Panel switching ---

func _show_main() -> void:
	_main_panel.show()
	_options_panel.hide()

# --- Button callbacks ---

func _on_resume() -> void:
	close()

func _on_options() -> void:
	_main_panel.hide()
	_options_panel.show()

func _on_quit() -> void:
	get_tree().quit()

func _on_fullscreen_toggled(pressed: bool) -> void:
	if pressed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _on_volume_changed(value: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(value))
