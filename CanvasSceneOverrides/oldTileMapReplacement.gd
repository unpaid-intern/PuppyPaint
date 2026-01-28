
extends Node2D

export var width := 200
export var height := 200
var isvisible

var Mommy # mommyyy???  yeah im keeping this in the final version of easel. 

var image: Image
var texture: ImageTexture

# For outgoing integer matching (excluding rainbow)
var color_to_id := {
	Color8(255, 238, 218, 255):  0,
	Color8(  5,  11,  21, 255):  1,
	Color8(172,   0,  41, 255):  2,
	Color8(  0, 133, 131, 255):  3,
	Color8(230, 157,   0, 255):  4,
	Color8(125, 162,  36, 255):  6
}

# For incoming integers
var color_map := {
	-1: Color8(  0,   0,   0,   0),
	 0: Color8(255, 238, 218, 255),
	 1: Color8(  5,  11,  21, 255),
	 2: Color8(172,   0,  41, 255),
	 3: Color8(  0, 133, 131, 255),
	 4: Color8(230, 157,   0, 255),
	 #5: Color8(255,   0, 255, 255), 
# RGB color, infuriatingly doesnt really fit in a key like this
# also like, 5??? wtf?? why not 6, at least. 6 is green??? 
# that always bothered me, out of all the things lamedev has done
# putting rainbow chalk before green is the worst
# that and banning the word "girls" if you turn chat filtering on.. whah?

	 6: Color8(125, 162,  36, 255), # green :(

# Account for other clients using chalks for some reason idk. LOL.
# this wont ever even... get more downloads than chalks, actully. 
# the game is smaller now, maybe not such a bad idea to account for.
	 7: Color8(163, 178, 210, 255),
	 8: Color8(214, 206, 194, 255),
	 9: Color8(191, 222, 216, 255),
	10: Color8(169, 196, 132, 255),
	11: Color8( 93, 147, 123, 255),
	12: Color8(162, 166, 169, 255),
	13: Color8(119, 127, 143, 255),
	14: Color8(234, 178, 129, 255),
	15: Color8(234, 114, 134, 255),
	16: Color8(244, 164, 191, 255),
	17: Color8(160, 124, 167, 255),
	18: Color8(191, 121, 109, 255),
	19: Color8(245, 209, 182, 255),
	20: Color8(227, 225, 159, 255),
	21: Color8(255, 223,   0, 255),
	22: Color8(255, 191,   0, 255),
	23: Color8(196, 180,  84, 255),
	24: Color8(245, 222, 179, 255),
	25: Color8(244, 196,  48, 255),
	26: Color8(  0, 255, 255, 255),
	27: Color8(137, 207, 240, 255),
	28: Color8( 77,  77, 255, 255),
	29: Color8(  0,   0, 139, 255),
	30: Color8( 65, 105, 225, 255),
	31: Color8(  0, 103,  66, 255),
	32: Color8( 76, 187,  23, 255),
	33: Color8( 46, 111,  64, 255),
	34: Color8( 46, 139,  87, 255),
	35: Color8(192, 192, 192, 255),
	36: Color8(129, 133, 137, 255),
	37: Color8(137, 148, 153, 255),
	38: Color8(112, 128, 144, 255),
	39: Color8(255, 165,   0, 255),
	40: Color8(255, 140,   0, 255),
	41: Color8(215, 148,  45, 255),
	42: Color8(255,  95,  31, 255),
	43: Color8(204, 119,  34, 255),
	44: Color8(255, 105, 180, 255),
	45: Color8(255,  16, 240, 255),
	46: Color8(170,  51, 106, 255),
	47: Color8(244, 180, 196, 255),
	48: Color8(149,  53,  83, 255),
	49: Color8(216, 191, 216, 255),
	50: Color8(127,   0, 255, 255),
	51: Color8(128,   0, 128, 255),
	52: Color8(255,  36,   0, 255),
	53: Color8(255,  68,  51, 255),
	54: Color8(165,  42,  42, 255),
	55: Color8(145,  56,  49, 255),
	56: Color8(255,   0,   0, 255),
	57: Color8( 59,  34,  25, 255),
	58: Color8(161, 110,  75, 255),
	59: Color8(212, 170, 120, 255),
	60: Color8(230, 188, 152, 255),
	61: Color8(255, 231, 209, 255)
}

var color_map_length = 62
var SAFE_OFFSET = color_map_length + 1
#for conversion over network and vice versa
var COLOR_LEVELS
var COLOR_BITS
var COLOR_MASK

