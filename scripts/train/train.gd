extends Node2D

const MAX_SPEED := 500.0
const MAX_REVERSE_SPEED := 150.0
const ACCELERATION := 80.0
const BRAKING := 120.0
const FRICTION := 30.0

var speed := 0.0
var progress := 0.0
var player_controlled := false

var _rail = null

@onready var _train_light: PointLight2D = $TrainLight
@onready var _headlight_left: PointLight2D = $HeadlightLeft
@onready var _headlight_right: PointLight2D = $HeadlightRight
@onready var _car: TrainCar = $Car

func setup(rail: Node) -> void:
	_rail = rail

func _ready() -> void:
	# Shared by both headlights — identical cones, no reason to generate twice.
	var cone := HeadlightTexture.generate(640, 320)
	_headlight_left.texture = cone
	_headlight_right.texture = cone

func set_player_controlled(value: bool) -> void:
	player_controlled = value

func stop() -> void:
	speed = 0.0

# Duck-typed the same way Character.take_damage() is — whatever hits the
# train while it's occupied doesn't need to know a "car" exists underneath.
func take_damage(amount: int) -> void:
	_car.take_damage(amount)

func is_disabled() -> bool:
	return _car.is_destroyed()

func _process(delta: float) -> void:
	_apply_throttle(delta)
	progress += speed * delta

	if _rail == null:
		return

	var min_progress: float = _rail.get_min_progress()
	if progress < min_progress:
		progress = min_progress
		speed = maxf(speed, 0.0)

	var result: Array = _rail.get_position_and_direction(progress)
	position = result[0]
	var target_rotation := (result[1] as Vector2).angle()
	rotation = lerp_angle(rotation, target_rotation, clampf(10.0 * delta, 0.0, 1.0))
	_train_light.global_rotation = 0.0

func _apply_throttle(delta: float) -> void:
	if not player_controlled or is_disabled():
		speed = move_toward(speed, 0.0, FRICTION * delta)
		return
	if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W):
		speed = minf(speed + ACCELERATION * delta, MAX_SPEED)
	elif Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S):
		speed = maxf(speed - BRAKING * delta, -MAX_REVERSE_SPEED)
	else:
		speed = move_toward(speed, 0.0, FRICTION * delta)
