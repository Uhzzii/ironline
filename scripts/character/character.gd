extends CharacterBody2D

enum State { ON_FOOT, DRIVING }

const WALK_SPEED := 200.0
const BOARD_DISTANCE := 80.0

var state := State.ON_FOOT
var _train = null

@onready var visual: Polygon2D = $Visual

func setup(train: Node) -> void:
	_train = train

func _physics_process(delta: float) -> void:
	match state:
		State.ON_FOOT:
			_handle_walk()
			_check_board_input()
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

func _check_board_input() -> void:
	if not Input.is_action_just_pressed("ui_accept"):
		return
	if _train and position.distance_to(_train.position) <= BOARD_DISTANCE:
		_board()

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
	return ""