const RAINBOW_STEPS := 36
const STEP_INTERVAL_MS := 500
var rgb_update_time_yay = false
var rgb_update_color_yay = Color8(255,   0,   0, 255)
var rgb_chalk_index := 0  


# Dicts where all the pixel data is stored (there will never be duplicate positions between these two)
var pixel_data_map  := {} # all cells in which ... there is a color idk lol (not empty)
var rgb_chalk_positions := {}  # and the ones with the rainbow fuckery

# dictionaries are sooo cool. i shouldve started using them a while ago. speed things up so much
# shoot guess me and lamedev arent so different

var conversion_thread := Thread.new() #speed things up a bit! VROOOM
var conversion_busy := false

var incoming_int_pixels := [] # [pos, int]
var pending_pixels := [] # [pos, Color8]


# [pos, int] to be sent over the networkkk
var vanilla_pixels_to_send := [] #will have 
var modded_pixels_to_send := []  


var canvas_id
var default_canvas
#below need to be assigned at runtime
var host_uses_easel = false #temporary until can be determined
var vanilla_compat = true


func _ready() -> void:
	Mommy = get_tree().get_nodes_in_group("Mommy")[0] #Mommy??
	PlayerData.connect("_chalk_recieve", self, "set_pixel_array")
	Network.connect("_new_player_join", self, "update_joiner")
	name = "TileMap"
	image = Image.new()
	image.create(width, height, false, Image.FORMAT_RGBA8)
	image.lock()
	image.fill(Color(0, 0, 0, 0))
	image.unlock()
	
	vanilla_compat = Mommy.Vanilla_Friendly_RGB_Colors #CONFIG
	
	COLOR_LEVELS = Mommy.COLOR_LEVELS
	COLOR_BITS = int(log(COLOR_LEVELS) / log(2))
	COLOR_MASK = COLOR_LEVELS - 1
	
	var RAINBOWPAIN = get_tree().get_nodes_in_group("RainbowManager")[0]
	RAINBOWPAIN.connect("rgb_tick_color", self, "_on_global_rgb_tick")
	
	texture = ImageTexture.new()
	texture.create_from_image(image)

	$CanvasSprite.texture = texture
	$CanvasSprite.position = Vector2.ZERO
	$CanvasSprite.scale = Vector2.ONE
	$CanvasSprite.position = Vector2(100, 100)
	
	if get_parent().get_parent().get_parent().name != "CanvasManager": #hail mary
		canvas_id = get_parent().get_parent().get_parent().actor_id 
		default_canvas = true
		var Manager = get_tree().get_nodes_in_group("CanvasManager")[0]
		Manager.replacement_tilemap_nodes[canvas_id] = self


func _on_global_rgb_tick(new_color):
	rgb_update_color_yay = new_color
	if rgb_chalk_positions.empty() || !isvisible:
		return
	rgb_update_time_yay  = true


# its almost too convinient how this game lends itself to modding canvases and chalk
# glad this is what ive been most interested in
# somehow making this has been harder than stamps... all for a couple people
# its worth it, of course. its nice when people use something you make. i love you, couple people who will appreciate this
# ...
# writing long irrelevant comments is fun
# maybe ill do it more, its a funny place to do it... gets lonely working on stuff like this
# webfishing is beautiful in its fragility

#for pre "processed" arrays ready for pending pixels
func set_pixel_array_color8(pixels: Array, id = canvas_id) -> void:
	if id != canvas_id or pixels.empty():
		return
	for entry in pixels:
		var pos = entry[0]
		var col8 = entry[1]
		if col8 != rgb_update_color_yay and rgb_chalk_positions.has(pos):
			rgb_chalk_positions.erase(pos)
		pending_pixels.append([pos, col8])



# where the magic happens, absolutely ensures no incoming or outgoing data is lost!
func _process(delta: float) -> void:
	if pending_pixels.empty() and not rgb_update_time_yay and vanilla_pixels_to_send.empty():
		return

	var batch := []
	
	if not pending_pixels.empty():
		batch = pending_pixels.duplicate(true)
		pending_pixels.clear()
			
	if not batch.empty() || rgb_update_time_yay: #all changes to image are done ONCE per call here
		_apply_image_changes(batch, rgb_update_time_yay)
		rgb_update_time_yay = false

	if !vanilla_pixels_to_send.empty():
		var vanilla_outgoing = vanilla_pixels_to_send.duplicate(true)
		var modded_outgoing = modded_pixels_to_send.duplicate(true)
		vanilla_pixels_to_send.clear()
		modded_pixels_to_send.clear()
		if !vanilla_compat || modded_outgoing.empty():
			_send_canvas_update_packet(vanilla_outgoing, canvas_id)
		else:
			_send_friendly_canvas_update_packet(vanilla_outgoing, modded_outgoing)

