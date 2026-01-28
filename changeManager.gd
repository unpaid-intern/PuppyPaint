# ChangeManager.gd
# Autoload as "ChangeManager" AND/OR ensure it's in group "ChangeManager"
#
# TileMapReplacement nodes register themselves via:
#   ChangeManager.register_canvas(canvas_id, self, image, texture, width, height, default_canvas)
# and then call wrappers like:
#   ChangeManager.set_pixel_array(pixels, id)
#   ChangeManager.set_and_send(data, canvas_id)
#
# This script should replicate what each old per-canvas TileMap script did,
# but centrally, per-canvas state keyed by canvas_id.

extends Node
class_name ChangeManager

# ------------------------
# Global / shared
# ------------------------

var Mommy

# These are shared tables (you said you’ll keep the color math here)
var color_to_id := {
	Color8(255, 238, 218, 255):  0,
	Color8(  5,  11,  21, 255):  1,
	Color8(172,   0,  41, 255):  2,
	Color8(  0, 133, 131, 255):  3,
	Color8(230, 157,   0, 255):  4,
	Color8(125, 162,  36, 255):  6
}

var color_map := {
	-1: Color8(  0,   0,   0,   0),
	 0: Color8(255, 238, 218, 255),
	 1: Color8(  5,  11,  21, 255),
	 2: Color8(172,   0,  41, 255),
	 3: Color8(  0, 133, 131, 255),
	 4: Color8(230, 157,   0, 255),
	 6: Color8(125, 162,  36, 255),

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

var color_map_length := 62
var SAFE_OFFSET := color_map_length + 1

var COLOR_LEVELS
var COLOR_BITS
var COLOR_MASK

const RAINBOW_STEPS := 36
const STEP_INTERVAL_MS := 500
var rgb_update_color_yay := Color8(255, 0, 0, 255)

# Global runtime flags (same names)
var host_uses_easel := false
var vanilla_compat := true


# ------------------------
# Per-canvas state
# ------------------------

# Per-canvas dimensions / visibility
var width := {}       # canvas_id -> int
var height := {}      # canvas_id -> int
var isvisible := {}   # canvas_id -> bool

# Per-canvas render resources (owned by each TileMapReplacement node)
var image := {}       # canvas_id -> Image
var texture := {}     # canvas_id -> ImageTexture

# Per-canvas bookkeeping (same semantics as old script)
var rgb_update_time_yay := {}     # canvas_id -> bool
var pixel_data_map := {}          # canvas_id -> Dictionary(pos->Color8)
var rgb_chalk_positions := {}     # canvas_id -> Dictionary(pos->true)

# Per-canvas queues / threading
var conversion_thread := {}       # canvas_id -> Thread
var conversion_busy := {}         # canvas_id -> bool
var incoming_int_pixels := {}     # canvas_id -> Array [ [pos, int], ... ]
var pending_pixels := {}          # canvas_id -> Array [ [pos, Color8], ... ]

# Per-canvas outgoing
var vanilla_pixels_to_send := {}  # canvas_id -> Array [ [pos, int], ... ]
var modded_pixels_to_send := {}   # canvas_id -> Array [ [pos, int], ... ]

# Per-canvas metadata / references
var default_canvas := {}          # canvas_id -> bool
var canvas_nodes := {}            # canvas_id -> Node (optional)

# If packets arrive before the canvas is registered, buffer them here
var _buffered_int_packets := {}   # canvas_id -> Array [ [pos,int], ... ]

# PERF: track which canvases actually need work (instead of scanning all every frame)
var _dirty := {}                  # canvas_id -> true


# ------------------------
# Setup (central, replaces per-canvas _ready hooks)
# ------------------------

func _ready() -> void:
	add_to_group("ChangeManager")

	Mommy = get_tree().get_nodes_in_group("Mommy")[0]

	vanilla_compat = Mommy.Vanilla_Friendly_RGB_Colors
	COLOR_LEVELS = Mommy.COLOR_LEVELS
	COLOR_BITS = int(log(COLOR_LEVELS) / log(2))
	COLOR_MASK = COLOR_LEVELS - 1

	# Connect once instead of on every canvas node
	if !PlayerData.is_connected("_chalk_recieve", self, "set_pixel_array"):
		PlayerData.connect("_chalk_recieve", self, "set_pixel_array")

	if !Network.is_connected("_new_player_join", self, "update_joiner"):
		Network.connect("_new_player_join", self, "update_joiner")

	var rm = get_tree().get_nodes_in_group("RainbowManager")
	if rm.size() > 0 and !rm[0].is_connected("rgb_tick_color", self, "_on_global_rgb_tick"):
		rm[0].connect("rgb_tick_color", self, "_on_global_rgb_tick")

	set_process(true)


# ------------------------
# Registration from each TileMapReplacement
# ------------------------

func register_canvas(canvas_id, canvas_node, canvas_image: Image, canvas_texture: ImageTexture, w := 200, h := 200, is_default := true) -> void:
	canvas_nodes[canvas_id] = canvas_node

	width[canvas_id] = int(w)
	height[canvas_id] = int(h)
	isvisible[canvas_id] = true

	image[canvas_id] = canvas_image
	texture[canvas_id] = canvas_texture

	pixel_data_map[canvas_id] = {}
	rgb_chalk_positions[canvas_id] = {}
	rgb_update_time_yay[canvas_id] = false

	conversion_thread[canvas_id] = Thread.new()
	conversion_busy[canvas_id] = false
	incoming_int_pixels[canvas_id] = []
	pending_pixels[canvas_id] = []

	vanilla_pixels_to_send[canvas_id] = []
	modded_pixels_to_send[canvas_id] = []

	default_canvas[canvas_id] = is_default

	# If we buffered network packets before this canvas existed, apply them now.
	if _buffered_int_packets.has(canvas_id):
		var snap = _buffered_int_packets[canvas_id]
		_buffered_int_packets.erase(canvas_id)
		set_pixel_array(snap, canvas_id)


func set_canvas_visible(canvas_id, v: bool) -> void:
	isvisible[canvas_id] = v
	# If it becomes visible and has rainbow cells, force a refresh next tick
	if v and rgb_chalk_positions.has(canvas_id) and !rgb_chalk_positions[canvas_id].empty():
		rgb_update_time_yay[canvas_id] = true
		_mark_dirty(canvas_id)


func _ensure_canvas(canvas_id) -> bool:
	return image.has(canvas_id) and texture.has(canvas_id) and width.has(canvas_id) and height.has(canvas_id)


func _mark_dirty(canvas_id) -> void:
	_dirty[canvas_id] = true


# ------------------------
# Global RGB tick (same name)
# ------------------------

func _on_global_rgb_tick(new_color):
	rgb_update_color_yay = new_color

	# Mark canvases that need a rainbow refresh (same logic as old code)
	for cid in rgb_chalk_positions:
		if !isvisible.get(cid, true):
			continue
		var rgb_set: Dictionary = rgb_chalk_positions[cid]
		if rgb_set != null and !rgb_set.empty():
			rgb_update_time_yay[cid] = true
			_mark_dirty(cid)


# ------------------------
# Main loop (central replacement for per-canvas _process)
# ------------------------

func _process(_delta: float) -> void:
	if _dirty.empty():
		return

	# Copy keys because we may remove from _dirty inside the loop
	var ids := _dirty.keys()

	for id in ids:
		# If canvas vanished or not registered yet, skip
		if !_ensure_canvas(id):
			_dirty.erase(id)
			continue

		# Fast early-out like the old script
		if pending_pixels[id].empty() and !rgb_update_time_yay.get(id, false) and vanilla_pixels_to_send[id].empty():
			_dirty.erase(id)
			continue

		# PERF: swap buffers (avoid duplicate(true))
		var batch: Array = []
		if !pending_pixels[id].empty():
			batch = pending_pixels[id]
			pending_pixels[id] = []

		var do_rgb = rgb_update_time_yay.get(id, false)

		if !batch.empty() or do_rgb:
			_apply_image_changes(id, batch, do_rgb)
			rgb_update_time_yay[id] = false

		if !vanilla_pixels_to_send[id].empty():
			var vanilla_outgoing: Array = vanilla_pixels_to_send[id]
			var modded_outgoing: Array = modded_pixels_to_send[id]
			vanilla_pixels_to_send[id] = []
			modded_pixels_to_send[id] = []

			if !vanilla_compat or modded_outgoing.empty():
				_send_canvas_update_packet(vanilla_outgoing, id)
			else:
				_send_friendly_canvas_update_packet(vanilla_outgoing, modded_outgoing, id)

		# If more work got queued during processing, keep dirty; otherwise clear it
		if pending_pixels[id].empty() and !rgb_update_time_yay.get(id, false) and vanilla_pixels_to_send[id].empty():
			_dirty.erase(id)


# ------------------------
# Public API (called by TileMapReplacement wrappers + signals)
# ------------------------

# “pre-processed” arrays ready for pending pixels
func set_pixel_array_color8(pixels: Array, id) -> void:
	if !_ensure_canvas(id) or pixels.empty():
		return

	var rgb_set: Dictionary = rgb_chalk_positions[id]
	var pend: Array = pending_pixels[id]

	for entry in pixels:
		var pos = entry[0]
		var col8 = entry[1]
		if col8 != rgb_update_color_yay and rgb_set.has(pos):
			rgb_set.erase(pos)
		pend.append([pos, col8])

	pending_pixels[id] = pend
	_mark_dirty(id)


# Mod compat: set a single cell given an int packet value
func set_cell(x, y, intColor, canvas_id):
	set_pixel_array([[Vector2(x, y), intColor]], canvas_id)


# Receives [ [pos,int], ... ] from network (PlayerData signal) or from CanvasManager.apply_load_in_data()
func set_pixel_array(pixels, id) -> void:

	# If we haven’t registered this canvas yet, buffer it so it isn’t lost.
	if !_ensure_canvas(id):
		if !_buffered_int_packets.has(id):
			_buffered_int_packets[id] = []
		_buffered_int_packets[id] += pixels
		return

	if pixels.empty():
		return

	incoming_int_pixels[id] += pixels

	if !conversion_busy.get(id, false):
		conversion_busy[id] = true
		var snap = incoming_int_pixels[id]
		incoming_int_pixels[id] = []
		conversion_thread[id].start(self, "_thread_convert_pixels", [id, snap])


func _thread_convert_pixels(payload: Array) -> void:
	var id = payload[0]
	var batch: Array = payload[1]

	# If canvas got unregistered mid-thread, just bail
	if !_ensure_canvas(id):
		call_deferred("_on_pixels_converted", [id, [], [], []])
		return

	var w = width[id]
	var h = height[id]
	var rainbow = rgb_update_color_yay

	var out := []
	var rgb_add := []
	var rgb_remove := []

	for entry in batch:
		var pos = entry[0]

		# Keep the old bounds behavior EXACTLY (matches your old script)
		if pos.x < 1 or pos.x > w or pos.y < 1 or pos.y > h:
			continue

		var col_int = entry[1]
		var cd

		if col_int == 5:
			rgb_add.append(pos)
			cd = rainbow
		else:
			rgb_remove.append(pos)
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

	call_deferred("_on_pixels_converted", [id, out, rgb_add, rgb_remove])


func _on_pixels_converted(payload: Array) -> void:
	var id = payload[0]
	var converted: Array = payload[1]
	var rgb_add: Array = payload[2]
	var rgb_remove: Array = payload[3]

	# If we never had this thread, just bail safely
	if conversion_thread.has(id):
		conversion_thread[id].wait_to_finish()

	conversion_busy[id] = false

	if !_ensure_canvas(id):
		return

	# Apply rainbow membership updates on main thread
	var rgb_set: Dictionary = rgb_chalk_positions[id]
	for pos in rgb_add:
		rgb_set[pos] = true
	for pos in rgb_remove:
		rgb_set.erase(pos)

	# Queue pixels for render update
	pending_pixels[id] += converted
	_mark_dirty(id)

	# Drain additional packets that arrived mid-conversion
	if !incoming_int_pixels[id].empty():
		conversion_busy[id] = true
		var snap = incoming_int_pixels[id]
		incoming_int_pixels[id] = []
		conversion_thread[id].start(self, "_thread_convert_pixels", [id, snap])


func _apply_image_changes(canvas_id, batch: Array, RGBTick: bool) -> void:
	var img: Image = image[canvas_id]
	var tex: ImageTexture = texture[canvas_id]
	var pd: Dictionary = pixel_data_map[canvas_id]
	var rgb_set: Dictionary = rgb_chalk_positions[canvas_id]

	img.lock()

	if !batch.empty():
		for entry in batch:
			var pos = entry[0]
			var cd  = entry[1]

			if cd.a == 0:
				pd.erase(pos)
				rgb_set.erase(pos)
				img.set_pixel(pos.x, pos.y, cd)
			else:
				if !rgb_set.has(pos):
					pd[pos] = cd
				img.set_pixel(pos.x, pos.y, cd)

	if RGBTick and !rgb_set.empty():
		# PERF: iterate dict directly (no keys() allocation)
		for pos in rgb_set:
			img.set_pixel(pos.x, pos.y, rgb_update_color_yay)

	img.unlock()
	tex.set_data(img)


# Clears the entire canvas
func clear(canvas_id) -> void:
	if !_ensure_canvas(canvas_id):
		return

	var img: Image = image[canvas_id]
	var tex: ImageTexture = texture[canvas_id]

	img.lock()
	img.fill(Color(0, 0, 0, 0))
	img.unlock()
	tex.set_data(img)

	pixel_data_map[canvas_id].clear()
	rgb_chalk_positions[canvas_id].clear()

	_mark_dirty(canvas_id)


# Emulates TileMap.get_used_cells()
func get_used_cells(canvas_id) -> Array:
	var used := []
	if !_ensure_canvas(canvas_id):
		return used

	var pd: Dictionary = pixel_data_map[canvas_id]
	var rgb_set: Dictionary = rgb_chalk_positions[canvas_id]

	used = pd.keys()
	for pos in rgb_set:
		used.append(pos)

	return used


# Returns true if the cell at pos is used
func is_cell_used(pos: Vector2, canvas_id) -> bool:
	if !_ensure_canvas(canvas_id):
		return false
	return pixel_data_map[canvas_id].has(pos) or rgb_chalk_positions[canvas_id].has(pos)


func get_rgba_at(pos: Vector2, canvas_id):
	if !_ensure_canvas(canvas_id):
		return false

	var key = Vector2(int(pos.x), int(pos.y))
	if rgb_chalk_positions[canvas_id].has(key):
		return
	if pixel_data_map[canvas_id].has(key):
		return pixel_data_map[canvas_id][key]
	return false


# ------------------------
# Color helpers (kept same names)
# ------------------------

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


# ------------------------
# Export helpers (same names, now require canvas_id)
# ------------------------

func export_pixel_data(canvas_id) -> Array:
	var data := []
	if !_ensure_canvas(canvas_id):
		return data

	var pd: Dictionary = pixel_data_map[canvas_id]
	var rgb_set: Dictionary = rgb_chalk_positions[canvas_id]

	for key in pd:
		var col8 = pd[key]
		var col_int: int = pack_color8(col8)
		data.append([key, col_int])

	for key in rgb_set:
		data.append([key, 5])

	return data


func export_pixel_data_vanilla(canvas_id) -> Array:
	var data := []
	if !_ensure_canvas(canvas_id):
		return data

	var pd: Dictionary = pixel_data_map[canvas_id]
	var rgb_set: Dictionary = rgb_chalk_positions[canvas_id]

	for key in pd:
		var col8 = pd[key]
		var best_id = -1
		var best_dist = INF

		for vanilla_col in color_to_id:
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

	for key in rgb_set:
		data.append([key, 5])

	return data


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


func convert_modded_arrays(data: Array) -> Array:
	var modded_output := []
	var vanilla_output := []

	for entry in data:
		var pos = entry[0]
		var col8: Color = entry[1]
		var mod_col_int: int
		var vanilla_id: int

		if col8 == Color(0, 0, 0, 0):
			mod_col_int = -1
			vanilla_id = -1
		elif color_to_id.has(col8):
			mod_col_int = color_to_id[col8]
			vanilla_id = mod_col_int
		else:
			var r = int(round(clamp(col8.r * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
			var g = int(round(clamp(col8.g * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
			var b = int(round(clamp(col8.b * (COLOR_LEVELS - 1), 0, COLOR_LEVELS - 1)))
			mod_col_int = ((r << (COLOR_BITS * 2)) | (g << COLOR_BITS) | b) + SAFE_OFFSET

			var best_dist := INF
			var best_id := -1
			for c8 in color_to_id:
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


func filter_non_duplicates(arr: Array, dict: Dictionary, canvas_id) -> Array:
	var out := []
	if !_ensure_canvas(canvas_id):
		return out

	var w = width[canvas_id]
	var h = height[canvas_id]

	for entry in arr:
		var pos = entry[0]
		if pos.x < 1 or pos.x > w or pos.y < 1 or pos.y > h:
			continue
		var color = entry[1]
		if !dict.has(pos) or dict[pos] != color:
			out.append(entry)

	return out


# Mixed array of [Vector2, Color8] expected
func set_and_send(data, canvas_id):
	if !_ensure_canvas(canvas_id):
		return

	data = filter_non_duplicates(data, pixel_data_map[canvas_id], canvas_id)
	if data.empty():
		return

	set_pixel_array_color8(data, canvas_id)

	if vanilla_compat:
		var array = convert_modded_arrays(data)
		vanilla_pixels_to_send[canvas_id] += array[0]
		modded_pixels_to_send[canvas_id] += array[1]
	else:
		vanilla_pixels_to_send[canvas_id] += convert_pixeldata_int(data)

	_mark_dirty(canvas_id)


func set_and_send_rainbow(data, canvas_id):
	if !_ensure_canvas(canvas_id):
		return

	var w = width[canvas_id]
	var h = height[canvas_id]
	var rgb_set: Dictionary = rgb_chalk_positions[canvas_id]
	var to_send := []

	for entry in data:
		var pos = entry[0]
		# Keep old behavior EXACTLY (0..w-1 range)
		if pos.x < 0 or pos.x >= w or pos.y < 0 or pos.y >= h:
			continue
		if !rgb_set.has(pos):
			rgb_set[pos] = true
			pending_pixels[canvas_id].append([pos, rgb_update_color_yay])
			to_send.append(entry)

	if !to_send.empty():
		if vanilla_compat:
			vanilla_pixels_to_send[canvas_id] += to_send
			modded_pixels_to_send[canvas_id] += to_send
		else:
			vanilla_pixels_to_send[canvas_id] += to_send

	_mark_dirty(canvas_id)


# ------------------------
# Networking (same behavior, centralized)
# ------------------------

func _send_canvas_update_packet(canvasData, canvas_id):
	Network._send_P2P_Packet(
		{"type": "chalk_packet", "data": canvasData.duplicate(), "canvas_id": canvas_id},
		"peers",
		2,
		Network.CHANNELS.CHALK
	)


func _send_friendly_canvas_update_packet(vanilla_pixels, modded_pixels, canvas_id):
	var cnt = Steam.getNumLobbyMembers(Mommy.lobby_id)
	for i in range(cnt):
		var steam_id = int(Steam.getLobbyMemberByIndex(Mommy.lobby_id, i))
		if steam_id in Mommy.mod_user_id_array or steam_id == Network.KNOWN_GAME_MASTER:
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


# Lobby host sends state to joiner (centralized; covers all registered canvases)
func update_joiner(id):
	var steam_id = int(id)
	if !Network.GAME_MASTER:
		return

	for canvas_id in pixel_data_map:
		if steam_id in Mommy.mod_user_id_array:
			var pixel_data = export_pixel_data(canvas_id)
			Network._send_P2P_Packet(
				{"type": "chalk_packet", "data": pixel_data.duplicate(), "canvas_id": canvas_id},
				str(steam_id),
				2,
				Network.CHANNELS.CHALK
			)
		else:
			var pixel_data = export_pixel_data_vanilla(canvas_id)
			Network._send_P2P_Packet(
				{"type": "chalk_packet", "data": pixel_data.duplicate(), "canvas_id": canvas_id},
				str(steam_id),
				2,
				Network.CHANNELS.CHALK
			)
