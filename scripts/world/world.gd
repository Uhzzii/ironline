extends Node2D

@onready var train = $Train
@onready var character = $Character
@onready var rail_generator = $RailGenerator
@onready var chunk_manager = $ChunkManager
@onready var station_manager = $StationManager
@onready var location_manager = $LocationManager
@onready var loot_ui = $LootUI
@onready var hotbar_ui = $HotbarUI
@onready var pause_menu = $PauseMenu
@onready var speed_label: Label = $HUD/SpeedLabel
@onready var distance_label: Label = $HUD/DistanceLabel
@onready var action_label: Label = $HUD/ActionLabel
@onready var station_label: Label = $HUD/StationLabel

func _ready() -> void:
	train.setup(rail_generator)
	character.setup(train, loot_ui)
	chunk_manager.setup(self, character, rail_generator, location_manager)
	station_manager.setup(self, rail_generator)
	location_manager.setup(self, rail_generator)
	hotbar_ui.setup(character.inventory)
	pause_menu.setup(loot_ui)

func _process(_delta: float) -> void:
	rail_generator.update_for_train(train.progress)
	chunk_manager.update()
	speed_label.text = "Speed: %d px/s" % int(train.speed)
	distance_label.text = "Distance: %dm" % int(train.progress / 10)
	action_label.text = character.get_action_prompt()
	station_label.text = station_manager.update(train.progress)
	location_manager.update(train.progress)