func set_cell(x, y, intColor): #for mod compatability, namely the gameboy thingy idk. Very inefficient for our purposes.
	
	var color8 = unpack_color8(intColor) #might need to add a buffer depending on if this is expensive idk. for eli to figure out tbh lol
	incoming_int_pixels += [[Vector2(x, y), color8]]

func set_pixel_array(pixels, id = canvas_id) -> void:
	if id != canvas_id or pixels.empty():
		return
	incoming_int_pixels += pixels
	if not conversion_busy:
		conversion_busy = true
		var snap = incoming_int_pixels.duplicate(true)
		incoming_int_pixels.clear()
		conversion_thread.start(self, "_thread_convert_pixels", snap)

func _thread_convert_pixels(batch: Array) -> void:
	var rainbow = rgb_update_color_yay
	var out := []

	for entry in batch:
		var pos = entry[0]
		if pos.x < 1 || pos.x > width || pos.y < 1 || pos.y > height:
			continue
		var col_int = entry[1]
		var cd
		if col_int == 5:
			rgb_chalk_positions[pos] = true
			cd = rainbow
		else:
			rgb_chalk_positions.erase(pos)
			if color_map.has(col_int):
				cd = color_map[col_int]
			elif col_int < 0:
				cd = Color8(0, 0, 0, 0)
			else:
				var raw = col_int - SAFE_OFFSET
				var r = int(round((float((raw >> (COLOR_BITS * 2)) & COLOR_MASK) * 255.0) / (COLOR_LEVELS - 1)))
				var g = int(round((float((raw >> COLOR_BITS) & COLOR_MASK) * 255.0) / (COLOR_LEVELS - 1)))
				var b = int(round((float(raw & COLOR_MASK) * 255.0) / (COLOR_LEVELS - 1)))
				cd = Color8(r, g, b, 255)
		out.append([pos, cd])
	call_deferred("_on_pixels_converted", out)


func _on_pixels_converted(converted: Array) -> void:
	conversion_thread.wait_to_finish()
	conversion_busy = false
	pending_pixels += converted
	if not incoming_int_pixels.empty():
		conversion_busy = true
		var snap = incoming_int_pixels.duplicate(true)
		incoming_int_pixels.clear()
		conversion_thread.start(self, "_thread_convert_pixels", snap)


func _apply_image_changes(batch: Array, RGBTick: bool) -> void:
	image.lock()
	if not batch.empty():	
		for entry in batch:
			var pos = entry[0]
			var cd  = entry[1]
			if cd.a == 0:
				pixel_data_map.erase(pos)
				rgb_chalk_positions.erase(pos)
				image.set_pixel(pos.x, pos.y, cd)
			elif !rgb_chalk_positions.has(pos):
				pixel_data_map[pos] = cd
			image.set_pixel(pos.x, pos.y, cd)

	if RGBTick and not rgb_chalk_positions.empty():
		for pos in rgb_chalk_positions.keys():
			image.set_pixel(pos.x, pos.y, rgb_update_color_yay)

	image.unlock()
	texture.set_data(image)


# Clears the entire canvas
func clear() -> void:
	image.lock()
	image.fill(Color(0, 0, 0, 0))
	image.unlock()
	texture.set_data(image)


# Emulates TileMap.get_used_cells()
func get_used_cells() -> Array:
	var used := pixel_data_map.keys()
	for pos in rgb_chalk_positions.keys():
		used.append(pos)
	return used

# Returns true if the cell at pos is usd
func is_cell_used(pos: Vector2) -> bool:
	if pixel_data_map.has(pos) or rgb_chalk_positions.has(pos):
		return true
	else:
		return false

func get_rgba_at(pos: Vector2):
	var key = Vector2(int(pos.x), int(pos.y))
	if rgb_chalk_positions.has(key):
		return
	if pixel_data_map.has(key):
		var col8 = pixel_data_map[key]
		return pixel_data_map[key]
	return false


# Unpacks int back into a Color8
func unpack_color8(col_int: int) -> Color:
	if col_int < 0:
		return Color8(0, 0, 0, 0)
	if color_map.has(col_int):
		return color_map[col_int]
	if col_int == 5:
		return rgb_update_color_yay
	var raw = col_int - SAFE_OFFSET
	var r = int(round((float((raw >> 10) & 0x1F) * 255.0) / 31.0))
	var g = int(round((float((raw >> 5) & 0x1F) * 255.0) / 31.0))
	var b = int(round((float(raw & 0x1F) * 255.0) / 31.0))
	return Color8(r, g, b, 255)

