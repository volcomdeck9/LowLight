extends Node
## Lightning and its thunder (17 Dec 2026, the polish pass): main.gd's child Storm.
##
## The strike clock used to live inside sky.gdshader and post.gdshader (a hash of TIME), which a script cannot
## follow, so nothing could be heard. It lives here now, with the same rhythm (a chance every SLOT seconds, ODDS of
## them strike): both shaders read `bolt_age` (seconds since the strike began; 99 is none) and the sky reads
## `bolt_at` (where in its cloud deck). Each strike picks how far off it is, and `struck(distance)` tells sfx.gd,
## which plays the thunder that many seconds later at the speed of sound, a crack for the near ones.
## `strike(distance)` makes one now (tests). LOWLIGHT_SHOT pictures get none, so they stay the same every run.

signal struck(distance: float)

const SLOT := 7.0          # s between chances of a strike (as the shaders had it)
const ODDS := 0.45         # share of chances that strike
const NEAR := 500.0        # m: the closest a strike comes
const FAR := 4500.0        # m: the furthest that is still heard
const SPREAD := 4.5        # sky.gdshader cloud units either way from the centre of the deck
const LIT := 1.0           # s after a strike that the shaders still need updating

var main                   # main.gd: sky_material, post_material
var bolt_age := 99.0
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _still := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the sky flickers over the title and the phone too
	_rng.randomize()                          # weather, not world generation: it may differ each run
	_still = OS.get_environment("LOWLIGHT_SHOT") != ""
	_clock = _rng.randf() * SLOT


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= SLOT:
		_clock -= SLOT
		if not _still and _rng.randf() < ODDS:
			strike()
	if bolt_age < 99.0:
		bolt_age += delta
		if bolt_age > LIT:
			bolt_age = 99.0
		_send("bolt_age", bolt_age)


## A strike now, `distance` metres off (a random distance when negative; most strikes are well away).
func strike(distance := -1.0) -> void:
	if distance < 0.0:
		distance = lerpf(NEAR, FAR, pow(_rng.randf(), 0.8))
	bolt_age = 0.0
	if main != null and main.sky_material != null:
		main.sky_material.set_shader_parameter("bolt_at",
			Vector2(_rng.randf_range(-SPREAD, SPREAD), _rng.randf_range(-SPREAD, SPREAD)))
	_send("bolt_age", bolt_age)
	struck.emit(distance)


func _send(param: String, value: Variant) -> void:
	if main == null:
		return
	for m in [main.sky_material, main.post_material]:
		if m != null:
			m.set_shader_parameter(param, value)
