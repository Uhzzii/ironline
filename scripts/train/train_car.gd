extends Node2D
class_name TrainCar

## Reusable per-car health. One instance owns one car's health — when
## multiple train cars exist, each gets its own TrainCar child and this
## script needs no changes to keep working per-car. Bar rendering itself
## lives in the shared HealthBar component (scripts/common/health_bar.gd).

const MAX_HEALTH := 200

var health := MAX_HEALTH

@onready var _health_bar: HealthBar = $HealthBar

func _process(_delta: float) -> void:
	_health_bar.set_fraction(float(health) / float(MAX_HEALTH))

func take_damage(amount: int) -> void:
	health = maxi(health - amount, 0)

func is_destroyed() -> bool:
	return health <= 0