#COLOR CONVERSION TO INTEGERS
func pack_color8(col8: Color) -> int:
	if col8 == Color(0,0,0,0):
		return -1
	if color_to_id.has(col8):
		return color_to_id[col8]
	var r = int(round(clamp(col8.r * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
	var g = int(round(clamp(col8.g * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
	var b = int(round(clamp(col8.b * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
	var col_int = ((r << (COLOR_BITS * 2)) | (g << COLOR_BITS) | b) + SAFE_OFFSET
	return col_int

# pixels: Array of [Vector2, int]
# returns Array of [Vector2, Color8]
func convert_pixeldata_color8(pixels: Array) -> Array:
	var output := []
	for entry in pixels:
		var pos = entry[0]
		var col_int = entry[1]
		var cd
		if col_int < 0:
			cd = Color8(0, 0, 0, 0)
		elif color_map.has(col_int):
			cd = color_map[col_int]
		elif col_int == 5:
			cd = rgb_update_color_yay
		else:
			var raw = col_int - SAFE_OFFSET
			var r = int(round((float((raw >> 10) & 0x1F) * 255.0) / 31.0))
			var g = int(round((float((raw >> 5) & 0x1F) * 255.0) / 31.0))
			var b = int(round((float(raw & 0x1F) * 255.0) / 31.0))
			cd = Color8(r, g, b, 255)
		output.append([pos, cd])
	return output



# Exports all used cells
func export_pixel_data() -> Array:
	var data := []
	for key in pixel_data_map.keys():
		var col8 = pixel_data_map[key]
		var col_int: int = pack_color8(col8)
		data.append([key, col_int])
	for key in rgb_chalk_positions.keys():
		data.append([key, 5])
	return data


# Exports mapping to closest vanilla color 
func export_pixel_data_vanilla() -> Array:
	var data := []
	for key in pixel_data_map.keys():
		var col8 = pixel_data_map[key]
		var best_id = -1
		var best_dist = INF
		for vanilla_col in color_to_id.keys():
			if col8 == vanilla_col:
				best_id = color_to_id[vanilla_col]
				best_dist = -1
				break
			var dr = vanilla_col.r8 - col8.r8
			var dg = vanilla_col.g8 - col8.g8
			var db = vanilla_col.b8 - col8.b8
			var dist = dr*dr + dg*dg + db*db
			if dist < best_dist:
				best_dist = dist
				best_id = color_to_id[vanilla_col]
		data.append([key, best_id])
	for key in rgb_chalk_positions.keys():
		data.append([key, 5])
	return data



# pixels: Array of [Vector2, Color8]
# returns Array of [Vector2, int], only sending changed pixels if filter_duplicates is true
func convert_pixeldata_int(pixels: Array) -> Array:
	var output := []
	for entry in pixels:
		var pos = entry[0]
		var col8 = entry[1]
		var col_int: int
		
		if col8 == Color(0,0,0,0):
			col_int = -1
		elif color_to_id.has(col8):
			col_int = color_to_id[col8]
		else:
			var r = int(round(clamp(col8.r * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
			var g = int(round(clamp(col8.g * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
			var b = int(round(clamp(col8.b * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
			col_int = ((r << (COLOR_BITS * 2)) | (g << COLOR_BITS) | b) + SAFE_OFFSET
		
		output.append([pos, col_int])
	return output
	
	
# Converts an array of [Vector2, Color8] into two arrays:
#  - vanilla_output: [Vector2, int] using the closest vanilla chalk id (or -1 for erase)
#  - modded_output : [Vector2, int] using full-color packed ints (or -1 for erase)
# Returns: [vanilla_output, modded_output]
func convert_modded_arrays(data: Array) -> Array:
	var modded_output := []
	var vanilla_output := []
	for entry in data:
		var pos = entry[0]
		var col8: Color = entry[1]
		var mod_col_int: int
		var vanilla_id: int

		if col8 == Color(0, 0, 0, 0):
			# transparent/erase
			mod_col_int = -1
			vanilla_id = -1
		elif color_to_id.has(col8):
			# exact vanilla color
			mod_col_int = color_to_id[col8]
			vanilla_id = mod_col_int
		else:
			# pack full color into int
			var r = int(round(clamp(col8.r * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
			var g = int(round(clamp(col8.g * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
			var b = int(round(clamp(col8.b * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
			mod_col_int = ((r << (COLOR_BITS * 2)) | (g << COLOR_BITS) | b) + SAFE_OFFSET

			# find nearest vanilla id
			var best_dist := INF
			var best_id := -1
			for c8 in color_to_id.keys():
				var dr = c8.r8 - col8.r8
				var dg = c8.g8 - col8.g8
				var db = c8.b8 - col8.b8
				var dist = dr * dr + dg * dg + db * db
				if dist < best_dist:
					best_dist = dist
					best_id = color_to_id[c8]
			vanilla_id = best_id

		modded_output.append([pos, mod_col_int])
		vanilla_output.append([pos, vanilla_id])

	return [vanilla_output, modded_output]

	
	
func filter_non_duplicates(arr: Array, dict: Dictionary) -> Array:
	var out := []
	for entry in arr:
		var pos = entry[0]
		if pos.x < 1 || pos.x > width || pos.y < 1 || pos.y > height:
			continue
		var color = entry[1]
		if not dict.has(pos) or dict[pos] != color:
			out.append(entry)
	return out


#Mixed array of [Vector2, Color8] and [Vector2, int] expected (with ints being in the color key)
func set_and_send(data):
	data = filter_non_duplicates(data, pixel_data_map)
	if data.empty():
		return
		
	set_pixel_array_color8(data) #set on the actual canvas
	
	# need to determine whether or not its worth it to cache modded colors
	# to save negligible processing time 
	var use_cache_offset = !host_uses_easel 

	if vanilla_compat:
		var array = convert_modded_arrays(data)
		vanilla_pixels_to_send += array[0]
		modded_pixels_to_send += array[1]
	else: #we dont care about vanilla compat
		vanilla_pixels_to_send += convert_pixeldata_int(data) 
			


func set_and_send_rainbow(data): #for the stupid rainbow chalk
	var to_send := []
	var to_send_cached := []
	var use_cache_offset = (vanilla_compat && !host_uses_easel  && default_canvas)
	
	for entry in data:
		var pos = entry[0]
		if pos.x < 0 or pos.x >= width or pos.y < 0 or pos.y >= height:
			continue
		if not rgb_chalk_positions.has(pos):
			rgb_chalk_positions[pos] = true
			pending_pixels.append([pos, rgb_update_color_yay])
			to_send.append(entry)

	if !to_send.empty():
		if vanilla_compat:
			vanilla_pixels_to_send += to_send
			modded_pixels_to_send += to_send
		else: #we dont care about vanilla compat
			vanilla_pixels_to_send += to_send


func _send_canvas_update_packet(canvasData, canvas_id):
	Network._send_P2P_Packet(
		{"type": "chalk_packet", "data": canvasData.duplicate(), "canvas_id": canvas_id},
		"peers",
		2,
		Network.CHANNELS.CHALK
	)

func _send_friendly_canvas_update_packet(vanilla_pixels, modded_pixels):
	var cnt = Steam.getNumLobbyMembers(Mommy.lobby_id)
	var owners := []
	for i in range(cnt):
		var steam_id = int(Steam.getLobbyMemberByIndex(Mommy.lobby_id, i))
		if steam_id in Mommy.mod_user_id_array || steam_id == Network.KNOWN_GAME_MASTER:
			Network._send_P2P_Packet(
				{"type": "chalk_packet", "data": modded_pixels.duplicate(), "canvas_id": canvas_id},
				str(steam_id),
				2,
				Network.CHANNELS.CHALK
			)
		else:
			Network._send_P2P_Packet(
				{"type": "chalk_packet", "data": vanilla_pixels.duplicate(), "canvas_id": canvas_id},
				str(steam_id),
				2,
				Network.CHANNELS.CHALK
			)
			

#if ur the lobby host gotta find out if they have the mod and send them the right stuff right? stuff right stuff right 
func update_joiner(id):
	var steam_id = int(id)
	if Network.GAME_MASTER:

		if steam_id in Mommy.mod_user_id_array:
			#you get colors lol
			var pixel_data = export_pixel_data()
			
			Network._send_P2P_Packet(
				{"type": "chalk_packet", "data": pixel_data.duplicate(), "canvas_id": canvas_id},
				str(steam_id),
				2,
				Network.CHANNELS.CHALK
			)
		else:
			var pixel_data = export_pixel_data_vanilla()
			Network._send_P2P_Packet(
				{"type": "chalk_packet", "data": pixel_data.duplicate(), "canvas_id": canvas_id},
				str(steam_id),
				2,
				Network.CHANNELS.CHALK
			)

