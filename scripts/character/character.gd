extends CharacterBody2D
class_name Character

enum State { ON_FOOT, DRIVING }

## No weapon system exists yet — WeaponType and the attack_* vars below are
## the seam for one. "Fists" are just the UNARMED default; equipping a
## weapon later should mean setting equipped_weapon_type and overwriting
## attack_range/attack_damage/attack_cooldown_duration/attack_angle_degrees
## from that weapon's data, nothing else here should need to change.
enum WeaponType { UNARMED, MELEE, RANGED }

const WALK_SPEED := 200.0
const BOARD_DISTANCE := 80.0
const MAX_HEALTH := 100
const FIST_RANGE := 55.0
const FIST_DAMAGE := 8
const FIST_COOLDOWN := 0.45
const FIST_ANGLE_DEGREES := 150.0

var state := State.ON_FOOT
var inventory := Inventory.new()
var health := MAX_HEALTH
var equipped_weapon_type := WeaponType.UNARMED
var attack_range := FIST_RANGE
var attack_damage := FIST_DAMAGE
var attack_cooldown_duration := FIST_COOLDOWN
var attack_angle_degrees := FIST_ANGLE_DEGREES
var _train = null
var _loot_ui = null
var _attack_cooldown := 0.0

@onready var visual: Polygon2D = $Visual
@onready var _collision: CollisionShape2D = $Collision
@onready var _range_indicator: Polygon2D = $AttackRangeIndicator

func setup(train: Node, loot_ui: Node = null) -> void:
	_train = train
	_loot_ui = loot_ui

func _ready() -> void:
	# Registered here rather than in project.godot's [input] block — no
	# editor session available to verify hand-written InputMap resource
	# syntax against, and this is just as easy to read and change.
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
		var mouse_event := InputEventMouseButton.new()
		mouse_event.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mouse_event)
		var key_event := InputEventKey.new()
		key_event.physical_keycode = KEY_F
		InputMap.action_add_event("attack", key_event)
	_update_range_indicator()

func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	match state:
		State.ON_FOOT:
			_handle_walk()
			_check_board_or_interact_input()
			_check_attack_input()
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

func _check_attack_input() -> void:
	if not Input.is_action_just_pressed("attack"):
		return
	if _loot_ui and _loot_ui.visible:
		return
	if _attack_cooldown > 0.0:
		return
	_attack_cooldown = attack_cooldown_duration
	var forward := Vector2.RIGHT.rotated(rotation)
	var half_angle := deg_to_rad(attack_angle_degrees) * 0.5
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy == null:
			continue
		var to_enemy := enemy.global_position - global_position
		if to_enemy.length() > attack_range:
			continue
		# Cone check, not a facing-agnostic radius: only enemies within
		# attack_angle_degrees of where the character is actually facing
		# count as hit, matching a swing/thrust rather than an omnidirectional
		# pulse.
		if absf(forward.angle_to(to_enemy)) > half_angle:
			continue
		enemy.take_damage(attack_damage)

func take_damage(amount: int) -> void:
	# While driving, the train takes the hit instead of the player — you're
	# protected inside it, but it isn't invincible.
	if state == State.DRIVING and _train and _train.has_method("take_damage"):
		_train.take_damage(amount)
		return
	health = maxi(health - amount, 0)
	if health <= 0:
		_respawn()

func _respawn() -> void:
	health = MAX_HEALTH
	if _train:
		var perp := Vector2.RIGHT.rotated(_train.rotation + PI / 2.0)
		position = _train.position + perp * 60.0

# Rebuilds the reach cone from attack_range/attack_angle_degrees and
# refreshes its visibility. Call again after a future weapon-equip changes
# either, in addition to the state-change call sites below (_board/_unboard).
func _update_range_indicator() -> void:
	_range_indicator.polygon = _build_cone_polygon(attack_range, attack_angle_degrees)
	# Only shown unarmed or melee — a ranged weapon wouldn't have a fixed
	# melee reach to advertise, and attacking is ON_FOOT-only anyway.
	_range_indicator.visible = state == State.ON_FOOT and equipped_weapon_type != WeaponType.RANGED

# A filled pie-slice matching the actual _check_attack_input() hit check —
# apex at the character's own position (local +X is "forward", the same
# convention _check_attack_input() and _handle_walk() already use), arcing
# from -half_angle to +half_angle. Being a child of Character, it inherits
# the character's rotation automatically, same as Visual does.
func _build_cone_polygon(radius: float, angle_degrees: float, segments: int = 16) -> PackedVector2Array:
	var half_angle := deg_to_rad(angle_degrees) * 0.5
	var points := PackedVector2Array()
	points.append(Vector2.ZERO)
	for i in segments + 1:
		var t := float(i) / float(segments)
		var angle := lerpf(-half_angle, half_angle, t)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points

func _check_unboard_input() -> void:
	if Input.is_action_just_pressed("ui_accept"):
		_unboard()

func _board() -> void:
	state = State.DRIVING
	visual.visible = false
	# The train has no collider of its own (it moves along a fixed path, not
	# physics) — without disabling this, the character's leftover capsule
	# still physically blocks enemies while driving, letting them get close
	# enough to register contact from only whichever angle the capsule's
	# shape happens to leave open (observed as "only from behind").
	_collision.disabled = true
	_train.set_player_controlled(true)
	_update_range_indicator()

func _unboard() -> void:
	state = State.ON_FOOT
	# Place character perpendicular to the train's heading
	var perp := Vector2.RIGHT.rotated(_train.rotation + PI / 2.0)
	position = _train.position + perp * 60.0
	rotation = 0.0
	visual.visible = true
	_collision.disabled = false
	_train.set_player_controlled(false)
	_train.stop()
	_update_range_indicator()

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
