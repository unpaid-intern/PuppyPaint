extends ColorPicker

# sad ill have to scrap all this because the color picker is so damn ugly

onready var Mommy = get_tree().get_nodes_in_group("Mommy")[0] #Mommy??
onready var COLOR_LEVELS = Mommy.COLOR_LEVELS
# onready var gamma = Mommy.GAMMA  # removed lol

onready var panel = $"../../../../PanelContainer" #nice not confusing at all, there is no better way to do this ...right?

signal color_updated

var selected_color := Color(1, 1, 1, 1)
var selected_r := 255
var selected_g := 255
var selected_b := 255
var selected_a := 255


func _ready() -> void:

	anchor_left   = 0
	anchor_right  = 1.0
	anchor_top    = 0
	anchor_bottom = 1.0
	margin_left   = 5
	margin_right  = -5
	margin_top    = 5
	margin_bottom = -5
	
	edit_alpha = false
	hsv_mode = false
	# starts white
	color = Color(1, 1, 1, 1)
	_on_color_changed(color)

	# send new color out
	connect("color_changed", self, "_on_color_changed")



# lol chatgbt wrote this quantize part cuz math is hard
# ive been stuck on network stuff for a while
# solution: 
# try to reduce possible integer range for tile values down from 9 digits to max 5 digits
# im sorry this is convoluted but it seems unavoidable unfortunately. at least it is working

# (gamma idea scrapped)

func quantize_color(color: Color) -> Color:
	var max_level := float(COLOR_LEVELS - 1)
	var r_idx := int(round(clamp(color.r, 0, 1) * max_level))
	var g_idx := int(round(clamp(color.g, 0, 1) * max_level))
	var b_idx := int(round(clamp(color.b, 0, 1) * max_level))
	return Color(
		r_idx / max_level,
		g_idx / max_level,
		b_idx / max_level,
		1.0 # Always full alpha !!
	)

func _on_color_changed(color: Color) -> void:
	var snapped_color = quantize_color(color)
	self.color = snapped_color

	selected_color = snapped_color
	selected_r = int(round(snapped_color.r * 255))
	selected_g = int(round(snapped_color.g * 255))
	selected_b = int(round(snapped_color.b * 255))
	selected_a = 255
	emit_signal("color_updated", Color8(selected_r, selected_g, selected_b, selected_a))

func set_selected_color(c) -> void:
	if c == null:
		return
	color = c


#Mouse pos
func cursor_over():
	return panel.is_cursor_over()
