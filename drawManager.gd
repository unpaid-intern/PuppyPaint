extends Node

var Mommy

# Vars below is just for other people to be able to convert between 
# colors and integers to be sent over network if they want. Already done in replacement tilemap
var color_map_length = 62
var SAFE_OFFSET = color_map_length + 1
var COLOR_LEVELS
var COLOR_BITS
var COLOR_MASK
var color_to_id := {
	Color8(255, 238, 218, 255):  0,
	Color8(  5,  11,  21, 255):  1,
	Color8(172,   0,  41, 255):  2,
	Color8(  0, 133, 131, 255):  3,
	Color8(230, 157,   0, 255):  4,
	Color8(125, 162,  36, 255):  6
}

# Called when the node enters the scene tree for the first time.
func _ready():
	add_to_group("DrawManager")
	
	Mommy = get_tree().get_nodes_in_group("Mommy")[0] #Mommy??
	COLOR_LEVELS = Mommy.COLOR_LEVELS
	COLOR_BITS = int(log(COLOR_LEVELS) / log(2))
	COLOR_MASK = COLOR_LEVELS - 1

#COLOR CONVERSION TO INTEGERS for other mods.
func colorToInt(col8: Color) -> int:
	if col8 == Color(0,0,0,0):
		return -1
	if color_to_id.has(col8):
		return color_to_id[col8]
	var r = int(round(clamp(col8.r * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
	var g = int(round(clamp(col8.g * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
	var b = int(round(clamp(col8.b * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
	var col_int = ((r << (COLOR_BITS * 2)) | (g << COLOR_BITS) | b) + SAFE_OFFSET
	return col_int
