extends Node2D
class_name HealthBar

## Reusable health/status bar visual. Doesn't own a health value itself —
## the owning script (TrainCar, Enemy, ...) tracks HP and reports it in via
## set_fraction() whenever it changes.

@export var bar_width := 50.0
@export var bar_height := 6.0
@export var offset := Vector2(0, -34)
## If true, cancels the parent's rotation each frame so the bar stays
## screen-upright instead of turning with whatever it's attached to.
## Enemies spin quickly while chasing (unreadable if attached); the train
## turns gently enough along rail curves to look natural staying rigid.
@export var lock_upright := false

# Deliberately more saturated than the palette's muted Horror/Danger accents
# (e.g. Toxic Green, #8AA03D) — those read as olive/yellow-ish on their own,
# and get washed further under the world's warm lighting, making tiers hard
# to tell apart. A status readout prioritizes legibility over palette purity.
const _COLOR_HEALTHY := Color(0.29, 0.65, 0.29, 1)
const _COLOR_WARNING := Color(0.85, 0.70, 0.15, 1)
const _COLOR_CRITICAL := Color(0.80, 0.20, 0.20, 1)

var _frac := 1.0

@onready var _bar_fill: Polygon2D = $BarFill
@onready var _bar_bg: Polygon2D = $BarBackground
@onready var _anchor := get_parent() as Node2D

func _ready() -> void:
	position = offset
	# Background is static (doesn't deplete), but its size still needs to
	# match whatever bar_width/bar_height this instance was given — smaller
	# owners (Enemy) override these from the scene's stored 50x6 default.
	_bar_bg.polygon = PackedVector2Array([
		Vector2(-bar_width * 0.5, -bar_height * 0.5),
		Vector2(bar_width * 0.5, -bar_height * 0.5),
		Vector2(bar_width * 0.5, bar_height * 0.5),
		Vector2(-bar_width * 0.5, bar_height * 0.5),
	])

func _process(_delta: float) -> void:
	if lock_upright and _anchor:
		global_position = _anchor.global_position + offset
		global_rotation = 0.0
	_redraw()

func set_fraction(frac: float) -> void:
	_frac = clampf(frac, 0.0, 1.0)

func _redraw() -> void:
	var fill_width := bar_width * _frac
	_bar_fill.polygon = PackedVector2Array([
		Vector2(-bar_width * 0.5, -bar_height * 0.5),
		Vector2(-bar_width * 0.5 + fill_width, -bar_height * 0.5),
		Vector2(-bar_width * 0.5 + fill_width, bar_height * 0.5),
		Vector2(-bar_width * 0.5, bar_height * 0.5),
	])
	if _frac >= 0.7:
		_bar_fill.color = _COLOR_HEALTHY
	elif _frac >= 0.4:
		_bar_fill.color = _COLOR_WARNING
	else:
		_bar_fill.color = _COLOR_CRITICAL
