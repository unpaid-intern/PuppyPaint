extends Node
signal rgb_tick_color

const RAINBOW_STEPS := 36
const STEP_INTERVAL := 3 #changed from 0.5 to reduce lag lol TEMPORARY

var betterRGB = false setget set_better_rgb
const SMOOTH_FPS := 15.0
const SMOOTH_PERIOD := 16.0
const TARGET_LUMA := 1
const LUMA_GAIN_MIN := 1
const LUMA_GAIN_MAX := 1.5

# precomputed when betterRGB is true
var _smooth_colors := []
var _smooth_len := 0
var _smooth_idx := 0
var _timer : Timer = null

#for emulating default behavior
#These cycle asynchronously at two frames every second... took like 7 mins with a color picker :(
var RGB_CHALK_PAIN := [
	Color8(255,   0,   0, 255),  # ff0000
	Color8(255,  42,   0, 255),  # ff2a00
	Color8(255,  85,   0, 255),  # ff5500
	Color8(255, 128,   0, 255),  # ff8000
	Color8(255, 170,   0, 255),  # ffaa00
	Color8(255, 213,   0, 255),  # ffd500
	Color8(255, 255,   0, 255),  # ffff00
	Color8(212, 255,   0, 255),  # d4ff00
	Color8(170, 255,   0, 255),  # aaff00
	Color8(128, 255,   0, 255),  # 80ff00
	Color8( 85, 255,   0, 255),  # 55ff00
	Color8( 43, 255,   0, 255),  # 2bff00
	Color8(  1, 255,   0, 255),  # 01ff00
	Color8(  1, 255,  42, 255),  # 01ff2a
	Color8(  1, 255,  85, 255),  # 01ff55
	Color8(  1, 255, 128, 255),  # 01ff80
	Color8(  1, 255, 170, 255),  # 01ffaa
	Color8(  1, 255, 213, 255),  # 01ffd5
	Color8(  1, 255, 255, 255),  # 01ffff
	Color8(  0, 213, 255, 255),  # 00d5ff
	Color8(  0, 170, 255, 255),  # 00aaff
	Color8(  0, 128, 255, 255),  # 0080ff
	Color8(  0,  85, 255, 255),  # 0055ff
	Color8(  0,  42, 255, 255),  # 002aff
	Color8(  0,   0, 255, 255),  # 0000ff
	Color8( 43,   0, 255, 255),  # 2b00ff
	Color8( 85,   0, 255, 255),  # 5500ff
	Color8(128,   0, 255, 255),  # 8000ff
	Color8(170,   0, 255, 255),  # aa00ff
	Color8(212,   0, 255, 255),  # d400ff
	Color8(255,   0, 255, 255),  # ff00ff
	Color8(255,   0, 212, 255),  # ff00d4
	Color8(255,   0, 170, 255),  # ff00aa
	Color8(255,   0, 128, 255),  # ff0080
	Color8(255,   0,  85, 255),  # ff0055
	Color8(255,   0,  43, 255)   # ff002b
]

func _ready() -> void:
	add_to_group("RainbowManager")
	var Mommy = get_tree().get_nodes_in_group("Mommy")[0] #Mommy??

	# Create and wire timer once
	_timer = Timer.new()
	_timer.name = "RAINBOWTIMER"
	_timer.one_shot = false
	_timer.autostart = true
	add_child(_timer)
	_timer.connect("timeout", self, "_on_timeout")

	set_better_rgb(Mommy.Improved_Rainbow_Chalk)

func set_better_rgb(v: bool) -> void: #CONFIG
	betterRGB = v
	if betterRGB:
		_precompute_smooth()
		if _timer:
			_timer.wait_time = 1.0 / SMOOTH_FPS
	else:
		_smooth_colors.resize(0)
		_smooth_len = 0
		_smooth_idx = 0
		if _timer:
			_timer.wait_time = STEP_INTERVAL

func _precompute_smooth() -> void:
	var steps := int(SMOOTH_FPS * SMOOTH_PERIOD + 0.5)
	if steps < 1:
		steps = 1
	_smooth_colors.resize(steps)
	for i in range(steps):
		var t := float(i) / SMOOTH_FPS
		var h := fposmod((t / SMOOTH_PERIOD) + 0.02, 1.0)
		var s := 0.85
		var v := 0.90 + 0.03 * sin((t / 7.5) * TAU)
		_smooth_colors[i] = _hsv8_balanced(h, s, v)
	_smooth_len = steps
	_smooth_idx = 0

func _on_timeout() -> void:
	if betterRGB:
		if _smooth_len > 0:
			emit_signal("rgb_tick_color", _smooth_colors[_smooth_idx])
			_smooth_idx = (_smooth_idx + 1) % _smooth_len
	else:
		var elapsed_s = OS.get_ticks_msec() / 1000.0
		var idx = int(elapsed_s / STEP_INTERVAL) % RGB_CHALK_PAIN.size()
		emit_signal("rgb_tick_color", RGB_CHALK_PAIN[idx])

func _hsv8_balanced(h: float, s: float, v: float) -> Color:
	var c := Color.from_hsv(h, s, v, 1.0)
	var Y := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	var gain := clamp(TARGET_LUMA / max(Y, 0.001), LUMA_GAIN_MIN, LUMA_GAIN_MAX)
	c.r = clamp(c.r * gain, 0.0, 1.0)
	c.g = clamp(c.g * gain, 0.0, 1.0)
	c.b = clamp(c.b * gain, 0.0, 1.0)
	return Color8(int(c.r * 255.0), int(c.g * 255.0), int(c.b * 255.0), 255)
