extends CharacterBody2D
class_name Character

enum State { ON_FOOT, DRIVING }

const WALK_SPEED := 200.0
const BOARD_DISTANCE := 80.0

var state := State.ON_FOOT
var inventory := Inventory.new()
var _train = null
var _loot_ui = null

@onready var visual: Polygon2D = $Visual

func setup(train: Node, loot_ui: Node = null) -> void:
	_train = train
	_loot_ui = loot_ui

func _physics_process(delta: float) -> void:
	match state:
		State.ON_FOOT:
			_handle_walk()
			_check_board_or_interact_input()
		State.DRIVING:
			position = _train.position
			rotation = _train.rotation
			_check_unboard_input()

func _handle_walk() -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A): dir.x -= 1.0
	if Input.is_key_pressed(KEY_D): dir.x += 1.0
	if Input.is_key_pressed(KEY_W): dir.y -= 1.0
	if Input.is_key_pressed(KEY_S): dir.y += 1.0
	dir = dir.normalized()
	velocity = dir * WALK_SPEED
	move_and_slide()
	if dir != Vector2.ZERO:
		rotation = dir.angle()

func _check_board_or_interact_input() -> void:
	if not Input.is_action_just_pressed("ui_accept"):
		return
	if _loot_ui and _loot_ui.visible:
		return
	# Boarding the train takes priority over looting when both are in range.
	if _train and position.distance_to(_train.position) <= BOARD_DISTANCE:
		_board()
		return
	var target := _nearest_interactable()
	if target and _loot_ui:
		_loot_ui.open(target, self)

func _nearest_interactable() -> Interactable:
	var best: Interactable = null
	var best_dist := Interactable.INTERACT_RADIUS
	for node in get_tree().get_nodes_in_group("interactable"):
		var candidate := node as Interactable
		if candidate == null or not candidate.can_interact():
			continue
		var dist := global_position.distance_to(candidate.global_position)
		if dist <= best_dist:
			best_dist = dist
			best = candidate
	return best

func _check_unboard_input() -> void:
	if Input.is_action_just_pressed("ui_accept"):
		_unboard()

func _board() -> void:
	state = State.DRIVING
	visual.visible = false
	_train.set_player_controlled(true)

func _unboard() -> void:
	state = State.ON_FOOT
	# Place character perpendicular to the train's heading
	var perp := Vector2.RIGHT.rotated(_train.rotation + PI / 2.0)
	position = _train.position + perp * 60.0
	rotation = 0.0
	visual.visible = true
	_train.set_player_controlled(false)
	_train.stop()

func get_action_prompt() -> String:
	match state:
		State.DRIVING:
			return "Enter: exit train"
		State.ON_FOOT:
			if _train and position.distance_to(_train.position) <= BOARD_DISTANCE:
				return "Enter: board train"
			var target := _nearest_interactable()
			if target:
				return target.get_prompt()
	return ""
