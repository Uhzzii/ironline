extends CharacterBody2D
class_name Enemy

## Simple chaser: closes on its target within CHASE_RADIUS and deals
## periodic contact damage. Spawned and owned by enemy_spawner.gd.

## Speed scales with how far the character (the chase target) has strayed
## from the start — not the train — for the same reason spawn frequency does
## in enemy_spawner.gd: tying it to the train would let a player leave the
## train behind and wander difficulty-free. Deliberately uncapped: the world
## is infinite, so the threat has to keep escalating forever too — staying
## ahead of it is meant to depend on train/player upgrades (not built yet),
## not on the danger topping out.
const SPEED_BASE := 90.0
const SPEED_SCALE := 0.018  # px/s of speed gained per px of target distance
const MAX_HEALTH := 20
const CONTACT_DAMAGE := 5
const CONTACT_RADIUS := 26.0
const CONTACT_COOLDOWN := 0.8
const CHASE_RADIUS := 900.0

var health := MAX_HEALTH
# Untyped (not Node2D) so .take_damage() can be called on it dynamically —
# same duck-typing convention character.gd uses for its own _train reference.
var _target = null
var _contact_timer := 0.0

@onready var _health_bar: HealthBar = $HealthBar

func _ready() -> void:
	add_to_group("enemy")

func setup(target: Node2D) -> void:
	_target = target

func _physics_process(delta: float) -> void:
	_contact_timer = maxf(_contact_timer - delta, 0.0)
	if _target == null:
		return

	var target_pos: Vector2 = _target.global_position
	var to_target: Vector2 = target_pos - global_position
	var dist := to_target.length()
	if dist <= CHASE_RADIUS and dist > 1.0:
		var speed := SPEED_BASE + target_pos.length() * SPEED_SCALE
		velocity = to_target.normalized() * speed
		rotation = to_target.angle()
	else:
		velocity = Vector2.ZERO
	move_and_slide()

	if dist <= CONTACT_RADIUS and _contact_timer <= 0.0:
		if _target.has_method("take_damage"):
			_target.take_damage(CONTACT_DAMAGE)
		_contact_timer = CONTACT_COOLDOWN

func take_damage(amount: int) -> void:
	health -= amount
	_health_bar.set_fraction(float(health) / float(MAX_HEALTH))
	if health <= 0:
		queue_free()
