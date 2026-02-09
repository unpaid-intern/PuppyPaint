extends Node
class_name ChangeManager

#i didnt write a lot of the complex functions below. my head starts to melt after i add more than 10 arrays and 30 dicts 

#ohhh man the network stuff at the bottom was such a pain to write lmao, go down there and try to understand how it works, i dare you :P

var Mommy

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
	 #5: Color8(255,   0, 255, 255), 
# RGB color, infuriatingly doesnt really fit in a key like this
# also like, 5??? wtf?? why not 6, at least. 6 is green??? 
# that always bothered me, out of all the things lamedev has done
# putting rainbow chalk before green is the worst
# that and banning the word "girls" if you turn chat filtering on.. whah?
	 6: Color8(125, 162,  36, 255),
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

var color_map_length := 62
var SAFE_OFFSET := color_map_length + 1

var COLOR_LEVELS
var COLOR_BITS
var COLOR_MASK

var rgb_update_color_yay := Color8(255, 0, 0, 255)

var host_uses_easel := false
var vanilla_compat := true

const MAX_ACTIONS := 200


# ------------------------
# Per-canvas shared state (network world)
# ------------------------

var width := {}
var height := {}
var isvisible := {}

var image := {}
var texture := {}

var pixel_data_map := {}      # canvas_id -> Dictionary(pos->Color8) (non-rgb)
var rgb_chalk_positions := {} # canvas_id -> Dictionary(pos->true)    (rgb membership)

var vanilla_outbox := {}  # canvas_id -> Dictionary(pos -> int)
var modded_outbox := {}   # canvas_id -> Dictionary(pos -> int)

var pending_pixels := {}      # canvas_id -> Array [pos, pos, ...] (positions that changed)

# RGB refresh flag
var rgb_update_time_yay := {} # canvas_id -> bool

# Threading for incoming network packets
var conversion_thread := {}
var conversion_busy := {}
var incoming_int_pixels := {}

# Outgoing network
var vanilla_pixels_to_send := {}
var modded_pixels_to_send := {}

var default_canvas := {}
var canvas_nodes := {}
var _buffered_int_packets := {}
var _dirty := {}


# ------------------------
# Shared stroke batching (preview-only until commit)
# ------------------------

# Preview-only stroke state (does NOT mutate base maps)
var stroke_active := {}
var stroke_preview_pd := {}          # canvas_id -> Dict(pos->Color8) (includes alpha=0 future)
var stroke_preview_rgb := {}         # canvas_id -> Dict(pos->true)   (rainbow membership)
var stroke_preview_changed := {}     # canvas_id -> Dict(pos->true)
var stroke_preview_rendered := {}    # canvas_id -> Dict(pos->true)   (positions currently considered "previewed")
var stroke_preview_force_refresh := {} # canvas_id -> bool (repaint ALL preview after rgb tick)
var local_overlay_full := {}  # canvas_id -> bool (forces full 200x200 overlay repaint next frame)
var stroke_preview_rgb_refresh := {}
# Shared undo/redo (best-effort conflict-aware) - AREA LEVEL
var shared_undo_area := {} # area_id -> Array[action]
var shared_redo_area := {} # area_id -> Array[action]


# ------------------------
# Local layers (private world) - AREA LEVEL ONLY
# ------------------------

# local_layers[area_id] = Array of layer dicts, bottom->top
# layer dict: { id:int, name:String, visible:bool, pd_by_canvas:Dict(cid->Dict(pos->Color8)), rgb_by_canvas:Dict(cid->Dict(pos->true)) }
var local_layers := {}
var local_active_layer := {} # area_id -> layer_id
var my_layer_id := {}        # area_id -> 0 always

# Local undo/redo stack (exact) - AREA LEVEL
var local_undo := {} # area_id -> Array[action]
var local_redo := {} # area_id -> Array[action]

# Local composite cache for visible local layers (fast lookup)
# local_comp_pd[area_id][cid][pos] = Color8
# local_comp_rgb[area_id][cid][pos] = true
var local_comp_pd := {}
var local_comp_rgb := {}

# Local stroke batching (preview-only until commit) - PER CANVAS
var local_stroke_active := {}
var local_stroke_layer := {} # canvas_id -> layer_id (area-local layer id)
var local_stroke_preview_pd := {}
var local_stroke_preview_rgb := {}
var local_stroke_preview_changed := {}
var local_stroke_preview_rendered := {}
var local_stroke_force_refresh := {} # canvas_id -> bool (repaint preview after rgb tick)

# Display controls (AREA LEVEL)
var local_view_enabled := {}     # area_id -> bool (render locals on top of shared)
var local_show_shared := {}      # area_id -> bool (if false, shared underlay hidden/transparent)

# Local AREA stroke session (preview spans multiple canvases like shared mode)
var local_area_stroke_active := {}    # area_id -> bool
var local_area_stroke_layer := {}     # area_id -> int
var local_area_stroke_canvases := {}  # area_id -> Dictionary(canvas_id->true)

# "Solo my strokes" viewing mode (AREA LEVEL)
var my_strokes_solo := {}        # area_id -> bool
var _solo_prev_view := {}        # area_id -> bool
var _solo_prev_show_shared := {} # area_id -> bool

# Local overlay dirty tracking - PER CANVAS
var local_overlay_changed := {}      # canvas_id -> Dict(pos->true)
var local_overlay_full_repaint := {} # canvas_id -> bool

# One-time local-mode seed
var local_seeded := {} # area_id -> bool

# ---- last-touched areas ----
var _last_shared_area_touched := -1
var _last_local_area_touched := -1

func _touch_shared_area(area_id: int) -> void:
	_last_shared_area_touched = int(area_id)

func _touch_local_area(area_id: int) -> void:
	_last_local_area_touched = int(area_id)

var _last_hover_area_id := -1
var _last_hover_canvas_id := -1

func set_hover_context(canvas_id: int, area_id: int) -> void:
	_last_hover_canvas_id = canvas_id
	_last_hover_area_id = area_id

func _resolve_area_id(any_id: int) -> int:
	if any_id == -1:
		if _last_hover_area_id != -1:
			return _last_hover_area_id
		if _last_shared_area_touched != -1:
			return _last_shared_area_touched
		if _last_local_area_touched != -1:
			return _last_local_area_touched
		return -1

	var a := get_area_id(any_id)
	if a != -1:
		return a

	if _last_hover_area_id != -1:
		return _last_hover_area_id
	if _last_shared_area_touched != -1:
		return _last_shared_area_touched
	if _last_local_area_touched != -1:
		return _last_local_area_touched
	return -1


# ============================================================
# Per-area recipient routing
# ============================================================
var area_recipients := {}

var _pending_canvas_recipients := {}

var _pending_area_recipients := {}

func area_add_recipients(area_or_canvas_id: int, steam_ids: Array) -> void:
	var req_id := int(area_or_canvas_id)
	var area_id := get_area_id(req_id)

	if area_id == -1:
		if !_pending_canvas_recipients.has(req_id):
			_pending_canvas_recipients[req_id] = {}
		for sid in steam_ids:
			_pending_canvas_recipients[req_id][int(sid)] = true
		return

	_ensure_area_runtime(area_id)

	if !area_recipients.has(area_id):
		area_recipients[area_id] = {}

	for sid in steam_ids:
		area_recipients[area_id][int(sid)] = true


func area_set_recipients(area_or_canvas_id: int, steam_ids: Array) -> void:
	var req_id := int(area_or_canvas_id)
	var area_id := get_area_id(req_id)

	# Defer if not resolvable yet
	if area_id == -1:
		_pending_canvas_recipients[req_id] = {}
		for sid in steam_ids:
			_pending_canvas_recipients[req_id][int(sid)] = true
		return

	_ensure_area_runtime(area_id)

	area_recipients[area_id] = {}
	for sid in steam_ids:
		area_recipients[area_id][int(sid)] = true



func area_clear_recipients(area_or_canvas_id: int) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		_pending_canvas_recipients.erase(int(area_or_canvas_id))
		return

	area_recipients.erase(area_id)


func area_get_recipients(area_or_canvas_id: int) -> Array:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return []
	var d: Dictionary = area_recipients.get(area_id, {})
	return d.keys()

# Returns empty array if no recipients were set (meaning: use old broadcast behavior)
func area_get_recipients_or_empty(area_id: int) -> Array:
	var d: Dictionary = area_recipients.get(int(area_id), {})
	if d.empty():
		return []
	return d.keys()


const CANVAS_PX := 200
const EMPTY_COLOR := Color8(0, 0, 0, 0)


const DEFAULT_CIRCLE_UNITS := {
	0: 10,
	1: 5,
	2: 9,
	3: 9,
}
const DEFAULT_CIRCLE_UNIT_TO_PX := 10

var _outside_circle_cache := {}  # canvas_id -> Array[Vector2]


# ------------------------
# Drawing areas
# ------------------------

const CANVAS_W := 200
const CANVAS_H := 200
const CANVAS_HALF := Vector2(100, 100)
const AREA_ID_START := 100000
var _next_area_id := AREA_ID_START

#tweak if desync occurs
const MAX_PIXELS_PER_PACKET := 400  # safe chunk size for P2P
export(int) var SEND_BUDGET_PER_FRAME := 400      # outgoing pixels per canvas per frame
export(int) var REPAINT_BUDGET_PER_FRAME := 800  # pixels to actually set_pixel per canvas per frame
export(int) var UNDO_APPLY_BUDGET_PER_FRAME := 800
export(int) var ASYNC_ACTION_THRESHOLD := 800


var drawing_areas := {}   # area_id -> Array[{canvas_id, center}]
var canvas_to_area := {}  # canvas_id -> area_id

# Track "each stroke independently" in shared mode
var my_shared_stroke_history := {} # area_id -> Array[action] (stored only)

# Area-level stroke session membership
var area_stroke_active := {}     # area_id -> bool
var area_stroke_canvases := {}   # area_id -> Dictionary(canvas_id->true)

var _area_busy := {}  # area_id -> bool

var _hover_area_id: int = -1

func set_hover_area_id(area_id: int) -> void:
	_hover_area_id = int(area_id)


# Default-canvas circle bounds (0/1/2/3)

const CIRCLE_CENTER := Vector2(99.5, 99.5) # dead center between 4 middle pixels
const CIRCLE_RADIUS2_PX := {
	0: 100.0 * 100.0,
	1:  50.0 *  50.0,
	2:  90.0 *  90.0, 
	3:  90.0 *  90.0 
}

func _circle_active(canvas_id: int) -> bool:
	if !CIRCLE_RADIUS2_PX.has(canvas_id):
		return false
	return get_area_id(canvas_id) == canvas_id and drawing_areas.get(canvas_id, []).size() == 1

func canvas_pos_in_circle(canvas_id: int, canvas_pos: Vector2) -> bool:
	if !_circle_active(canvas_id):
		return true
	var d := Vector2(float(canvas_pos.x), float(canvas_pos.y)) - CIRCLE_CENTER
	return d.length_squared() <= float(CIRCLE_RADIUS2_PX[canvas_id])

func canvas_pos_in_default_circle(canvas_id: int, px: Vector2) -> bool:
	if !DEFAULT_CIRCLE_UNITS.has(canvas_id):
		return true 

	var r_px := float(DEFAULT_CIRCLE_UNITS[canvas_id] * DEFAULT_CIRCLE_UNIT_TO_PX)
	var c := Vector2((CANVAS_PX - 1) * 0.5, (CANVAS_PX - 1) * 0.5)
	return px.distance_to(c) <= r_px


const SPAWN_FILL   := Color8(255, 238, 218, 255) # chalk 0
const SPAWN_BORDER := Color8(5, 11, 21, 255)     # chalk 1
var _pending_canvas_seeds := {} # canvas_id -> {"thickness":int, "broadcast":bool}

func seed_area_surface(area_or_canvas_id: int, border_thickness := 2, broadcast := true) -> void:
	var req_id := int(area_or_canvas_id)
	var area_id := get_area_id(req_id)

	if area_id == -1:
		_pending_canvas_seeds[req_id] = {
			"thickness": int(border_thickness),
			"broadcast": bool(broadcast)
		}
		return

	# normal path
	_ensure_area_runtime(area_id)

	if !_area_all_canvases_ready(area_id):
		_pending_area_seeds[area_id] = {
			"thickness": int(border_thickness),
			"broadcast": bool(broadcast)
		}
		return

	_pending_area_seeds.erase(area_id)
	_seed_area_surface_now(area_id, int(border_thickness), bool(broadcast))



func _seed_area_surface_now(area_id: int, thick: int, broadcast: bool) -> void:
	# Whole-area bounds
	var b := _area_bounds(area_id)
	var min_x := int(b["min_x"])
	var max_x := int(b["max_x"])
	var min_y := int(b["min_y"])
	var max_y := int(b["max_y"])

	# Ensure layers exist
	_ensure_area_runtime(area_id)

	# Optional: ensure default local layers exist / cleared (your existing logic can stay)
	var my_id := int(my_layer_id.get(area_id, 0))
	var layer_my = _get_layer_area(area_id, my_id)
	var layer_l1 = _get_layer_area(area_id, 1)

	if layer_my != null:
		layer_my["pd_by_canvas"] = {}
		layer_my["rgb_by_canvas"] = {}
	if layer_l1 != null:
		layer_l1["pd_by_canvas"] = {}
		layer_l1["rgb_by_canvas"] = {}

	# Precompute ints once
	var FILL_COL8 := SPAWN_FILL
	var BORDER_COL8 := SPAWN_BORDER

	var fill_van := _best_vanilla_id(FILL_COL8)      # usually 0
	var border_van := _best_vanilla_id(BORDER_COL8)  # usually 1
	var fill_mod := pack_color8(FILL_COL8)
	var border_mod := pack_color8(BORDER_COL8)

	for mem in drawing_areas.get(area_id, []):
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1:
			continue
		if !_ensure_canvas(cid):
			continue

		var center: Vector2 = mem.get("center", mem.get("offset", Vector2.ZERO))

		var pd: Dictionary = pixel_data_map[cid]
		var rgb: Dictionary = rgb_chalk_positions[cid]
		pd.clear()
		rgb.clear()

		# local defaults
		var my_pd := {}
		var l1_pd := {}

		# --- IMPORTANT: send via the outboxes that _process() drains ---
		var vbox: Dictionary = vanilla_outbox[cid]
		var mbox: Dictionary = modded_outbox[cid]

		if broadcast:
			# If you’re seeding, you usually want to discard older queued sends for this canvas.
			vbox.clear()
			mbox.clear()

		for ly in range(CANVAS_H):
			var ay := int(center.y - CANVAS_HALF.y) + ly
			var top := ay < (min_y + thick)
			var bot := ay > (max_y - thick)

			for lx in range(CANVAS_W):
				var ax := int(center.x - CANVAS_HALF.x) + lx
				var left := ax < (min_x + thick)
				var right := ax > (max_x - thick)

				var is_border := top or bot or left or right
				var col8 := BORDER_COL8 if is_border else FILL_COL8
				var p := Vector2(lx, ly)

				# shared visible base
				pd[p] = col8

				# local defaults so overlay never starts transparent
				my_pd[p] = col8
				l1_pd[p] = col8

				# queue network send (coalesced per pixel)
				if broadcast:
					if vanilla_compat:
						vbox[p] = border_van if is_border else fill_van
						mbox[p] = border_mod if is_border else fill_mod
					else:
						# NOTE: when vanilla_compat=false, _process() sends vanilla_outbox as payload,
						# so it must contain MODDED ints
						vbox[p] = border_mod if is_border else fill_mod

		# write local layer defaults
		if layer_my != null:
			layer_my["pd_by_canvas"][cid] = my_pd
			layer_my["rgb_by_canvas"][cid] = {}
		if layer_l1 != null:
			layer_l1["pd_by_canvas"][cid] = l1_pd
			layer_l1["rgb_by_canvas"][cid] = {}

		# force repaint so it shows instantly
		local_overlay_full[cid] = true
		_mark_dirty(cid)

	# rebuild composite once (so local overlay is valid if enabled later)
	_rebuild_local_composite_area(area_id)
	_mark_full_repaint_area(area_id)


	
# ============================================================
# Seed deferral (NEW)
# ============================================================
var _pending_area_seeds := {} # area_id -> {"thickness": int, "broadcast": bool}

func _area_all_canvases_ready(area_id: int) -> bool:
	var members: Array = drawing_areas.get(area_id, [])
	if members.empty():
		return false

	for mem in members:
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1:
			continue
		# "ready" means register_canvas already ran for it
		if !_ensure_canvas(cid):
			return false

	return true

	
func _seed_local_default_layers(area_id: int, left_edge: int, right_edge: int, top_edge: int, bottom_edge: int) -> void:
	# layer 0 = My Strokes, layer 1 = Layer 1
	var my_layer = _get_layer_area(area_id, int(my_layer_id.get(area_id, 0)))
	var layer1 = _get_layer_area(area_id, 1)
	if my_layer == null or layer1 == null:
		return

	var my_pd_by: Dictionary = my_layer["pd_by_canvas"]
	var my_rgb_by: Dictionary = my_layer["rgb_by_canvas"]
	var l1_pd_by: Dictionary = layer1["pd_by_canvas"]
	var l1_rgb_by: Dictionary = layer1["rgb_by_canvas"]

	for mem in drawing_areas.get(area_id, []):
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1 or !_ensure_canvas(cid):
			continue

		var center: Vector2 = mem.get("center", Vector2.ZERO)
		var cx := int(center.x)
		var cy := int(center.y)

		if !my_pd_by.has(cid): my_pd_by[cid] = {}
		if !my_rgb_by.has(cid): my_rgb_by[cid] = {}
		if !l1_pd_by.has(cid): l1_pd_by[cid] = {}
		if !l1_rgb_by.has(cid): l1_rgb_by[cid] = {}

		var my_pd: Dictionary = my_pd_by[cid]
		var my_rgb: Dictionary = my_rgb_by[cid]
		var l1_pd: Dictionary = l1_pd_by[cid]
		var l1_rgb: Dictionary = l1_rgb_by[cid]

		# Ensure no rainbow membership at spawn
		my_rgb.clear()
		l1_rgb.clear()

		my_pd.clear()
		l1_pd.clear()

		for y in range(CANVAS_H):
			var ay := cy - 100 + y
			var is_top := ay < top_edge
			var is_bottom := ay > bottom_edge
			for x in range(CANVAS_W):
				var ax := cx - 100 + x
				var is_left := ax < left_edge
				var is_right := ax > right_edge

				var col := SPAWN_BORDER if (is_top or is_bottom or is_left or is_right) else SPAWN_FILL
				var p := Vector2(x, y)

				# My Strokes layer (id=0)
				my_pd[p] = col
				# Starting local layer (id=1)
				l1_pd[p] = col


func _seed_shared_base(area_id: int, left_edge: int, right_edge: int, top_edge: int, bottom_edge: int, do_send: bool) -> void:
	for mem in drawing_areas.get(area_id, []):
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1 or !_ensure_canvas(cid):
			continue

		var center: Vector2 = mem.get("center", Vector2.ZERO)
		var cx := int(center.x)
		var cy := int(center.y)

		var pd: Dictionary = pixel_data_map[cid]
		var rgb: Dictionary = rgb_chalk_positions[cid]

		# wipe any existing shared state on that canvas first (this is the default)
		pd.clear()
		rgb.clear()

		# build one outgoing seed packet for this canvas (local coords, int ids)
		# fill = 0, border = 1
		var outgoing := []
		outgoing.resize(CANVAS_W * CANVAS_H)
		var i := 0

		for y in range(CANVAS_H):
			var ay := cy - 100 + y
			var is_top := ay < top_edge
			var is_bottom := ay > bottom_edge
			for x in range(CANVAS_W):
				var ax := cx - 100 + x
				var is_left := ax < left_edge
				var is_right := ax > right_edge

				var col := SPAWN_BORDER if (is_top or is_bottom or is_left or is_right) else SPAWN_FILL
				var p := Vector2(x, y)

				pd[p] = col
				outgoing[i] = [p, 1 if (col == SPAWN_BORDER) else 0]
				i += 1

		# send to peers using your existing CHALK packet sender
		if do_send:
			_send_canvas_update_packet(outgoing, cid)


var CanvasManager =  null

# ------------------------
# Setup
# ------------------------

func _ready() -> void:
	add_to_group("ChangeManager")

	Mommy = get_tree().get_nodes_in_group("Mommy")[0]

	COLOR_LEVELS = Mommy.COLOR_LEVELS
	COLOR_BITS = int(log(COLOR_LEVELS) / log(2))
	COLOR_MASK = COLOR_LEVELS - 1

	if !PlayerData.is_connected("_chalk_recieve", self, "set_pixel_array"):
		PlayerData.connect("_chalk_recieve", self, "set_pixel_array")

	if !Network.is_connected("_new_player_join", self, "update_joiner"):
		Network.connect("_new_player_join", self, "update_joiner")
		
	while CanvasManager == null:
		yield(get_tree(), "idle_frame")
		CanvasManager = get_tree().get_nodes_in_group("CanvasManager")[0]	
			
	var rm = get_tree().get_nodes_in_group("RainbowManager")
	if rm.size() > 0 and !rm[0].is_connected("rgb_tick_color", self, "_on_global_rgb_tick"):
		rm[0].connect("rgb_tick_color", self, "_on_global_rgb_tick")

	set_process(true)


# ------------------------
# Registration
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
		
	vanilla_outbox[canvas_id] = {}
	modded_outbox[canvas_id] = {}


	vanilla_pixels_to_send[canvas_id] = []
	modded_pixels_to_send[canvas_id] = []

	default_canvas[canvas_id] = is_default

	# NEW: init overlay tracking
	if !local_overlay_changed.has(canvas_id):
		local_overlay_changed[canvas_id] = {}
	local_overlay_changed[canvas_id].clear()

	if !local_overlay_full.has(canvas_id):
		local_overlay_full[canvas_id] = false

	# NEW: each canvas starts in its own drawing area by default
	_ensure_default_area_for_canvas(int(canvas_id))

	# NEW: init local per-canvas structures (fixes invalid index on local stroke preview dicts)
	_ensure_local_canvas_state(int(canvas_id))

	# If we buffered network packets before this canvas existed, apply them now.
	if _buffered_int_packets.has(canvas_id):
		var snap = _buffered_int_packets[canvas_id]
		_buffered_int_packets.erase(canvas_id)
		set_pixel_array(snap, canvas_id)
	# --- apply deferred SINGLE-canvas seed ---
	if _pending_canvas_seeds.has(int(canvas_id)):
		var info: Dictionary = _pending_canvas_seeds[int(canvas_id)]
		_pending_canvas_seeds.erase(int(canvas_id))

		# now that register ran, default area mapping exists
		var a := get_area_id(int(canvas_id))
		if a != -1:
			call_deferred("_seed_area_surface_now", a, int(info["thickness"]), bool(info["broadcast"]))

	# --- apply deferred AREA seed (combined, etc.) ---
	var area := get_area_id(int(canvas_id))
	if area != -1 and _pending_area_seeds.has(area) and _area_all_canvases_ready(area):
		var info2: Dictionary = _pending_area_seeds[area]
		_pending_area_seeds.erase(area)
		call_deferred("_seed_area_surface_now", area, int(info2["thickness"]), bool(info2["broadcast"]))

		
func _ensure_local_canvas_state(canvas_id: int) -> void:
	# Ensure the canvas is mapped into an area (so local layers exist)
	_ensure_default_area_for_canvas(canvas_id)
	var area_id := get_area_id(canvas_id)
	if area_id != -1:
		_ensure_area_runtime(area_id)

	# Per-canvas local overlay dirty structures
	if !local_overlay_changed.has(canvas_id):
		local_overlay_changed[canvas_id] = {}
	if !local_overlay_full.has(canvas_id):
		local_overlay_full[canvas_id] = false

	# Local stroke session containers are PER CANVAS (even though layers are per-area)
	if !local_stroke_active.has(canvas_id):
		local_stroke_active[canvas_id] = false
	if !local_stroke_layer.has(canvas_id):
		local_stroke_layer[canvas_id] = -1

	if !local_stroke_preview_pd.has(canvas_id):
		local_stroke_preview_pd[canvas_id] = {}
	if !local_stroke_preview_rgb.has(canvas_id):
		local_stroke_preview_rgb[canvas_id] = {}
	if !local_stroke_preview_changed.has(canvas_id):
		local_stroke_preview_changed[canvas_id] = {}
	if !local_stroke_preview_rendered.has(canvas_id):
		local_stroke_preview_rendered[canvas_id] = {}


func _shared_state_equals(canvas_id: int, pos: Vector2, want_pd: Dictionary, want_rgb: Dictionary) -> bool:
	var cur_rgb: Dictionary = rgb_chalk_positions[canvas_id]
	var cur_pd: Dictionary = pixel_data_map[canvas_id]

	var want_is_rgb := want_rgb.has(pos)
	var want_has_pd := want_pd.has(pos)

	# want rainbow
	if want_is_rgb:
		return cur_rgb.has(pos)

	# want empty
	if !want_has_pd:
		return !cur_rgb.has(pos) and !cur_pd.has(pos)

	# want normal color
	if cur_rgb.has(pos):
		return false
	if !cur_pd.has(pos):
		return false
	return _color8_equal(cur_pd[pos], want_pd[pos])



func _compute_shared_delta_set(canvas_id: int, pos_set: Dictionary, after_pd: Dictionary, after_rgb: Dictionary) -> Dictionary:
	var delta := {}
	for p in pos_set:
		if !_shared_state_equals(canvas_id, p, after_pd, after_rgb):
			delta[p] = true
	return delta


func _ensure_shared_preview_canvas(cid: int) -> void:
	if stroke_active.get(cid, false):
		return
	stroke_active[cid] = true
	stroke_preview_pd[cid] = {}
	stroke_preview_rgb[cid] = {}
	stroke_preview_changed[cid] = {}
	stroke_preview_rendered[cid] = {}
	stroke_preview_rgb_refresh[cid] = false


func _ensure_canvas_runtime(canvas_id: int) -> void:
	# Shared preview containers
	if !stroke_active.has(canvas_id): stroke_active[canvas_id] = false
	if !stroke_preview_pd.has(canvas_id): stroke_preview_pd[canvas_id] = {}
	if !stroke_preview_rgb.has(canvas_id): stroke_preview_rgb[canvas_id] = {}
	if !stroke_preview_changed.has(canvas_id): stroke_preview_changed[canvas_id] = {}
	if !stroke_preview_rendered.has(canvas_id): stroke_preview_rendered[canvas_id] = {}
	if !stroke_preview_force_refresh.has(canvas_id): stroke_preview_force_refresh[canvas_id] = false
	if !stroke_preview_rgb_refresh.has(canvas_id): stroke_preview_rgb_refresh[canvas_id] = false

	# Local stroke preview containers
	if !local_stroke_active.has(canvas_id): local_stroke_active[canvas_id] = false
	if !local_stroke_layer.has(canvas_id): local_stroke_layer[canvas_id] = -1
	if !local_stroke_preview_pd.has(canvas_id): local_stroke_preview_pd[canvas_id] = {}
	if !local_stroke_preview_rgb.has(canvas_id): local_stroke_preview_rgb[canvas_id] = {}
	if !local_stroke_preview_changed.has(canvas_id): local_stroke_preview_changed[canvas_id] = {}
	if !local_stroke_preview_rendered.has(canvas_id): local_stroke_preview_rendered[canvas_id] = {}
	if !local_stroke_force_refresh.has(canvas_id): local_stroke_force_refresh[canvas_id] = false

	# Local overlay dirty tracking
	if !local_overlay_changed.has(canvas_id): local_overlay_changed[canvas_id] = {}
	if !local_overlay_full.has(canvas_id): local_overlay_full[canvas_id] = false



func _ensure_area_runtime(area_id: int) -> void:
	if area_id == -1:
		return

	if !shared_undo_area.has(area_id): shared_undo_area[area_id] = []
	if !shared_redo_area.has(area_id): shared_redo_area[area_id] = []

	if !my_shared_stroke_history.has(area_id): my_shared_stroke_history[area_id] = []

	if !area_stroke_active.has(area_id): area_stroke_active[area_id] = false
	if !area_stroke_canvases.has(area_id): area_stroke_canvases[area_id] = {}

	if !local_view_enabled.has(area_id): local_view_enabled[area_id] = false
	if !local_show_shared.has(area_id): local_show_shared[area_id] = true

	if !my_strokes_solo.has(area_id): my_strokes_solo[area_id] = false
	if !_solo_prev_view.has(area_id): _solo_prev_view[area_id] = false
	if !_solo_prev_show_shared.has(area_id): _solo_prev_show_shared[area_id] = true

	if !local_seeded.has(area_id): local_seeded[area_id] = false

	# Local layers + composite cache
	if !local_layers.has(area_id):
		_init_local_layers_area(area_id)

	if !local_comp_pd.has(area_id): local_comp_pd[area_id] = {}
	if !local_comp_rgb.has(area_id): local_comp_rgb[area_id] = {}

	if !local_undo.has(area_id): local_undo[area_id] = []
	if !local_redo.has(area_id): local_redo[area_id] = []
	
	if !local_area_stroke_active.has(area_id): local_area_stroke_active[area_id] = false
	if !local_area_stroke_layer.has(area_id): local_area_stroke_layer[area_id] = -1
	if !local_area_stroke_canvases.has(area_id): local_area_stroke_canvases[area_id] = {}



func _init_local_layers_area(area_id: int) -> void:
	local_layers[area_id] = []

	# My Strokes (auto mirror of shared commits) - hidden by default
	var my := {
		"id": 0,
		"name": "My Strokes",
		"visible": false,
		"pd_by_canvas": {},
		"rgb_by_canvas": {}
	}
	local_layers[area_id].append(my)
	my_layer_id[area_id] = 0

	# Draft Layer 1 (default active)
	var draft := {
		"id": 1,
		"name": "Layer 1",
		"visible": true,
		"pd_by_canvas": {},
		"rgb_by_canvas": {}
	}
	local_layers[area_id].append(draft)
	local_active_layer[area_id] = 1


# ------------------------
# Area mapping
# ------------------------

func _ensure_default_area_for_canvas(canvas_id: int) -> void:
	if canvas_to_area.has(canvas_id):
		return

	drawing_areas[canvas_id] = [
		{"canvas_id": canvas_id, "center": Vector2(0, 0)}
	]
	canvas_to_area[canvas_id] = canvas_id


func get_area_id(id: int) -> int:
	if canvas_to_area.has(id):
		return int(canvas_to_area[id])
	if drawing_areas.has(id):
		return id
	return -1


func _remove_canvas_from_area(area_id: int, canvas_id: int) -> void:
	if !drawing_areas.has(area_id):
		return

	var members: Array = drawing_areas[area_id]
	for i in range(members.size() - 1, -1, -1):
		if int(members[i].get("canvas_id", -1)) == canvas_id:
			members.remove(i)

	if members.empty():
		drawing_areas.erase(area_id)
	else:
		drawing_areas[area_id] = members


func create_drawing_area(members: Array) -> int:
	var area_id = _next_area_id
	_next_area_id += 1

	var list := []
	for m in members:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var cid = int(m.get("canvas_id", -1))
		if cid == -1:
			continue

		_ensure_default_area_for_canvas(cid)

		var old_area := int(canvas_to_area.get(cid, -1))
		if old_area != -1 and old_area != area_id:
			_remove_canvas_from_area(old_area, cid)

		var center: Vector2 = m.get("offset", Vector2())
		list.append({"canvas_id": cid, "center": center, "offset": center})


	drawing_areas[area_id] = list

	for mem in list:
		var cid = int(mem["canvas_id"])
		canvas_to_area[cid] = area_id
		if drawing_areas.has(cid):
			drawing_areas.erase(cid)

	_ensure_area_runtime(area_id)
	_mark_full_repaint_area(area_id)

	return area_id


func area_hit(area_or_canvas_id: int, area_pos: Vector2) -> Dictionary:
	var area_id = get_area_id(area_or_canvas_id)
	if area_id == -1:
		return {}

	var members: Array = drawing_areas.get(area_id, [])
	for mem in members:
		var cid = int(mem.get("canvas_id", -1))
		if cid == -1:
			continue
		var center: Vector2 = mem.get("center", Vector2())
		var local: Vector2 = area_pos - center + CANVAS_HALF
		if local.x >= 0 and local.x < CANVAS_W and local.y >= 0 and local.y < CANVAS_H:
			return {
				"area_id": area_id,
				"canvas_id": cid,
				"pos": Vector2(int(local.x), int(local.y))
			}
	return {}


func split_area_pixels(area_or_canvas_id: int, pixels: Array) -> Dictionary:
	var grouped := {}
	for entry in pixels:
		if typeof(entry) != TYPE_ARRAY or entry.size() < 2:
			continue
		var pos: Vector2 = entry[0]
		var val = entry[1]
		var hit := area_hit(area_or_canvas_id, pos)
		if hit.empty():
			continue
		var cid := int(hit["canvas_id"])
		if !grouped.has(cid): grouped[cid] = []
		grouped[cid].append([hit["pos"], val])
	return grouped


# ------------------------
# Canvas helpers
# ------------------------

func _ensure_canvas(canvas_id) -> bool:
	return image.has(canvas_id) and texture.has(canvas_id) and width.has(canvas_id) and height.has(canvas_id)

func _mark_dirty(canvas_id) -> void:
	_dirty[canvas_id] = true


func set_canvas_visible(canvas_id, v: bool) -> void:
	canvas_id = int(canvas_id)
	isvisible[canvas_id] = v
	if v and rgb_chalk_positions.has(canvas_id) and !rgb_chalk_positions[canvas_id].empty():
		rgb_update_time_yay[canvas_id] = true
		_mark_dirty(canvas_id)


# ------------------------
# Global RGB tick
# ------------------------

func _on_global_rgb_tick(new_color):
	rgb_update_color_yay = new_color

	for cid in rgb_chalk_positions:
		if !isvisible.get(cid, true):
			continue

		# If shared underlay is visible, rainbow cells need repaint.
		var area_id = get_area_id(int(cid))
		var overlay_on = (area_id != -1 and local_view_enabled.get(area_id, false))
		var hide_shared = (overlay_on and !local_show_shared.get(area_id, true))

		if !hide_shared and rgb_chalk_positions[cid] != null and !rgb_chalk_positions[cid].empty():
			rgb_update_time_yay[cid] = true
			_mark_dirty(cid)

		# IMPORTANT FIX:
		# If a stroke preview exists (shared or local), repaint ALL preview pixels after a tick,
		# not only rainbow-preview pixels. This prevents base rainbow redraw from stomping preview.
		if stroke_active.get(cid, false) and (!stroke_preview_pd[cid].empty() or !stroke_preview_rgb[cid].empty()):
			stroke_preview_force_refresh[cid] = true
			_mark_dirty(cid)

		if local_stroke_active.get(cid, false) and (!local_stroke_preview_pd[cid].empty() or !local_stroke_preview_rgb[cid].empty()):
			local_stroke_force_refresh[cid] = true
			# preview is part of overlay rendering; only matters if overlay is actually visible
			_mark_dirty(cid)


# ------------------------
# Main loop (render FINAL color per pixel)
# ------------------------

func _process(_delta: float) -> void:
	if _dirty.empty():
		return

	var ids := _dirty.keys()
	for id_any in ids:
		var id := int(id_any)

		if !_ensure_canvas(id):
			_dirty.erase(id)
			continue

		_ensure_canvas_runtime(id)

		var area_id := get_area_id(id)
		if area_id != -1:
			_ensure_area_runtime(area_id)

		var overlay_on = (area_id != -1 and local_view_enabled.get(area_id, false))
		var hide_shared = (overlay_on and !local_show_shared.get(area_id, true))

		# -------------------------------------------------
		# IMPORTANT FIX:
		# Full repaint must NOT be gated by overlay_on.
		# If we turned overlay OFF, we still need a full repaint
		# to restore the shared/base pixels into the texture.
		# -------------------------------------------------
		var do_full := false
		if local_overlay_full.get(id, false):
			do_full = true
			local_overlay_full[id] = false

		var repaint := {} # Dictionary(pos->true)

		# ----------------------------
		# Shared/base repaint inputs
		# Only matter if shared underlay is visible
		# ----------------------------
		if !hide_shared:
			if pending_pixels.has(id) and !pending_pixels[id].empty():
				var n := min(REPAINT_BUDGET_PER_FRAME, pending_pixels[id].size())
				for k in range(n):
					var p = pending_pixels[id].pop_back() # O(1), no shifting
					if typeof(p) == TYPE_VECTOR2:
						repaint[p] = true


			if rgb_update_time_yay.get(id, false):
				rgb_update_time_yay[id] = false
				var rgbset: Dictionary = rgb_chalk_positions.get(id, {})
				for p in rgbset:
					repaint[p] = true

			if stroke_active.get(id, false):
				_collect_shared_preview_repaints(id, repaint)
		else:
			if pending_pixels.has(id):
				pending_pixels[id].clear()
			rgb_update_time_yay[id] = false
			if stroke_preview_changed.has(id):
				stroke_preview_changed[id].clear()
			if stroke_preview_force_refresh.has(id):
				stroke_preview_force_refresh[id] = false

		# ----------------------------
		# Local overlay repaint inputs
		# Only meaningful if overlay is enabled
		# ----------------------------
		if overlay_on and !do_full:
			_collect_local_preview_repaints(id, repaint)

			if local_overlay_changed.has(id) and !local_overlay_changed[id].empty():
				for p in local_overlay_changed[id]:
					repaint[p] = true
				local_overlay_changed[id].clear()
		else:
			# Overlay is OFF or we are doing a full repaint.
			# Clear local overlay dirties so they don't accumulate.
			if local_overlay_changed.has(id):
				local_overlay_changed[id].clear()

		# ----------------------------
		# Render
		# ----------------------------
		if do_full:
			_render_full_canvas(id, area_id)
		elif !repaint.empty():
			_render_positions(id, area_id, repaint)

		# ----------------------------
		# Send network packets after render
		# ----------------------------

		var vbox2: Dictionary = vanilla_outbox.get(id, {})
		if vbox2 != null and !vbox2.empty():
			var take := min(SEND_BUDGET_PER_FRAME, vbox2.size())

			# collect a small batch of keys without allocating vbox2.keys()
			var batch_keys := []
			batch_keys.resize(take)
			var bi := 0
			for p in vbox2:
				batch_keys[bi] = p
				bi += 1
				if bi >= take:
					break

			var vanilla_outgoing := []
			var modded_outgoing := []

			# drain those keys
			for p in batch_keys:
				vanilla_outgoing.append([p, vbox2[p]])
				vbox2.erase(p)

				if vanilla_compat:
					var mbox2: Dictionary = modded_outbox[id]
					modded_outgoing.append([p, mbox2.get(p, -1)])
					mbox2.erase(p)

			if !vanilla_compat or modded_outgoing.empty():
				_send_canvas_update_packet(vanilla_outgoing, id)
			else:
				_send_friendly_canvas_update_packet(vanilla_outgoing, modded_outgoing, id)



		# ----------------------------
		# Clear dirty if nothing left
		# ----------------------------
		var still_dirty := false

		if !hide_shared:
			if pending_pixels.has(id) and !pending_pixels[id].empty():
				still_dirty = true
			if rgb_update_time_yay.get(id, false):
				still_dirty = true
			if stroke_active.get(id, false):
				if (!stroke_preview_pd.get(id, {}).empty()
					or !stroke_preview_rgb.get(id, {}).empty()
					or !stroke_preview_changed.get(id, {}).empty()):
					still_dirty = true

		# overlay dirties should not keep the canvas dirty when overlay is off
		if overlay_on:
			if local_overlay_full.get(id, false):
				still_dirty = true
			if local_overlay_changed.get(id, {}).size() > 0:
				still_dirty = true
			if local_stroke_active.get(id, false):
				if (!local_stroke_preview_pd.get(id, {}).empty()
					or !local_stroke_preview_rgb.get(id, {}).empty()
					or !local_stroke_preview_changed.get(id, {}).empty()):
					still_dirty = true

		if vanilla_outbox.get(id, {}).size() > 0:
			still_dirty = true

		if !still_dirty:
			_dirty.erase(id)


func _snapshot_my_strokes_before(area_id: int, canvas_id: int, pos_set: Dictionary) -> Dictionary:
	# Returns what "My Strokes" layer contained at these positions BEFORE applying a new shared action.
	# Output: { "pd": Dictionary(pos->Color8), "rgb": Dictionary(pos->true) }
	var out_pd := {}
	var out_rgb := {}

	var my_id := int(my_layer_id.get(area_id, 0))
	var layer = _get_layer_area(area_id, my_id)
	if layer == null:
		return {"pd": out_pd, "rgb": out_rgb}

	var pd_by: Dictionary = layer.get("pd_by_canvas", {})
	var rgb_by: Dictionary = layer.get("rgb_by_canvas", {})

	var pd: Dictionary = pd_by.get(canvas_id, {})
	var rgb: Dictionary = rgb_by.get(canvas_id, {})

	for p in pos_set:
		if rgb.has(p):
			out_rgb[p] = true
		elif pd.has(p):
			out_pd[p] = pd[p]

	return {"pd": out_pd, "rgb": out_rgb}




func _collect_local_preview_repaints(canvas_id: int, repaint: Dictionary) -> void:
	# O(changed) per frame, not O(total stroke)
	if !local_stroke_active.has(canvas_id):
		local_stroke_active[canvas_id] = false
	if !local_stroke_preview_changed.has(canvas_id):
		local_stroke_preview_changed[canvas_id] = {}
	if !local_stroke_preview_rendered.has(canvas_id):
		local_stroke_preview_rendered[canvas_id] = {}
	if !local_stroke_force_refresh.has(canvas_id):
		local_stroke_force_refresh[canvas_id] = false

	if !local_stroke_active.get(canvas_id, false):
		return

	# Forced refresh after rgb tick: repaint everything we've previewed this stroke on this canvas
	if local_stroke_force_refresh.get(canvas_id, false):
		local_stroke_force_refresh[canvas_id] = false
		for p in local_stroke_preview_rendered[canvas_id]:
			repaint[p] = true

	# Repaint only pixels changed since last frame
	var changed: Dictionary = local_stroke_preview_changed[canvas_id]
	for p in changed:
		repaint[p] = true
	changed.clear()




func _collect_shared_preview_repaints(canvas_id: int, repaint: Dictionary) -> void:
	# O(changed) per frame, not O(total stroke)
	if !stroke_active.has(canvas_id):
		stroke_active[canvas_id] = false
	if !stroke_preview_changed.has(canvas_id):
		stroke_preview_changed[canvas_id] = {}
	if !stroke_preview_rendered.has(canvas_id):
		stroke_preview_rendered[canvas_id] = {}
	if !stroke_preview_force_refresh.has(canvas_id):
		stroke_preview_force_refresh[canvas_id] = false

	if !stroke_active.get(canvas_id, false):
		return

	# Forced refresh after rgb tick: repaint everything we've previewed this stroke on this canvas
	if stroke_preview_force_refresh.get(canvas_id, false):
		stroke_preview_force_refresh[canvas_id] = false
		for p in stroke_preview_rendered[canvas_id]:
			repaint[p] = true

	# Repaint only pixels changed since last frame
	var changed: Dictionary = stroke_preview_changed[canvas_id]
	for p in changed:
		repaint[p] = true
	changed.clear()




func _render_positions(canvas_id: int, area_id: int, positions: Dictionary) -> void:
	var img: Image = image[canvas_id]
	var tex: ImageTexture = texture[canvas_id]
	var w = width[canvas_id]
	var h = height[canvas_id]

	img.lock()
	for pos in positions:
		var p: Vector2 = pos
		var x := int(p.x)
		var y := int(p.y)
		if x < 0 or x >= w or y < 0 or y >= h:
			continue
		img.set_pixel(x, y, _final_color_at(canvas_id, area_id, p))
	img.unlock()
	tex.set_data(img)


func _render_full_canvas(canvas_id: int, area_id: int) -> void:
	var img: Image = image[canvas_id]
	var tex: ImageTexture = texture[canvas_id]
	var w = width[canvas_id]
	var h = height[canvas_id]

	img.lock()
	for y in range(h):
		for x in range(w):
			var p := Vector2(x, y)
			img.set_pixel(x, y, _final_color_at(canvas_id, area_id, p))
	img.unlock()
	tex.set_data(img)


func _final_color_at(canvas_id: int, area_id: int, pos: Vector2) -> Color:
	# 1) shared base (with shared preview on top)
	var base := _shared_color_at(canvas_id, pos)

	# 2) local overlay on top (if enabled)
	if area_id != -1 and local_view_enabled.get(area_id, false):
		var o := _local_override_at(area_id, canvas_id, pos)
		if o["has"]:
			return o["color"]

	return base


func _shared_color_at(canvas_id: int, pos: Vector2) -> Color:
	if stroke_active.get(canvas_id, false):
		if stroke_preview_rgb[canvas_id].has(pos):
			return rgb_update_color_yay
		if stroke_preview_pd[canvas_id].has(pos):
			return stroke_preview_pd[canvas_id][pos]
	return _base_color_at(canvas_id, pos)


func _local_override_at(area_id: int, canvas_id: int, pos: Vector2) -> Dictionary:
	# returns { "has": bool, "color": Color }
	var hide_shared = !local_show_shared.get(area_id, true)

	# SOLO mode: only render My Strokes
	if my_strokes_solo.get(area_id, false):
		var my = _get_layer_area(area_id, my_layer_id.get(area_id, 0))
		if my != null:
			var rgb_by: Dictionary = my["rgb_by_canvas"]
			var pd_by: Dictionary = my["pd_by_canvas"]
			var rgb: Dictionary = rgb_by.get(canvas_id, {})
			if rgb.has(pos):
				return {"has": true, "color": rgb_update_color_yay}
			var pd: Dictionary = pd_by.get(canvas_id, {})
			if pd.has(pos):
				return {"has": true, "color": pd[pos]}
		# No local pixel. If hiding shared, force transparent
		if hide_shared:
			return {"has": true, "color": Color8(0,0,0,0)}
		return {"has": false, "color": Color8(0,0,0,0)}

	# Local stroke preview (only meaningful when overlay is enabled)
	if local_stroke_active.get(canvas_id, false):
		if local_stroke_preview_rgb[canvas_id].has(pos):
			return {"has": true, "color": rgb_update_color_yay}
		if local_stroke_preview_pd[canvas_id].has(pos):
			return {"has": true, "color": local_stroke_preview_pd[canvas_id][pos]}

	# Composite cache lookup
	var comp_rgb_area: Dictionary = local_comp_rgb.get(area_id, {})
	var comp_pd_area: Dictionary = local_comp_pd.get(area_id, {})
	var comp_rgb: Dictionary = comp_rgb_area.get(canvas_id, {})
	var comp_pd: Dictionary = comp_pd_area.get(canvas_id, {})

	if comp_rgb.has(pos):
		return {"has": true, "color": rgb_update_color_yay}
	if comp_pd.has(pos):
		return {"has": true, "color": comp_pd[pos]}

	if hide_shared:
		return {"has": true, "color": Color8(0,0,0,0)}

	return {"has": false, "color": Color8(0,0,0,0)}


func _base_color_at(canvas_id, pos) -> Color:
	if rgb_chalk_positions[canvas_id].has(pos):
		return rgb_update_color_yay
	if pixel_data_map[canvas_id].has(pos):
		return pixel_data_map[canvas_id][pos]
	return Color8(0, 0, 0, 0)


func _mark_full_repaint_area(area_id: int) -> void:
	var members: Array = drawing_areas.get(area_id, [])
	for mem in members:
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1:
			continue

		_ensure_canvas_runtime(cid)

		# Use the flag that _process() actually checks.
		if !local_overlay_changed.has(cid):
			local_overlay_changed[cid] = {}
		local_overlay_changed[cid].clear()

		local_overlay_full[cid] = true
		_mark_dirty(cid)




# ------------------------
# Local view controls (NO scanning; constant-time full repaint)
# ------------------------

func set_local_view(area_or_canvas_id: int, enabled: bool) -> void:
	var area_id := _resolve_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# If turning OFF overlay, ensure we aren't leaving any "view hacks" active.
	if !enabled:
		# End solo if it was active
		if my_strokes_solo.get(area_id, false):
			my_strokes_solo[area_id] = false
			local_show_shared[area_id] = _solo_prev_show_shared.get(area_id, true)

		# Cancel any local stroke previews in this area (clears preview dicts)
		for mem in drawing_areas.get(area_id, []):
			var cid := int(mem.get("canvas_id", -1))
			if cid != -1 and local_stroke_active.get(cid, false):
				stroke_cancel_local(cid)

	local_view_enabled[area_id] = enabled

	# Full repaint required because overlay pixels were baked into the canvas texture.
	_mark_full_repaint_area(area_id)

	
func _request_full_local_overlay_repaint(area_id: int) -> void:
	var members: Array = drawing_areas.get(area_id, [])
	for mem in members:
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1 or !_ensure_canvas(cid):
			continue

		if !local_overlay_changed.has(cid):
			local_overlay_changed[cid] = {}
		local_overlay_changed[cid].clear()

		local_overlay_full[cid] = true
		_mark_dirty(cid)


func set_local_show_shared(area_or_canvas_id: int, enabled: bool) -> void:
	var area_id := _resolve_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)
	local_show_shared[area_id] = enabled
	_request_full_local_overlay_repaint(area_id)



# ------------------------
# Enter local mode seed (Layer 1 <- My Strokes once)
# ------------------------

func enter_local_mode(area_or_canvas_id: int) -> void:
	var area_id := get_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# enable overlay so you can see locals
	local_view_enabled[area_id] = true

	if !local_seeded.get(area_id, false):
		local_seeded[area_id] = true

		var my = _get_layer_area(area_id, my_layer_id.get(area_id, 0))
		var dst = _get_layer_area(area_id, 1) # Layer 1
		if my != null and dst != null:
			# Deep copy maps
			dst["pd_by_canvas"] = (my["pd_by_canvas"] as Dictionary).duplicate(true)
			dst["rgb_by_canvas"] = (my["rgb_by_canvas"] as Dictionary).duplicate(true)

		# rebuild composite after seeding
		_rebuild_local_composite_area(area_id)

	_mark_full_repaint_area(area_id)


# ------------------------
# Solo My Strokes (hold key)
# ------------------------

func my_strokes_solo_begin(area_or_canvas_id: int) -> void:
	var area_id := _resolve_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if my_strokes_solo.get(area_id, false):
		return

	_solo_prev_view[area_id] = local_view_enabled.get(area_id, false)
	_solo_prev_show_shared[area_id] = local_show_shared.get(area_id, true)

	# Force overlay on + hide shared to isolate
	local_view_enabled[area_id] = true
	local_show_shared[area_id] = false
	my_strokes_solo[area_id] = true

	_mark_full_repaint_area(area_id)

func my_strokes_solo_end(area_or_canvas_id: int) -> void:
	var area_id := get_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if !my_strokes_solo.get(area_id, false):
		return

	my_strokes_solo[area_id] = false
	local_view_enabled[area_id] = _solo_prev_view.get(area_id, false)
	local_show_shared[area_id] = _solo_prev_show_shared.get(area_id, true)

	_mark_full_repaint_area(area_id)


# ------------------------
# Composite cache helpers
# ------------------------

func _rebuild_local_composite_area(area_id: int) -> void:
	var members: Array = drawing_areas.get(area_id, [])
	for mem in members:
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1:
			continue
		_rebuild_local_composite_canvas(area_id, cid)


func _rebuild_local_composite_canvas(area_id: int, canvas_id: int) -> void:
	if !local_comp_pd.has(area_id): local_comp_pd[area_id] = {}
	if !local_comp_rgb.has(area_id): local_comp_rgb[area_id] = {}
	if !local_comp_pd[area_id].has(canvas_id): local_comp_pd[area_id][canvas_id] = {}
	if !local_comp_rgb[area_id].has(canvas_id): local_comp_rgb[area_id][canvas_id] = {}

	var comp_pd: Dictionary = local_comp_pd[area_id][canvas_id]
	var comp_rgb: Dictionary = local_comp_rgb[area_id][canvas_id]
	comp_pd.clear()
	comp_rgb.clear()

	var layers: Array = local_layers.get(area_id, [])
	for i in range(layers.size()):
		var L: Dictionary = layers[i]
		if !L.get("visible", true):
			continue

		var rgb_by: Dictionary = L.get("rgb_by_canvas", {})
		var pd_by: Dictionary = L.get("pd_by_canvas", {})

		var rgb: Dictionary = rgb_by.get(canvas_id, {})
		for p in rgb:
			comp_rgb[p] = true
			comp_pd.erase(p)

		var pd: Dictionary = pd_by.get(canvas_id, {})
		for p in pd:
			var c: Color = pd[p]
			comp_rgb.erase(p)
			if c.a == 0:
				comp_pd.erase(p)
			else:
				comp_pd[p] = c


func canvas_to_area_pos(canvas_id: int, canvas_pos: Vector2) -> Vector2:
	var area_id := get_area_id(canvas_id)
	if area_id == -1:
		return canvas_pos

	var members: Array = drawing_areas.get(area_id, [])
	for mem in members:
		if int(mem.get("canvas_id", -1)) == canvas_id:
			var center: Vector2 = mem.get("center", Vector2())
			# Inverse of area_hit():
			# local = area_pos - center + CANVAS_HALF
			# => area_pos = local + center - CANVAS_HALF
			return (Vector2(int(canvas_pos.x), int(canvas_pos.y)) + center - CANVAS_HALF)

	return canvas_pos


func _update_composite_positions(area_id: int, canvas_id: int, pos_set: Dictionary) -> void:
	if !local_comp_pd.has(area_id): local_comp_pd[area_id] = {}
	if !local_comp_rgb.has(area_id): local_comp_rgb[area_id] = {}
	if !local_comp_pd[area_id].has(canvas_id): local_comp_pd[area_id][canvas_id] = {}
	if !local_comp_rgb[area_id].has(canvas_id): local_comp_rgb[area_id][canvas_id] = {}

	var comp_pd: Dictionary = local_comp_pd[area_id][canvas_id]
	var comp_rgb: Dictionary = local_comp_rgb[area_id][canvas_id]

	var layers: Array = local_layers.get(area_id, [])
	for p in pos_set:
		comp_pd.erase(p)
		comp_rgb.erase(p)

		# scan top-down for visible pixel at this position
		for i in range(layers.size() - 1, -1, -1):
			var L: Dictionary = layers[i]
			if !L.get("visible", true):
				continue

			var rgb_by: Dictionary = L.get("rgb_by_canvas", {})
			var pd_by: Dictionary = L.get("pd_by_canvas", {})

			var rgb: Dictionary = rgb_by.get(canvas_id, {})
			if rgb.has(p):
				comp_rgb[p] = true
				break

			var pd: Dictionary = pd_by.get(canvas_id, {})
			if pd.has(p):
				var c: Color = pd[p]
				if c.a != 0:
					comp_pd[p] = c
				break


# ------------------------
# Layer API (AREA BASED, canvas_id resolves to area_id)
# ------------------------

func _get_layer_area(area_id: int, layer_id: int):
	var layers: Array = local_layers.get(area_id, [])
	for l in layers:
		if int(l.get("id", -1)) == layer_id:
			return l
	return null

func _layer_index_area(area_id: int, layer_id: int) -> int:
	var layers: Array = local_layers.get(area_id, [])
	for i in range(layers.size()):
		if int(layers[i].get("id", -1)) == layer_id:
			return i
	return -1

func _alloc_layer_id_area(area_id: int) -> int:
	var layers: Array = local_layers.get(area_id, [])
	var maxid := 0
	for l in layers:
		maxid = max(maxid, int(l.get("id", -1)))
	return maxid + 1


func local_layer_create(area_or_canvas_id: int, name := "Layer") -> int:
	var area_id := get_area_id(area_or_canvas_id)
	if area_id == -1:
		return -1
	_ensure_area_runtime(area_id)

	var id := _alloc_layer_id_area(area_id)
	var layer := {"id": id, "name": name, "visible": true, "pd_by_canvas": {}, "rgb_by_canvas": {}}
	local_layers[area_id].append(layer)

	# undo record (does not require repaint - empty layer)
	var act := {"type":"layer_create","area_id": area_id, "layer": layer.duplicate(true), "index": local_layers[area_id].size()-1}
	_push_local_action_area(area_id, act)

	return id


func local_layer_delete(area_or_canvas_id: int, layer_id_to_delete: int) -> void:
	var area_id := get_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# don't delete My Strokes
	if layer_id_to_delete == my_layer_id.get(area_id, 0):
		return

	var idx := _layer_index_area(area_id, layer_id_to_delete)
	if idx == -1:
		return

	var layer = local_layers[area_id][idx]
	local_layers[area_id].remove(idx)

	# fix active if needed
	if int(local_active_layer.get(area_id, 1)) == layer_id_to_delete:
		local_active_layer[area_id] = 1

	var act := {"type":"layer_delete","area_id": area_id, "layer": layer.duplicate(true), "index": idx, "prev_active": layer_id_to_delete}
	_push_local_action_area(area_id, act)

	# rebuild composite + full repaint (reveals underlying pixels)
	_rebuild_local_composite_area(area_id)
	_mark_full_repaint_area(area_id)


func local_layer_set_active(area_or_canvas_id: int, layer_id_set: int) -> void:
	var area_id := get_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)
	if _layer_index_area(area_id, layer_id_set) == -1:
		return
	local_active_layer[area_id] = layer_id_set


func local_layer_set_visible(area_or_canvas_id: int, layer_id_set: int, v: bool) -> void:
	var area_id := get_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	var layer = _get_layer_area(area_id, layer_id_set)
	if layer == null:
		return

	var oldv = bool(layer.get("visible", true))
	if oldv == v:
		return

	layer["visible"] = v
	var act := {"type":"layer_visible","area_id": area_id, "layer_id": layer_id_set, "before": oldv, "after": v}
	_push_local_action_area(area_id, act)

	_rebuild_local_composite_area(area_id)
	_mark_full_repaint_area(area_id)


func local_layer_reorder(area_or_canvas_id: int, layer_id_move: int, new_index: int) -> void:
	var area_id := get_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# don't reorder My Strokes above others unless you want it; allow but usually keep it at bottom
	var layers: Array = local_layers[area_id]
	var old_index := _layer_index_area(area_id, layer_id_move)
	if old_index == -1:
		return

	new_index = clamp(new_index, 0, layers.size()-1)
	if old_index == new_index:
		return

	var layer = layers[old_index]
	layers.remove(old_index)
	layers.insert(new_index, layer)

	var act := {"type":"layer_reorder","area_id": area_id, "layer_id": layer_id_move, "before": old_index, "after": new_index}
	_push_local_action_area(area_id, act)

	_rebuild_local_composite_area(area_id)
	_mark_full_repaint_area(area_id)


# ------------------------
# Local stroke batching (preview + commit into a layer)
# ------------------------

func stroke_begin_local(canvas_id: int, layer_id := -1) -> void:
	canvas_id = int(canvas_id)
	if !_ensure_canvas(canvas_id):
		return

	_ensure_canvas_runtime(canvas_id)

	var area_id := get_area_id(canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if layer_id == -1:
		layer_id = int(local_active_layer.get(area_id, 1))

	if _get_layer_area(area_id, int(layer_id)) == null:
		return

	# cancel existing preview
	if local_stroke_active.get(canvas_id, false):
		stroke_cancel_local(canvas_id)

	local_stroke_active[canvas_id] = true
	local_stroke_layer[canvas_id] = int(layer_id)

	local_stroke_preview_pd[canvas_id].clear()
	local_stroke_preview_rgb[canvas_id].clear()
	local_stroke_preview_changed[canvas_id].clear()
	local_stroke_preview_rendered[canvas_id].clear()

	_mark_dirty(canvas_id)


func stroke_add_local(pixels: Array, canvas_id: int) -> void:
	canvas_id = int(canvas_id)
	if !_ensure_canvas(canvas_id) or !local_stroke_active.get(canvas_id, false) or pixels.empty():
		return

	var w = width[canvas_id]
	var h = height[canvas_id]

	var pd_prev: Dictionary = local_stroke_preview_pd[canvas_id]
	var rgb_prev: Dictionary = local_stroke_preview_rgb[canvas_id]
	var changed: Dictionary = local_stroke_preview_changed[canvas_id]
	var rendered: Dictionary = local_stroke_preview_rendered[canvas_id]

	for entry in pixels:
		var pos = Vector2(int(entry[0].x), int(entry[0].y))
		if pos.x < 0 or pos.x >= w or pos.y < 0 or pos.y >= h:
			continue
		# Circle clamp 
		if _circle_active(canvas_id) and !canvas_pos_in_circle(canvas_id, pos):
			continue

		var v = entry[1]
		if typeof(v) == TYPE_INT and int(v) == 5:
			rgb_prev[pos] = true
			pd_prev.erase(pos)
		else:
			var col8 := _to_color8(v)
			rgb_prev.erase(pos)
			pd_prev[pos] = col8

		changed[pos] = true
		rendered[pos] = true

	_mark_dirty(canvas_id)




func stroke_cancel_local(canvas_id: int) -> void:
	canvas_id = int(canvas_id)
	if !_ensure_canvas(canvas_id):
		return
	_ensure_canvas_runtime(canvas_id)

	# repaint anything that was previewed so it restores from composite
	for p in local_stroke_preview_rendered[canvas_id]:
		local_overlay_changed[canvas_id][p] = true
	for p in local_stroke_preview_changed[canvas_id]:
		local_overlay_changed[canvas_id][p] = true

	local_stroke_active[canvas_id] = false
	local_stroke_layer[canvas_id] = -1
	local_stroke_preview_pd[canvas_id].clear()
	local_stroke_preview_rgb[canvas_id].clear()
	local_stroke_preview_changed[canvas_id].clear()
	local_stroke_preview_rendered[canvas_id].clear()

	_mark_dirty(canvas_id)


func stroke_commit_local(canvas_id: int) -> void:
	canvas_id = int(canvas_id)
	if !_ensure_canvas(canvas_id) or !local_stroke_active.get(canvas_id, false):
		return

	var area_id := get_area_id(canvas_id)
	if area_id == -1:
		stroke_cancel_local(canvas_id)
		return
	_ensure_area_runtime(area_id)

	var layer_id := int(local_stroke_layer[canvas_id])
	var layer = _get_layer_area(area_id, layer_id)
	if layer == null:
		stroke_cancel_local(canvas_id)
		return

	var pd_prev: Dictionary = local_stroke_preview_pd[canvas_id]
	var rgb_prev: Dictionary = local_stroke_preview_rgb[canvas_id]
	if pd_prev.empty() and rgb_prev.empty():
		stroke_cancel_local(canvas_id)
		return

	# positions set
	var pos_set := {}
	for pos in pd_prev: pos_set[pos] = true
	for pos in rgb_prev: pos_set[pos] = true
	var positions := pos_set.keys()

	# BEFORE snapshot from that layer
	var before_pd := {}
	var before_rgb := {}

	var lpd_by: Dictionary = layer["pd_by_canvas"]
	var lrgb_by: Dictionary = layer["rgb_by_canvas"]
	if !lpd_by.has(canvas_id): lpd_by[canvas_id] = {}
	if !lrgb_by.has(canvas_id): lrgb_by[canvas_id] = {}

	var lpd: Dictionary = lpd_by[canvas_id]
	var lrgb: Dictionary = lrgb_by[canvas_id]

	for pos in pos_set:
		if lrgb.has(pos):
			before_rgb[pos] = true
		elif lpd.has(pos):
			before_pd[pos] = lpd[pos]

	# AFTER from preview
	var after_pd := {}
	var after_rgb := {}
	for pos in pos_set:
		if rgb_prev.has(pos):
			after_rgb[pos] = true
		elif pd_prev.has(pos):
			var col8: Color = pd_prev[pos]
			if col8.a != 0:
				after_pd[pos] = col8

	# Apply AFTER into the layer
	for pos in pos_set:
		_apply_state_to_layer_area(layer, canvas_id, pos, after_pd, after_rgb)

	# Update composite for these positions
	_update_composite_positions(area_id, canvas_id, pos_set)

	# Mark overlay repaint for these positions
	for pos in pos_set:
		local_overlay_changed[canvas_id][pos] = true

	# Undo record (area level)
	var act := {
		"type": "local_stroke",
		"area_id": area_id,
		"canvas_id": canvas_id,
		"layer_id": layer_id,
		"positions": positions,
		"before_pd": before_pd,
		"before_rgb": before_rgb,
		"after_pd": after_pd,
		"after_rgb": after_rgb
	}
	_push_local_action_area(area_id, act)

	# Clear preview
	stroke_cancel_local(canvas_id)


func _apply_state_to_layer_area(layer: Dictionary, canvas_id: int, pos, st_pd: Dictionary, st_rgb: Dictionary) -> void:
	var pd_by: Dictionary = layer["pd_by_canvas"]
	var rgb_by: Dictionary = layer["rgb_by_canvas"]

	if !pd_by.has(canvas_id): pd_by[canvas_id] = {}
	if !rgb_by.has(canvas_id): rgb_by[canvas_id] = {}

	var pd: Dictionary = pd_by[canvas_id]
	var rgb: Dictionary = rgb_by[canvas_id]

	pd.erase(pos)
	rgb.erase(pos)

	if st_rgb.has(pos):
		rgb[pos] = true
		return

	if st_pd.has(pos):
		var col8: Color = st_pd[pos]
		if col8.a != 0:
			pd[pos] = col8


# ------------------------
# Local undo/redo (AREA)
# ------------------------

func undo_local(area_or_canvas_id: int) -> void:
	var area_id := _resolve_area_id(area_or_canvas_id)
	if area_id == -1:
		return

	_touch_local_area(area_id)
	_ensure_area_runtime(area_id)

	# Cancel area-local preview if active
	if local_area_stroke_active.get(area_id, false):
		stroke_cancel_local_area(area_id)

	# cancel per-canvas local preview on any member canvas if active
	for mem in drawing_areas.get(area_id, []):
		var cid := int(mem.get("canvas_id", -1))
		if cid != -1 and local_stroke_active.get(cid, false):
			stroke_cancel_local(cid)

	if local_undo[area_id].empty():
		return

	var act = local_undo[area_id].pop_back()
	local_redo[area_id].append(act)
	_apply_local_action(area_id, act, true)


func redo_local(area_or_canvas_id: int) -> void:
	var area_id := _resolve_area_id(area_or_canvas_id)
	if area_id == -1:
		return

	_touch_local_area(area_id)
	_ensure_area_runtime(area_id)
	
	if local_area_stroke_active.get(area_id, false):
		stroke_cancel_local_area(area_id)

	for mem in drawing_areas.get(area_id, []):
		var cid := int(mem.get("canvas_id", -1))
		if cid != -1 and local_stroke_active.get(cid, false):
			stroke_cancel_local(cid)

	if local_redo[area_id].empty():
		return

	var act = local_redo[area_id].pop_back()
	local_undo[area_id].append(act)
	_apply_local_action(area_id, act, false)



func _apply_local_action(area_id: int, act: Dictionary, undoing: bool) -> void:
	var t = act.get("type","")

	if t == "local_area_stroke":
		var layer_id := int(act.get("layer_id", -1))
		var layer = _get_layer_area(area_id, layer_id)
		if layer == null:
			return

		var by_canvas: Dictionary = act.get("by_canvas", {})
		for cid_raw in by_canvas:
			var cid := int(cid_raw)
			if !_ensure_canvas(cid):
				continue

			var part: Dictionary = by_canvas[cid]
			var pd_key := "before_pd" if undoing else "after_pd"
			var rgb_key := "before_rgb" if undoing else "after_rgb"
			var st_pd: Dictionary = part.get(pd_key, {})
			var st_rgb: Dictionary = part.get(rgb_key, {})

			var pos_set := _array_to_set(part.get("positions", []))
			for p in pos_set:
				_apply_state_to_layer_area(layer, cid, p, st_pd, st_rgb)

			_update_composite_positions(area_id, cid, pos_set)

			# repaint these pixels
			if !local_overlay_changed.has(cid):
				local_overlay_changed[cid] = {}
			for p in pos_set:
				local_overlay_changed[cid][p] = true

			_mark_dirty(cid)
		return

	if t == "local_stroke":
		var canvas_id := int(act.get("canvas_id", -1))
		var layer_id2 := int(act.get("layer_id", -1))
		if canvas_id == -1:
			return
		var layer2 = _get_layer_area(area_id, layer_id2)
		if layer2 == null:
			return

		var pd_key2 := "before_pd" if undoing else "after_pd"
		var rgb_key2 := "before_rgb" if undoing else "after_rgb"
		var st_pd2: Dictionary = act.get(pd_key2, {})
		var st_rgb2: Dictionary = act.get(rgb_key2, {})

		var pos_set2 := _array_to_set(act.get("positions", []))
		for p2 in pos_set2:
			_apply_state_to_layer_area(layer2, canvas_id, p2, st_pd2, st_rgb2)

		_update_composite_positions(area_id, canvas_id, pos_set2)
		for p2 in pos_set2:
			local_overlay_changed[canvas_id][p2] = true
		_mark_dirty(canvas_id)
		return

	if t == "layer_create":
		if undoing:
			var layer_id3 = int(act["layer"]["id"])
			var idx = _layer_index_area(area_id, layer_id3)
			if idx != -1:
				local_layers[area_id].remove(idx)
		else:
			local_layers[area_id].insert(int(act["index"]), act["layer"].duplicate(true))
		_rebuild_local_composite_area(area_id)
		_mark_full_repaint_area(area_id)
		return

	if t == "layer_delete":
		if undoing:
			local_layers[area_id].insert(int(act["index"]), act["layer"].duplicate(true))
			local_active_layer[area_id] = int(act.get("prev_active", local_active_layer[area_id]))
		else:
			var layer_id4 = int(act["layer"]["id"])
			var idx2 = _layer_index_area(area_id, layer_id4)
			if idx2 != -1:
				local_layers[area_id].remove(idx2)
		_rebuild_local_composite_area(area_id)
		_mark_full_repaint_area(area_id)
		return

	if t == "layer_reorder":
		var layer_id5 = int(act["layer_id"])
		var to_idx = int(act["before"] if undoing else act["after"])
		var idx3 := _layer_index_area(area_id, layer_id5)
		if idx3 == -1:
			return
		var layer3 = local_layers[area_id][idx3]
		local_layers[area_id].remove(idx3)
		to_idx = clamp(to_idx, 0, local_layers[area_id].size())
		local_layers[area_id].insert(to_idx, layer3)
		_rebuild_local_composite_area(area_id)
		_mark_full_repaint_area(area_id)
		return

	if t == "layer_visible":
		var layer4 = _get_layer_area(area_id, int(act["layer_id"]))
		if layer4 == null:
			return
		layer4["visible"] = act["before"] if undoing else act["after"]
		_rebuild_local_composite_area(area_id)
		_mark_full_repaint_area(area_id)
		return



func _push_local_action_area(area_id: int, act: Dictionary) -> void:
	_touch_local_area(area_id)
	local_undo[area_id].append(act)
	if local_undo[area_id].size() > MAX_ACTIONS:
		local_undo[area_id].pop_front()
	local_redo[area_id].clear()


func _array_to_set(arr: Array) -> Dictionary:
	var d := {}
	for v in arr:
		d[v] = true
	return d


# ------------------------
# Incoming network
# ------------------------

func set_cell(x, y, intColor, canvas_id):
	set_pixel_array([[Vector2(x, y), intColor]], canvas_id)


func set_pixel_array(pixels, id) -> void:
	id = int(id)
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
	var id = int(payload[0])
	var batch: Array = payload[1]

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
		pos = Vector2(int(pos.x), int(pos.y))

		if pos.x < 0 or pos.x >= w or pos.y < 0 or pos.y >= h:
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
	var id = int(payload[0])
	var converted: Array = payload[1]
	var rgb_add: Array = payload[2]
	var rgb_remove: Array = payload[3]

	if conversion_thread.has(id):
		conversion_thread[id].wait_to_finish()
	conversion_busy[id] = false

	if !_ensure_canvas(id):
		return

	var pd: Dictionary = pixel_data_map[id]
	var rgb_set: Dictionary = rgb_chalk_positions[id]

	for pos in rgb_add:
		rgb_set[pos] = true
		pd.erase(pos)

	for pos in rgb_remove:
		rgb_set.erase(pos)

	for entry in converted:
		var pos = entry[0]
		var cd: Color = entry[1]

		if rgb_set.has(pos):
			# rainbow membership -> just ensure it repaints properly
			pending_pixels[id].append(pos)
			continue

		if cd.a == 0:
			pd.erase(pos)
		else:
			pd[pos] = cd
		pending_pixels[id].append(pos)

	_mark_dirty(id)

	if !incoming_int_pixels[id].empty():
		conversion_busy[id] = true
		var snap = incoming_int_pixels[id]
		incoming_int_pixels[id] = []
		conversion_thread[id].start(self, "_thread_convert_pixels", [id, snap])


# ------------------------
# Shared view stroke batching
# ------------------------

func stroke_begin_shared(area_or_canvas_id) -> void:
	var cid := int(area_or_canvas_id)
	var area_id := get_area_id(cid)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# Start area stroke if not active
	if !area_stroke_active.get(area_id, false):
		area_stroke_active[area_id] = true
		area_stroke_canvases[area_id].clear()

	area_stroke_canvases[area_id][cid] = true
	_ensure_shared_preview_canvas(cid)
	_mark_dirty(cid)



func stroke_add_shared(pixels: Array, area_or_canvas_id) -> void:
	var cid := int(area_or_canvas_id)
	var area_id := get_area_id(cid)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if pixels.empty():
		return

	var circle_on := _circle_active(cid)

	var area_pixels := []
	for e in pixels:
		if typeof(e) != TYPE_ARRAY or e.size() < 2:
			continue
		var p: Vector2 = e[0]
		var v = e[1]
		var canvas_pos := Vector2(int(p.x), int(p.y))

		# Circle clamp for default single canvases
		if circle_on and !canvas_pos_in_circle(cid, canvas_pos):
			continue

		area_pixels.append([canvas_to_area_pos(cid, canvas_pos), v])

	stroke_add_shared_area(area_pixels, area_id)



func stroke_cancel_shared(area_or_canvas_id) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	for cid_any in area_stroke_canvases.get(area_id, {}):
		var cid := int(cid_any)
		if !_ensure_canvas(cid):
			continue
		_ensure_canvas_runtime(cid)

		# Repaint anything that was ever preview-rendered or preview-changed.
		var repaint := {}

		for p in stroke_preview_rendered.get(cid, {}):
			repaint[p] = true
		for p in stroke_preview_changed.get(cid, {}):
			repaint[p] = true
		for p in stroke_preview_pd.get(cid, {}):
			repaint[p] = true
		for p in stroke_preview_rgb.get(cid, {}):
			repaint[p] = true

		for p in repaint:
			pending_pixels[cid].append(p)

		# Clear preview state
		stroke_active[cid] = false
		stroke_preview_pd[cid].clear()
		stroke_preview_rgb[cid].clear()
		stroke_preview_changed[cid].clear()
		stroke_preview_rendered[cid].clear()
		stroke_preview_force_refresh[cid] = false
		stroke_preview_rgb_refresh[cid] = false

		_mark_dirty(cid)

	area_stroke_active[area_id] = false
	area_stroke_canvases[area_id].clear()


	
	


func stroke_commit_shared(area_or_canvas_id) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if !area_stroke_active.get(area_id, false):
		return

	var action := {
		"type": "shared_action",
		"area_id": area_id,
		"by_canvas": {}
	}

	var any_change := false

	for cid_any in area_stroke_canvases.get(area_id, {}):
		var cid := int(cid_any)
		if !_ensure_canvas(cid):
			continue
		if !stroke_active.get(cid, false):
			continue

		var pd_prev: Dictionary = stroke_preview_pd[cid]
		var rgb_prev: Dictionary = stroke_preview_rgb[cid]

		# nothing in this canvas preview
		if pd_prev.empty() and rgb_prev.empty():
			stroke_active[cid] = false
			stroke_preview_pd[cid].clear()
			stroke_preview_rgb[cid].clear()
			stroke_preview_changed[cid].clear()
			stroke_preview_rendered[cid].clear()
			stroke_preview_rgb_refresh[cid] = false
			continue

		# Build full pos_set (everything touched this canvas during this stroke)
		var pos_set := {}
		for p in pd_prev: pos_set[p] = true
		for p in rgb_prev: pos_set[p] = true

		# AFTER from preview (note: alpha=0 erases are represented by missing entries)
		var after_pd := {}
		var after_rgb := {}
		for p in pos_set:
			if rgb_prev.has(p):
				after_rgb[p] = true
			elif pd_prev.has(p):
				var col8: Color = pd_prev[p]
				if col8.a != 0:
					after_pd[p] = col8

		# DELTA: only positions that actually change the shared base
		var delta_set := _compute_shared_delta_set(cid, pos_set, after_pd, after_rgb)

		# If no actual change (eraser hit nothing, same color over same color, etc)
		if delta_set.empty():
			# repaint any previewed pixels back to base
			var repaint := {}
			for p in stroke_preview_rendered.get(cid, {}):
				repaint[p] = true
			for p in pos_set:
				repaint[p] = true
			for p in repaint:
				pending_pixels[cid].append(p)

			stroke_active[cid] = false
			stroke_preview_pd[cid].clear()
			stroke_preview_rgb[cid].clear()
			stroke_preview_changed[cid].clear()
			stroke_preview_rendered[cid].clear()
			stroke_preview_rgb_refresh[cid] = false
			_mark_dirty(cid)
			continue

		any_change = true

		# BEFORE snapshot (only delta_set) from shared base
		var before_pd := {}
		var before_rgb := {}
		var base_pd: Dictionary = pixel_data_map[cid]
		var base_rgb: Dictionary = rgb_chalk_positions[cid]
		for p in delta_set:
			if base_rgb.has(p):
				before_rgb[p] = true
			elif base_pd.has(p):
				before_pd[p] = base_pd[p]

		# IMPORTANT: snapshot what MY STROKES contained before this action (only delta positions)
		var my_before_pack := _snapshot_my_strokes_before(area_id, cid, delta_set)
		var my_before_pd: Dictionary = my_before_pack["pd"]
		var my_before_rgb: Dictionary = my_before_pack["rgb"]

		# Apply AFTER to shared (only delta_set)
		for p in delta_set:
			_apply_state_to_shared(cid, p, after_pd, after_rgb)

		# repaint everything that might have been visible as preview (so preview disappears)
		var repaint2 := {}
		for p in stroke_preview_rendered.get(cid, {}):
			repaint2[p] = true
		for p in pos_set:
			repaint2[p] = true
		for p in repaint2:
			pending_pixels[cid].append(p)

		# Mirror into My Strokes ONLY for pixels that actually changed shared
		_apply_to_my_strokes_area(area_id, cid, delta_set, after_pd, after_rgb)

		# Record part (positions are delta only)
		action["by_canvas"][cid] = {
			"positions": delta_set.keys(),
			"before_pd": before_pd,
			"before_rgb": before_rgb,
			"after_pd": after_pd,
			"after_rgb": after_rgb,

			# NEW: restore My Strokes correctly on undo (no other-people pixels)
			"my_before_pd": my_before_pd,
			"my_before_rgb": my_before_rgb
		}

		# Send network for delta only
		_queue_send_states(cid, delta_set, after_pd, after_rgb)

		# Clear per-canvas preview state
		stroke_active[cid] = false
		stroke_preview_pd[cid].clear()
		stroke_preview_rgb[cid].clear()
		stroke_preview_changed[cid].clear()
		stroke_preview_rendered[cid].clear()
		stroke_preview_rgb_refresh[cid] = false

		_mark_dirty(cid)

	# Finish area session
	area_stroke_active[area_id] = false
	area_stroke_canvases[area_id].clear()

	if !any_change or action["by_canvas"].empty():
		return
		
	_touch_shared_area(area_id)
	
	shared_undo_area[area_id].append(action)
	if shared_undo_area[area_id].size() > MAX_ACTIONS:
		shared_undo_area[area_id].pop_front()
	shared_redo_area[area_id].clear()

	# Store the stroke independently (includes my_before_* now too)
	my_shared_stroke_history[area_id].append(action.duplicate(true))






# ---- Area versions (requested) ----

func stroke_begin_shared_area(area_or_canvas_id: int) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# Start a new area stroke session
	area_stroke_active[area_id] = true
	area_stroke_canvases[area_id].clear()


func stroke_add_shared_area(area_pixels: Array, area_or_canvas_id: int) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if !area_stroke_active.get(area_id, false):
		return
	if area_pixels.empty():
		return

	for entry in area_pixels:
		if typeof(entry) != TYPE_ARRAY or entry.size() < 2:
			continue

		var area_pos: Vector2 = entry[0]
		var v = entry[1]

		var hit := area_hit(area_id, area_pos)
		if hit.empty():
			continue

		var cid := int(hit["canvas_id"])
		var pos: Vector2 = hit["pos"]
		
		if _circle_active(cid) and !canvas_pos_in_circle(cid, pos):
			continue
			
		if !_ensure_canvas(cid):
			continue

		area_stroke_canvases[area_id][cid] = true
		_ensure_shared_preview_canvas(cid)

		var pd_prev: Dictionary = stroke_preview_pd[cid]
		var rgb_prev: Dictionary = stroke_preview_rgb[cid]
		var changed: Dictionary = stroke_preview_changed[cid]
		var rendered: Dictionary = stroke_preview_rendered[cid]

		if typeof(v) == TYPE_INT and int(v) == 5:
			rgb_prev[pos] = true
			pd_prev.erase(pos)
		else:
			var col8 := _to_color8(v)
			rgb_prev.erase(pos)
			pd_prev[pos] = col8

		changed[pos] = true
		rendered[pos] = true

		_mark_dirty(cid)



func stroke_commit_shared_area(area_or_canvas_id: int) -> void:
	# Reuse shared commit (it already works by area_id via get_area_id())
	stroke_commit_shared(area_or_canvas_id)


func stroke_cancel_shared_area(area_or_canvas_id: int) -> void:
	stroke_cancel_shared(area_or_canvas_id)

func stroke_begin_local_area(area_or_canvas_id: int, layer_id := -1) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# Resolve layer
	if layer_id == -1:
		layer_id = int(local_active_layer.get(area_id, 1))
	if _get_layer_area(area_id, int(layer_id)) == null:
		return

	# If an area-stroke is already active, cancel it cleanly
	if local_area_stroke_active.get(area_id, false):
		stroke_cancel_local_area(area_id)

	local_area_stroke_active[area_id] = true
	local_area_stroke_layer[area_id] = int(layer_id)
	local_area_stroke_canvases[area_id].clear()


func stroke_add_local_area(area_pixels: Array, area_or_canvas_id: int) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if !local_area_stroke_active.get(area_id, false):
		return
	if area_pixels.empty():
		return

	var layer_id := int(local_area_stroke_layer.get(area_id, 1))
	if _get_layer_area(area_id, layer_id) == null:
		return

	for entry in area_pixels:
		if typeof(entry) != TYPE_ARRAY or entry.size() < 2:
			continue

		var area_pos: Vector2 = entry[0]
		var v = entry[1]

		var hit := area_hit(area_id, area_pos)
		if hit.empty():
			continue

		var cid := int(hit["canvas_id"])
		var pos: Vector2 = hit["pos"]
		
		if _circle_active(cid) and !canvas_pos_in_circle(cid, pos):
			continue

		if !_ensure_canvas(cid):
			continue
		_ensure_canvas_runtime(cid)

		# First touch of this canvas in this AREA stroke: initialize its preview buffers
		if !local_area_stroke_canvases[area_id].has(cid):
			local_area_stroke_canvases[area_id][cid] = true

			local_stroke_active[cid] = true
			local_stroke_layer[cid] = layer_id

			local_stroke_preview_pd[cid].clear()
			local_stroke_preview_rgb[cid].clear()
			local_stroke_preview_changed[cid].clear()
			local_stroke_preview_rendered[cid].clear()

		var pd_prev: Dictionary = local_stroke_preview_pd[cid]
		var rgb_prev: Dictionary = local_stroke_preview_rgb[cid]
		var changed: Dictionary = local_stroke_preview_changed[cid]
		var rendered: Dictionary = local_stroke_preview_rendered[cid]

		if typeof(v) == TYPE_INT and int(v) == 5:
			rgb_prev[pos] = true
			pd_prev.erase(pos)
		else:
			var col8 := _to_color8(v)
			rgb_prev.erase(pos)
			pd_prev[pos] = col8

		changed[pos] = true
		rendered[pos] = true

		_mark_dirty(cid)


func stroke_cancel_local_area(area_or_canvas_id: int) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if !local_area_stroke_active.get(area_id, false):
		return

	for cid_any in local_area_stroke_canvases.get(area_id, {}):
		var cid := int(cid_any)
		if !_ensure_canvas(cid):
			continue
		# Reuse existing per-canvas cancel (restores pixels correctly)
		stroke_cancel_local(cid)

	local_area_stroke_active[area_id] = false
	local_area_stroke_layer[area_id] = -1
	local_area_stroke_canvases[area_id].clear()


func stroke_commit_local_area(area_or_canvas_id: int) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if !local_area_stroke_active.get(area_id, false):
		return

	var layer_id := int(local_area_stroke_layer.get(area_id, 1))
	var layer = _get_layer_area(area_id, layer_id)
	if layer == null:
		stroke_cancel_local_area(area_id)
		return

	var action := {
		"type": "local_area_stroke",
		"area_id": area_id,
		"layer_id": layer_id,
		"by_canvas": {}
	}

	var any_change := false

	for cid_any in local_area_stroke_canvases.get(area_id, {}):
		var cid := int(cid_any)
		if !_ensure_canvas(cid):
			continue

		var pd_prev: Dictionary = local_stroke_preview_pd.get(cid, {})
		var rgb_prev: Dictionary = local_stroke_preview_rgb.get(cid, {})
		if pd_prev.empty() and rgb_prev.empty():
			# still cancel this canvas preview to restore properly
			stroke_cancel_local(cid)
			continue

		# positions
		var pos_set := {}
		for p in pd_prev: pos_set[p] = true
		for p in rgb_prev: pos_set[p] = true
		var positions := pos_set.keys()

		# BEFORE snapshot
		var before_pd := {}
		var before_rgb := {}

		var lpd_by: Dictionary = layer["pd_by_canvas"]
		var lrgb_by: Dictionary = layer["rgb_by_canvas"]
		if !lpd_by.has(cid): lpd_by[cid] = {}
		if !lrgb_by.has(cid): lrgb_by[cid] = {}

		var lpd: Dictionary = lpd_by[cid]
		var lrgb: Dictionary = lrgb_by[cid]

		for p in pos_set:
			if lrgb.has(p):
				before_rgb[p] = true
			elif lpd.has(p):
				before_pd[p] = lpd[p]

		# AFTER snapshot from preview
		var after_pd := {}
		var after_rgb := {}
		for p in pos_set:
			if rgb_prev.has(p):
				after_rgb[p] = true
			elif pd_prev.has(p):
				var col8: Color = pd_prev[p]
				if col8.a != 0:
					after_pd[p] = col8

		# Apply AFTER into the layer
		for p in pos_set:
			_apply_state_to_layer_area(layer, cid, p, after_pd, after_rgb)

		# Update composite for these positions
		_update_composite_positions(area_id, cid, pos_set)

		# Record action part
		action["by_canvas"][cid] = {
			"positions": positions,
			"before_pd": before_pd,
			"before_rgb": before_rgb,
			"after_pd": after_pd,
			"after_rgb": after_rgb
		}

		any_change = true

		# Clear preview + restore pixels (now restored from composite which includes AFTER)
		stroke_cancel_local(cid)

	# End area session
	local_area_stroke_active[area_id] = false
	local_area_stroke_layer[area_id] = -1
	local_area_stroke_canvases[area_id].clear()

	if !any_change or action["by_canvas"].empty():
		return

	_push_local_action_area(area_id, action)


# ------------------------
# My strokes mirroring (area layer 0)
# ------------------------

func _apply_to_my_strokes_area(area_id: int, canvas_id: int, pos_set: Dictionary, st_pd: Dictionary, st_rgb: Dictionary) -> void:
	var my_id = my_layer_id.get(area_id, 0)
	var layer = _get_layer_area(area_id, my_id)
	if layer == null:
		return

	var pd_by: Dictionary = layer["pd_by_canvas"]
	var rgb_by: Dictionary = layer["rgb_by_canvas"]

	if !pd_by.has(canvas_id): pd_by[canvas_id] = {}
	if !rgb_by.has(canvas_id): rgb_by[canvas_id] = {}

	var pd: Dictionary = pd_by[canvas_id]
	var rgb: Dictionary = rgb_by[canvas_id]

	for p in pos_set:
		pd.erase(p)
		rgb.erase(p)
		if st_rgb.has(p):
			rgb[p] = true
		elif st_pd.has(p):
			var c: Color = st_pd[p]
			if c.a != 0:
				pd[p] = c

	# If overlay is enabled, composite should update for these positions only if My Strokes is visible.
	var showing = local_view_enabled.get(area_id, false) and (bool(layer.get("visible", false)) or my_strokes_solo.get(area_id, false))
	if showing:
		if bool(layer.get("visible", false)):
			_update_composite_positions(area_id, canvas_id, pos_set) # only needed if part of composite
		for p in pos_set:
			local_overlay_changed[canvas_id][p] = true
		_mark_dirty(canvas_id)



# ------------------------
# Shared undo/redo (best-effort conflict-aware)
# ------------------------
func undo_shared(area_or_canvas_id) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		area_id = _last_shared_area_touched
	if area_id == -1:
		return

	if _area_busy.get(area_id, false):
		return

	_touch_shared_area(area_id)
	_ensure_area_runtime(area_id)

	# If a shared preview stroke is active, cancel it first
	if area_stroke_active.get(area_id, false):
		stroke_cancel_shared(area_id)
		return

	if shared_undo_area[area_id].empty():
		return

	var action = shared_undo_area[area_id].pop_back()
	shared_redo_area[area_id].append(action)

	if _shared_action_estimated_size(action) >= ASYNC_ACTION_THRESHOLD:
		_area_busy[area_id] = true
		call_deferred("_apply_shared_action_async", area_id, action, true)
		return

	for cid_raw in action["by_canvas"]:
		var cid := int(cid_raw)
		if !_ensure_canvas(cid):
			continue

		var part: Dictionary = action["by_canvas"][cid]

		var after_pd: Dictionary = part.get("after_pd", {})
		var after_rgb: Dictionary = part.get("after_rgb", {})
		var before_pd: Dictionary = part.get("before_pd", {})
		var before_rgb: Dictionary = part.get("before_rgb", {})

		# My Strokes "restore-to" state for undo
		var my_before_pd: Dictionary = part.get("my_before_pd", {})
		var my_before_rgb: Dictionary = part.get("my_before_rgb", {})

		var applied_shared := {}
		var restore_my := {}

		var positions: Array = part.get("positions", [])
		for p_raw in positions:
			if typeof(p_raw) != TYPE_VECTOR2:
				continue
			var p := Vector2(int(p_raw.x), int(p_raw.y))

			# best-effort shared revert (only if shared matches expected AFTER)
			if _shared_matches_expected(cid, p, after_pd, after_rgb):
				_apply_state_to_shared(cid, p, before_pd, before_rgb)
				pending_pixels[cid].append(p)
				applied_shared[p] = true

			# restore My Strokes to what it had BEFORE this action (only if it still matches AFTER)
			if _my_strokes_matches_expected(area_id, cid, p, part["after_pd"], part["after_rgb"]):
				restore_my[p] = true

		# Apply My Strokes restore ONCE (this function already handles overlay dirties when visible/solo)
		if !restore_my.empty():
			var my_pd: Dictionary = part.get("my_before_pd", {})
			var my_rgb: Dictionary = part.get("my_before_rgb", {})
			_apply_to_my_strokes_area(area_id, cid, restore_my, my_pd, my_rgb)

		# Send network only for shared pixels that actually changed
		if !applied_shared.empty():
			_queue_send_from_current_shared(cid, applied_shared)

		if !applied_shared.empty():
			_mark_dirty(cid)





func redo_shared(area_or_canvas_id) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		area_id = _last_shared_area_touched
	if area_id == -1:
		return

	if _area_busy.get(area_id, false):
		return


	_touch_shared_area(area_id)
	_ensure_area_runtime(area_id)

	if area_stroke_active.get(area_id, false):
		stroke_cancel_shared(area_id)

	if shared_redo_area[area_id].empty():
		return

	var action = shared_redo_area[area_id].pop_back()
	shared_undo_area[area_id].append(action)
	
	if _shared_action_estimated_size(action) >= ASYNC_ACTION_THRESHOLD:
		_area_busy[area_id] = true
		call_deferred("_apply_shared_action_async", area_id, action, false)
		return
		
	for cid_raw in action["by_canvas"]:
		var cid := int(cid_raw)
		if !_ensure_canvas(cid):
			continue

		var part: Dictionary = action["by_canvas"][cid]

		# Positions successfully re-applied in shared
		var applied_shared := {}

		# Positions to re-add into My Strokes (even if shared can't apply)
		var add_my := {}
		var my_before_pd: Dictionary = part.get("my_before_pd", {})
		var my_before_rgb: Dictionary = part.get("my_before_rgb", {})

		for p_raw in part["positions"]:
			if typeof(p_raw) != TYPE_VECTOR2:
				continue
			var p := Vector2(int(p_raw.x), int(p_raw.y))

			# --- best-effort shared reapply (only if shared matches expected BEFORE) ---
			if _shared_matches_expected(cid, p, part["before_pd"], part["before_rgb"]):
				_apply_state_to_shared(cid, p, part["after_pd"], part["after_rgb"])
				pending_pixels[cid].append(p)
				applied_shared[p] = true


			if _my_strokes_matches_expected(area_id, cid, p, my_before_pd, my_before_rgb):
				add_my[p] = true


		if !add_my.empty():
			_apply_to_my_strokes_area(area_id, cid, add_my, part["after_pd"], part["after_rgb"])

			# If overlay/solo view is active, repaint immediately
			if local_view_enabled.get(area_id, false):
				if !local_overlay_changed.has(cid):
					local_overlay_changed[cid] = {}
				for mp in add_my:
					local_overlay_changed[cid][mp] = true
				_mark_dirty(cid)

		if !applied_shared.empty():
			_queue_send_from_current_shared(cid, applied_shared)

		if !applied_shared.empty() or !add_my.empty():
			_mark_dirty(cid)


func _shared_action_estimated_size(action: Dictionary) -> int:
	var total := 0
	var by_canvas: Dictionary = action.get("by_canvas", {})
	for cid in by_canvas:
		var part: Dictionary = by_canvas[cid]
		total += int(part.get("positions", []).size())
	return total


func _apply_shared_action_async(area_id: int, action: Dictionary, undoing: bool) -> void:
	var by_canvas: Dictionary = action.get("by_canvas", {})

	for cid_raw in by_canvas:
		var cid := int(cid_raw)
		if !_ensure_canvas(cid):
			continue

		var part: Dictionary = by_canvas[cid]
		var positions: Array = part.get("positions", [])

		# Shared expected/apply maps
		var exp_pd: Dictionary = part["after_pd"] if undoing else part["before_pd"]
		var exp_rgb: Dictionary = part["after_rgb"] if undoing else part["before_rgb"]
		var apply_pd: Dictionary = part["before_pd"] if undoing else part["after_pd"]
		var apply_rgb: Dictionary = part["before_rgb"] if undoing else part["after_rgb"]

		# My Strokes expected/apply maps
		# - undo: expect current == after, apply == my_before (restore what My Strokes had)
		# - redo: expect current == my_before, apply == after
		var my_before_pd: Dictionary = part.get("my_before_pd", {})
		var my_before_rgb: Dictionary = part.get("my_before_rgb", {})

		var my_exp_pd: Dictionary = part["after_pd"] if undoing else my_before_pd
		var my_exp_rgb: Dictionary = part["after_rgb"] if undoing else my_before_rgb
		var my_apply_pd: Dictionary = my_before_pd if undoing else part["after_pd"]
		var my_apply_rgb: Dictionary = my_before_rgb if undoing else part["after_rgb"]

		var i := 0
		while i < positions.size():
			var end := min(i + UNDO_APPLY_BUDGET_PER_FRAME, positions.size())

			var applied_shared := {}
			var apply_my := {}

			for j in range(i, end):
				var p_raw = positions[j]
				if typeof(p_raw) != TYPE_VECTOR2:
					continue
				var p := Vector2(int(p_raw.x), int(p_raw.y))

				# Shared best-effort apply
				if _shared_matches_expected(cid, p, exp_pd, exp_rgb):
					_apply_state_to_shared(cid, p, apply_pd, apply_rgb)
					pending_pixels[cid].append(p)
					applied_shared[p] = true

				# My Strokes best-effort apply (separate from shared)
				if _my_strokes_matches_expected(area_id, cid, p, my_exp_pd, my_exp_rgb):
					apply_my[p] = true

			# Apply My Strokes slice (restore or reapply)
			if !apply_my.empty():
				_apply_to_my_strokes_area(area_id, cid, apply_my, my_apply_pd, my_apply_rgb)

				# If you're currently viewing My Strokes (overlay/solo), force repaint
				if local_view_enabled.get(area_id, false):
					if !local_overlay_changed.has(cid):
						local_overlay_changed[cid] = {}
					for mp in apply_my:
						local_overlay_changed[cid][mp] = true
					_mark_dirty(cid)

			# Send network only for what actually changed in shared this slice
			if !applied_shared.empty():
				_queue_send_from_current_shared(cid, applied_shared)

			_mark_dirty(cid)

			i = end
			yield(get_tree(), "idle_frame")

	# done
	_area_busy[area_id] = false




func _shared_matches_expected(canvas_id, pos, exp_pd: Dictionary, exp_rgb: Dictionary) -> bool:
	var cur_rgb = rgb_chalk_positions[canvas_id]
	var cur_pd = pixel_data_map[canvas_id]

	var exp_is_rgb := exp_rgb.has(pos)
	var exp_has_pd := exp_pd.has(pos)

	if exp_is_rgb:
		return cur_rgb.has(pos)

	if !exp_has_pd:
		return !cur_rgb.has(pos) and !cur_pd.has(pos)

	if cur_rgb.has(pos):
		return false
	if !cur_pd.has(pos):
		return false
	return _color8_equal(cur_pd[pos], exp_pd[pos])

func _my_strokes_matches_expected(area_id: int, canvas_id: int, pos: Vector2, exp_pd: Dictionary, exp_rgb: Dictionary) -> bool:
	# Checks expected state against the My Strokes layer (layer id = my_layer_id[area_id])
	var my_id := int(my_layer_id.get(area_id, 0))
	var layer = _get_layer_area(area_id, my_id)
	if layer == null:
		return false

	var pd_by: Dictionary = layer.get("pd_by_canvas", {})
	var rgb_by: Dictionary = layer.get("rgb_by_canvas", {})

	var cur_pd: Dictionary = pd_by.get(canvas_id, {})
	var cur_rgb: Dictionary = rgb_by.get(canvas_id, {})

	var key := Vector2(int(pos.x), int(pos.y))

	var exp_is_rgb := exp_rgb.has(key)
	var exp_has_pd := exp_pd.has(key)

	# expected rainbow
	if exp_is_rgb:
		return cur_rgb.has(key)

	# expected empty
	if !exp_has_pd:
		return !cur_rgb.has(key) and !cur_pd.has(key)

	# expected normal color
	if cur_rgb.has(key):
		return false
	if !cur_pd.has(key):
		return false
	return _color8_equal(cur_pd[key], exp_pd[key])


func _apply_state_to_shared(canvas_id, pos, st_pd: Dictionary, st_rgb: Dictionary) -> void:
	var pd = pixel_data_map[canvas_id]
	var rgb = rgb_chalk_positions[canvas_id]

	pd.erase(pos)
	rgb.erase(pos)

	if st_rgb.has(pos):
		rgb[pos] = true
		return

	if st_pd.has(pos):
		var col8: Color = st_pd[pos]
		if col8.a != 0:
			pd[pos] = col8


# ------------------------
# Publishing (local -> shared) overwrite-only for now
# ------------------------

func publish_local_to_shared(area_or_canvas_id: int) -> void:
	var area_id := _resolve_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	var action := {
		"type": "publish",
		"area_id": area_id,
		"by_canvas": {}
	}

	var members: Array = drawing_areas.get(area_id, [])
	for mem in members:
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1 or !_ensure_canvas(cid):
			continue

		var after_pd := {}
		var after_rgb := {}
		var pos_set := {}

		var layers: Array = local_layers.get(area_id, [])
		for i in range(layers.size() - 1, -1, -1):
			var L: Dictionary = layers[i]
			# EXCLUDE My Strokes from publishing
			if int(L.get("id", -1)) == int(my_layer_id.get(area_id, 0)):
				continue
			if !L.get("visible", true):
				continue

			var pd_by: Dictionary = L.get("pd_by_canvas", {})
			var rgb_by: Dictionary = L.get("rgb_by_canvas", {})
			var pd: Dictionary = pd_by.get(cid, {})
			var rgb: Dictionary = rgb_by.get(cid, {})

			for p in rgb:
				after_rgb[p] = true
				after_pd.erase(p)
				pos_set[p] = true
			for p in pd:
				var c: Color = pd[p]
				after_rgb.erase(p)
				if c.a == 0:
					after_pd.erase(p)
				else:
					after_pd[p] = c
				pos_set[p] = true

		if pos_set.empty():
			continue

		# shared BEFORE snapshot
		var before_pd := {}
		var before_rgb := {}
		var base_pd: Dictionary = pixel_data_map[cid]
		var base_rgb: Dictionary = rgb_chalk_positions[cid]
		for p in pos_set:
			if base_rgb.has(p):
				before_rgb[p] = true
			elif base_pd.has(p):
				before_pd[p] = base_pd[p]

		# My Strokes BEFORE snapshot (so undo doesn't inject other players)
		var my_before_pack := _snapshot_my_strokes_before(area_id, cid, pos_set)
		var my_before_pd: Dictionary = my_before_pack["pd"]
		var my_before_rgb: Dictionary = my_before_pack["rgb"]

		# apply publish into shared
		for p in pos_set:
			_apply_state_to_shared(cid, p, after_pd, after_rgb)
			pending_pixels[cid].append(p)

		# mirror into My Strokes for exactly what publish changed on shared (pos_set)
		_apply_to_my_strokes_area(area_id, cid, pos_set, after_pd, after_rgb)

		action["by_canvas"][cid] = {
			"positions": pos_set.keys(),
			"before_pd": before_pd,
			"before_rgb": before_rgb,
			"after_pd": after_pd,
			"after_rgb": after_rgb,

			"my_before_pd": my_before_pd,
			"my_before_rgb": my_before_rgb
		}

		_queue_send_states(cid, pos_set, after_pd, after_rgb)
		_mark_dirty(cid)

	if action["by_canvas"].empty():
		return
		
	_touch_shared_area(area_id)

	shared_undo_area[area_id].append(action)
	if shared_undo_area[area_id].size() > MAX_ACTIONS:
		shared_undo_area[area_id].pop_front()
	shared_redo_area[area_id].clear()

	my_shared_stroke_history[area_id].append(action.duplicate(true))

func restore_my_strokes_layer(area_or_canvas_id := -1) -> void:
	var area_id := _resolve_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	if !my_shared_stroke_history.has(area_id):
		return
	var hist: Array = my_shared_stroke_history[area_id]
	if hist.empty():
		return

	var my_id := int(my_layer_id.get(area_id, 0))
	var my_layer = _get_layer_area(area_id, my_id)
	if my_layer == null:
		return

	# Clear current contents
	var pd_by: Dictionary = my_layer.get("pd_by_canvas", {})
	var rgb_by: Dictionary = my_layer.get("rgb_by_canvas", {})
	pd_by.clear()
	rgb_by.clear()
	my_layer["pd_by_canvas"] = pd_by
	my_layer["rgb_by_canvas"] = rgb_by

	# Re-apply history (final state wins)
	for act in hist:
		if typeof(act) != TYPE_DICTIONARY:
			continue
		var by_canvas: Dictionary = act.get("by_canvas", {})
		for cid_raw in by_canvas.keys():
			var cid := int(cid_raw)
			var part: Dictionary = by_canvas[cid_raw]

			var after_pd: Dictionary = part.get("after_pd", {})
			var after_rgb: Dictionary = part.get("after_rgb", {})
			var positions: Array = part.get("positions", [])

			# Apply only declared positions
			for p_raw in positions:
				if typeof(p_raw) != TYPE_VECTOR2:
					continue
				var p := Vector2(int(p_raw.x), int(p_raw.y))
				_apply_state_to_layer_area(my_layer, cid, p, after_pd, after_rgb)

	# If My Strokes is currently visible (or solo mode is active), refresh the view.
	var showing = local_view_enabled.get(area_id, false) and (bool(my_layer.get("visible", false)) or my_strokes_solo.get(area_id, false))
	if showing:
		_rebuild_local_composite_area(area_id)
		_mark_full_repaint_area(area_id)

func publish_my_strokes_to_shared(area_or_canvas_id := -1, restore_first := true) -> void:
	var area_id := _resolve_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# Safety: don't mix with in-progress previews
	if area_stroke_active.get(area_id, false):
		stroke_cancel_shared_area(area_id)
	if local_area_stroke_active.get(area_id, false):
		stroke_cancel_local_area(area_id)

	if restore_first:
		restore_my_strokes_layer(area_id)

	var my_id = int(my_layer_id.get(area_id, 0))
	var my_layer = _get_layer_area(area_id, my_id)
	if my_layer == null:
		return

	var action := {
		"type": "publish_my_strokes",
		"area_id": area_id,
		"by_canvas": {}
	}

	var members: Array = drawing_areas.get(area_id, [])
	for mem in members:
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1 or !_ensure_canvas(cid):
			continue

		var pd_by: Dictionary = my_layer.get("pd_by_canvas", {})
		var rgb_by: Dictionary = my_layer.get("rgb_by_canvas", {})

		var src_pd: Dictionary = pd_by.get(cid, {})
		var src_rgb: Dictionary = rgb_by.get(cid, {})

		# Positions affected = union of keys in My Strokes for this canvas
		var pos_set := {}
		for p in src_pd.keys():
			pos_set[p] = true
		for p in src_rgb.keys():
			pos_set[p] = true

		if pos_set.empty():
			continue

		# Shared BEFORE snapshot
		var before_pd := {}
		var before_rgb := {}
		var base_pd: Dictionary = pixel_data_map[cid]
		var base_rgb: Dictionary = rgb_chalk_positions[cid]
		for p in pos_set:
			if base_rgb.has(p):
				before_rgb[p] = true
			elif base_pd.has(p):
				before_pd[p] = base_pd[p]

		# My Strokes BEFORE snapshot (for safe undo semantics)
		var my_before_pack := _snapshot_my_strokes_before(area_id, cid, pos_set)
		var my_before_pd: Dictionary = my_before_pack["pd"]
		var my_before_rgb: Dictionary = my_before_pack["rgb"]

		# AFTER = what My Strokes currently contains
		var after_pd: Dictionary = src_pd.duplicate(true)
		var after_rgb: Dictionary = src_rgb.duplicate(true)

		# Apply to shared
		for p in pos_set:
			_apply_state_to_shared(cid, p, after_pd, after_rgb)
			pending_pixels[cid].append(p)

		# Keep My Strokes consistent (usually no-op, but keeps behavior uniform)
		_apply_to_my_strokes_area(area_id, cid, pos_set, after_pd, after_rgb)

		# Record action (undoable)
		action["by_canvas"][cid] = {
			"positions": pos_set.keys(),
			"before_pd": before_pd,
			"before_rgb": before_rgb,
			"after_pd": after_pd,
			"after_rgb": after_rgb,
			"my_before_pd": my_before_pd,
			"my_before_rgb": my_before_rgb
		}

		# Network it
		_queue_send_states(cid, pos_set, after_pd, after_rgb)
		_mark_dirty(cid)

	if (action["by_canvas"] as Dictionary).empty():
		return

	_touch_shared_area(area_id)

	shared_undo_area[area_id].append(action)
	if shared_undo_area[area_id].size() > MAX_ACTIONS:
		shared_undo_area[area_id].pop_front()
	shared_redo_area[area_id].clear()

	# Optional: keep history (so restore continues to reflect publish operations)
	my_shared_stroke_history[area_id].append(action.duplicate(true))

# ------------------------
# Existing “immediate” APIs (kept for compatibility)
# ------------------------

func set_pixel_array_color8(pixels: Array, id) -> void:
	id = int(id)
	if !_ensure_canvas(id) or pixels.empty():
		return

	var w = width[id]
	var h = height[id]
	var pd: Dictionary = pixel_data_map[id]
	var rgb_set: Dictionary = rgb_chalk_positions[id]

	for entry in pixels:
		var pos = entry[0]
		pos = Vector2(int(pos.x), int(pos.y))
		if pos.x < 0 or pos.x >= w or pos.y < 0 or pos.y >= h:
			continue

		var col8 = _to_color8(entry[1])

		rgb_set.erase(pos)
		if col8.a == 0:
			pd.erase(pos)
		else:
			pd[pos] = col8

		pending_pixels[id].append(pos)

	_mark_dirty(id)


func clear(canvas_id) -> void:
	canvas_id = int(canvas_id)
	if !_ensure_canvas(canvas_id):
		return

	pixel_data_map[canvas_id].clear()
	rgb_chalk_positions[canvas_id].clear()

	var img: Image = image[canvas_id]
	var tex: ImageTexture = texture[canvas_id]
	img.lock()
	img.fill(Color(0, 0, 0, 0))
	img.unlock()
	tex.set_data(img)

	_mark_dirty(canvas_id)


func get_used_cells(canvas_id) -> Array:
	canvas_id = int(canvas_id)
	var used := []
	if !_ensure_canvas(canvas_id):
		return used

	var pd: Dictionary = pixel_data_map[canvas_id]
	var rgb_set: Dictionary = rgb_chalk_positions[canvas_id]

	used = pd.keys()
	for pos in rgb_set:
		used.append(pos)

	return used


func is_cell_used(pos: Vector2, canvas_id) -> bool:
	canvas_id = int(canvas_id)
	if !_ensure_canvas(canvas_id):
		return false
	pos = Vector2(int(pos.x), int(pos.y))
	return pixel_data_map[canvas_id].has(pos) or rgb_chalk_positions[canvas_id].has(pos)


func get_rgba_at(pos: Vector2, canvas_id):
	canvas_id = int(canvas_id)
	if !_ensure_canvas(canvas_id):
		return false

	var key = Vector2(int(pos.x), int(pos.y))
	if rgb_chalk_positions[canvas_id].has(key):
		return rgb_update_color_yay
	if pixel_data_map[canvas_id].has(key):
		return pixel_data_map[canvas_id][key]
	return false


# ------------------------
# Color helpers
# ------------------------

func unpack_color8(col_int: int) -> Color:
	if col_int < 0:
		return Color8(0, 0, 0, 0)

	if col_int == 5:
		return rgb_update_color_yay

	if color_map.has(col_int):
		return color_map[col_int]

	var raw := col_int - SAFE_OFFSET
	var denom := float(COLOR_LEVELS - 1)

	var r_lvl := int((raw >> (COLOR_BITS * 2)) & COLOR_MASK)
	var g_lvl := int((raw >> COLOR_BITS) & COLOR_MASK)
	var b_lvl := int(raw & COLOR_MASK)

	var r := int(round(float(r_lvl) * 255.0 / denom))
	var g := int(round(float(g_lvl) * 255.0 / denom))
	var b := int(round(float(b_lvl) * 255.0 / denom))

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


func _to_color8(v) -> Color:
	if typeof(v) == TYPE_COLOR:
		return Color8(int(v.r8), int(v.g8), int(v.b8), int(v.a8))
	if typeof(v) == TYPE_INT:
		if int(v) < 0:
			return Color8(0, 0, 0, 0)
		return unpack_color8(int(v))
	return Color8(0, 0, 0, 0)


func _color8_equal(a: Color, b: Color) -> bool:
	return int(a.r8) == int(b.r8) and int(a.g8) == int(b.g8) and int(a.b8) == int(b.b8) and int(a.a8) == int(b.a8)


# ------------------------
# Export helpers
# ------------------------

func export_pixel_data(canvas_id) -> Array:
	canvas_id = int(canvas_id)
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
	canvas_id = int(canvas_id)
	var data := []
	if !_ensure_canvas(canvas_id):
		return data

	var pd: Dictionary = pixel_data_map[canvas_id]
	var rgb_set: Dictionary = rgb_chalk_positions[canvas_id]

	for key in pd:
		var col8 = pd[key]
		data.append([key, _best_vanilla_id(col8)])

	for key in rgb_set:
		data.append([key, 5])

	return data


func _best_vanilla_id(col8: Color) -> int:
	if col8 == Color(0,0,0,0):
		return -1
	if color_to_id.has(col8):
		return color_to_id[col8]

	var best_id = -1
	var best_dist = INF
	for vanilla_col in color_to_id:
		var dr = vanilla_col.r8 - col8.r8
		var dg = vanilla_col.g8 - col8.g8
		var db = vanilla_col.b8 - col8.b8
		var dist = dr*dr + dg*dg + db*db
		if dist < best_dist:
			best_dist = dist
			best_id = color_to_id[vanilla_col]
	return best_id


# ------------------------
# Sending helpers
# ------------------------

func _queue_send_states(canvas_id, pos_set: Dictionary, st_pd: Dictionary, st_rgb: Dictionary) -> void:
	var vbox: Dictionary = vanilla_outbox[canvas_id]
	var mbox: Dictionary = modded_outbox[canvas_id]

	for pos in pos_set:
		var col_int := -1
		var vanilla_id := -1

		if st_rgb.has(pos):
			col_int = 5
			vanilla_id = 5
		elif st_pd.has(pos):
			var c: Color = st_pd[pos]
			if c.a == 0:
				col_int = -1
				vanilla_id = -1
			else:
				col_int = pack_color8(c)
				vanilla_id = _best_vanilla_id(c)
		else:
			col_int = -1
			vanilla_id = -1

		# COALESCE: keep only latest value per pixel
		vbox[pos] = vanilla_id
		if vanilla_compat:
			mbox[pos] = col_int

	_mark_dirty(canvas_id)



func _queue_send_from_current_shared(canvas_id, pos_set: Dictionary) -> void:
	var st_pd := {}
	var st_rgb := {}
	for pos in pos_set:
		if rgb_chalk_positions[canvas_id].has(pos):
			st_rgb[pos] = true
		elif pixel_data_map[canvas_id].has(pos):
			st_pd[pos] = pixel_data_map[canvas_id][pos]
	_queue_send_states(canvas_id, pos_set, st_pd, st_rgb)

# ------------------------
# Bucket fill (flood fill) - area-space, based on FINAL displayed pixels
# ------------------------

func bucket_fill_auto_area(area_or_canvas_id: int, area_pos: Vector2, fill_v) -> void:
	var area_id := _resolve_area_id(area_or_canvas_id)
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# If local overlay is ON, bucket should affect what you're seeing (local)
	if local_view_enabled.get(area_id, false):
		bucket_fill_local_area(area_id, area_pos, fill_v)
	else:
		bucket_fill_shared_area(area_id, area_pos, fill_v)


func bucket_fill_shared_area(area_or_canvas_id: int, area_pos: Vector2, fill_v) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# Don't mix with an existing active stroke session
	if area_stroke_active.get(area_id, false):
		stroke_cancel_shared_area(area_id)

	var pixels := _bucket_collect_area_pixels(area_id, area_pos, fill_v)
	if pixels.empty():
		return

	# Commit as an atomic shared action (networked)
	stroke_begin_shared_area(area_id)
	stroke_add_shared_area(pixels, area_id)
	stroke_commit_shared_area(area_id)


func bucket_fill_local_area(area_or_canvas_id: int, area_pos: Vector2, fill_v, layer_id := -1) -> void:
	var area_id := get_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return
	_ensure_area_runtime(area_id)

	# Don't mix with an existing active local area stroke
	if local_area_stroke_active.get(area_id, false):
		stroke_cancel_local_area(area_id)

	var pixels := _bucket_collect_area_pixels(area_id, area_pos, fill_v)
	if pixels.empty():
		return

	# Commit as an atomic local action (undo/redo works via existing local stacks)
	stroke_begin_local_area(area_id, layer_id)
	stroke_add_local_area(pixels, area_id)
	stroke_commit_local_area(area_id)


func _bucket_collect_area_pixels(area_id: int, area_pos: Vector2, fill_v) -> Array:
	# Returns area_pixels: Array[[area_pos, fill_v], ...]
	# Region is defined by comparing FINAL displayed colors.

	# Normalize start position to integer pixel coords in area space
	var start_area := Vector2(int(area_pos.x), int(area_pos.y))
	
	var b := _area_bounds(area_id)
	var min_x = b["min_x"]
	var min_y = b["min_y"]
	var max_x = b["max_x"]
	var max_y = b["max_y"]

	var start_hit := area_hit(area_id, start_area)
	if start_hit.empty():
		return []

	var start_cid = int(start_hit["canvas_id"])
	var start_pos = start_hit["pos"]

	if _circle_active(start_cid) and !canvas_pos_in_circle(start_cid, start_pos):
		return []

	# target = what you SEE right now at the start pixel
	var target_col: Color = _final_color_at(start_cid, area_id, start_pos)

	# fill display color (also "what you see")
	var fill_col: Color
	if typeof(fill_v) == TYPE_INT and int(fill_v) == 5:
		fill_col = rgb_update_color_yay
	else:
		fill_col = _to_color8(fill_v)

	# If you're filling with the same displayed color, no-op
	if _display_color_equal(target_col, fill_col):
		return []

	var out := []
	var stack := [start_area]
	var visited := {}
	visited[start_area] = true

	while stack.size() > 0:
		var p: Vector2 = stack.pop_back()

		var hit := area_hit(area_id, p)
		if hit.empty():
			continue

		var cid := int(hit["canvas_id"])
		var cpos: Vector2 = hit["pos"]

		if _circle_active(cid) and !canvas_pos_in_circle(cid, cpos):
			continue
			
		var cur: Color = _final_color_at(cid, area_id, cpos)
		if !_display_color_equal(cur, target_col):
			continue

		# Add to output (area-space pixel + fill value)
		out.append([p, fill_v])

		# 4-neighbors
		# 4-neighbors (bounded + visited)
		var n1 := p + Vector2(1, 0)
		if n1.x >= min_x and n1.x <= max_x and n1.y >= min_y and n1.y <= max_y and !visited.has(n1):
			visited[n1] = true
			stack.append(n1)

		var n2 := p + Vector2(-1, 0)
		if n2.x >= min_x and n2.x <= max_x and n2.y >= min_y and n2.y <= max_y and !visited.has(n2):
			visited[n2] = true
			stack.append(n2)

		var n3 := p + Vector2(0, 1)
		if n3.x >= min_x and n3.x <= max_x and n3.y >= min_y and n3.y <= max_y and !visited.has(n3):
			visited[n3] = true
			stack.append(n3)

		var n4 := p + Vector2(0, -1)
		if n4.x >= min_x and n4.x <= max_x and n4.y >= min_y and n4.y <= max_y and !visited.has(n4):
			visited[n4] = true
			stack.append(n4)


	return out

func _area_bounds(area_id: int) -> Dictionary:
	var min_x :=  999999
	var min_y :=  999999
	var max_x := -999999
	var max_y := -999999

	for mem in drawing_areas.get(area_id, []):
		var center: Vector2 = mem.get("center", Vector2())
		# area_pos = local + center - CANVAS_HALF
		var a_min: Vector2 = center - CANVAS_HALF
		var a_max: Vector2 = center + CANVAS_HALF - Vector2(1, 1)

		min_x = min(min_x, int(a_min.x))
		min_y = min(min_y, int(a_min.y))
		max_x = max(max_x, int(a_max.x))
		max_y = max(max_y, int(a_max.y))

	return {"min_x":min_x, "min_y":min_y, "max_x":max_x, "max_y":max_y}



func _display_color_equal(a: Color, b: Color) -> bool:
	# Compare on displayed bytes (matches what you see)
	return int(a.r8) == int(b.r8) and int(a.g8) == int(b.g8) and int(a.b8) == int(b.b8) and int(a.a8) == int(b.a8)


# ---------- shared stroke wrappers (supports your alt method names) ----------
func _stroke_begin_shared_wrap(area_id: int) -> void:
	if has_method("stroke_begin_shared_area"):
		call("stroke_begin_shared_area", area_id)
	elif has_method("stroke_begin_shared"):
		call("stroke_begin_shared", area_id)

func _stroke_add_shared_area_wrap(edits: Array, area_id: int) -> void:
	if edits.empty():
		return
	if has_method("stroke_add_shared_area"):
		call("stroke_add_shared_area", edits, area_id)

func _stroke_commit_shared_wrap(area_id: int) -> void:
	if has_method("stroke_commit_shared_area"):
		call("stroke_commit_shared_area", area_id)
	elif has_method("stroke_commit_shared"):
		call("stroke_commit_shared", area_id)

# chunked adds so you don’t blow the arg/packet size
func _stroke_add_shared_area_chunked(edits: Array, area_id: int, chunk_size := 1024) -> void:
	var i := 0
	while i < edits.size():
		var endi := min(i + chunk_size, edits.size())
		_stroke_add_shared_area_wrap(edits.slice(i, endi), area_id)
		i = endi

# ---------- area members ----------
# Prefer an existing method if you have one. Otherwise, try to read the common "drawing_areas" structures.
func _get_area_members_safe(area_id: int) -> Array:
	if has_method("get_area_members"):
		return call("get_area_members", area_id)

	# Common fallback: drawing_areas[area_id] is either:
	# - an Array of {canvas_id, offset}
	# - a Dictionary with key "members" containing that Array
	if get("drawing_areas") != null:
		var da = drawing_areas.get(area_id, null)
		if da is Array:
			return da
		if da is Dictionary and da.has("members"):
			return da["members"]

	return []

# ---------- outside circle positions cache ----------
func _get_outside_circle_positions(canvas_id: int) -> Array:
	if _outside_circle_cache.has(canvas_id):
		return _outside_circle_cache[canvas_id]

	var arr := []
	# only compute for canvases that actually have circles
	if DEFAULT_CIRCLE_UNITS.has(canvas_id):
		for y in range(CANVAS_PX):
			for x in range(CANVAS_PX):
				var p := Vector2(x, y)
				if !canvas_pos_in_default_circle(canvas_id, p):
					arr.append(p)

	_outside_circle_cache[canvas_id] = arr
	return arr

# ------------------------------------------------------------
# PUBLIC: Clear shared pixels outside circle bounds (undoable)
# ------------------------------------------------------------
func shared_clear_outside_circle_bounds(area_or_canvas_id := -1) -> void:
	var area_id := _resolve_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return

	var members := _get_area_members_safe(area_id)
	if members.empty():
		return

	_stroke_begin_shared_wrap(area_id)

	var edits := []
	for m in members:
		var cid := int(m.get("canvas_id", -1))
		if cid == -1:
			continue
		# only circles on 0..3
		if !DEFAULT_CIRCLE_UNITS.has(cid):
			continue

		var off: Vector2 = m.get("offset", Vector2.ZERO)

		# We only need to touch positions outside the circle mask.
		var outside := _get_outside_circle_positions(cid)
		for p in outside:
			# Optional skip empties to keep the undo record smaller.
			# get_rgba_at(pos, canvas_id) in your project returns falsy / null for empty.
			if has_method("get_rgba_at"):
				var v = call("get_rgba_at", p, cid)
				if !v:
					continue

			edits.append([off + p, EMPTY_COLOR])

	# apply as one undoable action
	_stroke_add_shared_area_chunked(edits, area_id)
	_stroke_commit_shared_wrap(area_id)

# ------------------------------------------------------------
# PUBLIC: Fully wipe a drawing area in SHARED (undoable)
# ------------------------------------------------------------
func shared_wipe_drawing_area(area_or_canvas_id := -1) -> void:
	var area_id := _resolve_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return

	var members := _get_area_members_safe(area_id)
	if members.empty():
		return

	_stroke_begin_shared_wrap(area_id)

	var edits := []
	for m in members:
		var cid := int(m.get("canvas_id", -1))
		if cid == -1:
			continue
		var off: Vector2 = m.get("offset", Vector2.ZERO)

		# Wipe the full 200x200 region for each member canvas
		for y in range(CANVAS_PX):
			for x in range(CANVAS_PX):
				var p := Vector2(x, y)

				# Optional skip empties (saves undo size)
				if has_method("get_rgba_at"):
					var v = call("get_rgba_at", p, cid)
					if !v:
						continue

				edits.append([off + p, EMPTY_COLOR])

	_stroke_add_shared_area_chunked(edits, area_id)
	_stroke_commit_shared_wrap(area_id)


# ChangeManager.gd
func get_visible_sample(canvas_id: int, pos: Vector2) -> Dictionary:
	canvas_id = int(canvas_id)
	if !_ensure_canvas(canvas_id):
		return {"ok": false}

	var p := Vector2(int(pos.x), int(pos.y))

	_ensure_canvas_runtime(canvas_id)

	var area_id := get_area_id(canvas_id)
	if area_id != -1:
		_ensure_area_runtime(area_id)

	# FINAL composited visible color (shared + previews + local overlay)
	var col: Color = _final_color_at(canvas_id, area_id, p)

	# Optional: tell caller whether the visible source is "rainbow membership"
	var is_rgb := _visible_is_rgb_at(canvas_id, area_id, p)

	return {
		"ok": true,
		"color": Color8(col.r8, col.g8, col.b8, col.a8),
		"is_rgb": is_rgb,
		"rgb_color": Color8(rgb_update_color_yay.r8, rgb_update_color_yay.g8, rgb_update_color_yay.b8, rgb_update_color_yay.a8),
	}

func _visible_is_rgb_at(canvas_id: int, area_id: int, pos: Vector2) -> bool:
	# Mirror the same priority chain as _final_color_at()
	if area_id != -1 and local_view_enabled.get(area_id, false):
		# SOLO
		if my_strokes_solo.get(area_id, false):
			var my = _get_layer_area(area_id, int(my_layer_id.get(area_id, 0)))
			if my != null:
				var rgb: Dictionary = (my["rgb_by_canvas"] as Dictionary).get(canvas_id, {})
				if rgb.has(pos): return true
				# pd doesn't imply rgb

		# Local preview
		if local_stroke_active.get(canvas_id, false):
			if local_stroke_preview_rgb.get(canvas_id, {}).has(pos):
				return true

		# Local composite
		var comp_rgb_area: Dictionary = local_comp_rgb.get(area_id, {})
		var comp_rgb: Dictionary = comp_rgb_area.get(canvas_id, {})
		if comp_rgb.has(pos):
			return true

		# If shared is hidden and we didn't hit a local rgb source, it's not rgb-visible
		if !local_show_shared.get(area_id, true):
			return false

	# Shared preview
	if stroke_active.get(canvas_id, false) and stroke_preview_rgb.get(canvas_id, {}).has(pos):
		return true

	# Shared base
	return rgb_chalk_positions.get(canvas_id, {}).has(pos)

# ============================================================
# WIPE / RESET API (NEW)
# ============================================================

func reset_all_drawing_spaces() -> void:
	# Collect every area_id we can find from the per-area dictionaries
	var area_ids := {}

	for dict_name in [
		"area_members",
		"shared_undo_area",
		"shared_redo_area",
		"local_undo",
		"local_redo",
		"local_layers",
		"local_active_layer",
		"local_view_enabled",
		"local_show_shared"
	]:
		var d = get(dict_name)
		if typeof(d) == TYPE_DICTIONARY:
			for k in d.keys():
				area_ids[int(k)] = true

	# Wipe each area clean (uses the per-area wipe below)
	for a in area_ids.keys():
		wipe_drawing_space(int(a))

	# Also hard-clear canvas->area mapping dicts (names vary between versions)
	for map_name in ["canvas_to_area", "canvas_area_id", "canvas_area", "canvas_area_map"]:
		var m = get(map_name)
		if typeof(m) == TYPE_DICTIONARY:
			m.clear()

	# If you track hover context, clear it too
	if has_method("set_hover_context"):
		# safest: reset to "nothing"
		set_hover_context(-1, -1)

	# If you track any global stroke buffers/caches, clear them here as well.
	for maybe_cache in [
		"shared_stroke_buffer",
		"local_stroke_buffer",
		"stroke_preview_area",
		"stroke_preview_local",
		"stroke_active_area"
	]:
		var v = get(maybe_cache)
		if typeof(v) == TYPE_DICTIONARY or typeof(v) == TYPE_ARRAY:
			v.clear()


func wipe_drawing_space(area_id: int) -> void:
	if area_id == -1:
		return

	# If a stroke is in progress for this area, cancel it so buffers don't linger
	if has_method("stroke_cancel_shared_area"):
		stroke_cancel_shared_area(area_id)
	elif has_method("stroke_cancel_shared"):
		stroke_cancel_shared(area_id)

	if has_method("stroke_cancel_local_area"):
		stroke_cancel_local_area(area_id)
	elif has_method("stroke_cancel_local"):
		stroke_cancel_local(area_id)

	# Grab members first (so we can remove canvas->area links after)
	var members = null
	var area_members = get("area_members")
	if typeof(area_members) == TYPE_DICTIONARY and area_members.has(area_id):
		members = area_members[area_id]

	# Remove this area_id from all per-area dictionaries you use
	for dict_name in [
		"area_members",
		"shared_undo_area",
		"shared_redo_area",
		"local_undo",
		"local_redo",
		"local_layers",
		"local_active_layer",
		"local_view_enabled",
		"local_show_shared"
	]:
		var d = get(dict_name)
		if typeof(d) == TYPE_DICTIONARY and d.has(area_id):
			d.erase(area_id)

	# Remove canvas->area mappings for canvases that belonged to this area
	if members != null:
		for m in members:
			var cid := -1
			if typeof(m) == TYPE_DICTIONARY:
				cid = int(m.get("canvas_id", -1))
			else:
				cid = int(m)

			if cid != -1:
				for map_name in ["canvas_to_area", "canvas_area_id", "canvas_area", "canvas_area_map"]:
					var mm = get(map_name)
					if typeof(mm) == TYPE_DICTIONARY and mm.get(cid, null) == area_id:
						mm.erase(cid)


#file save

const AREA_TEXT_MAGIC := "AREA_TXT_V1"

func _ensure_parent_dir_for_file(abs_path: String) -> int:
	var dir_path := abs_path.get_base_dir()
	if dir_path == "" or dir_path == ".":
		return OK

	var d := Directory.new()
	if d.dir_exists(dir_path):
		return OK
	return d.make_dir_recursive(dir_path)


func _line_tokens(line: String):
	line = line.strip_edges()
	line = line.replace(",", " ")
	return line.split(" ", false)


func save_visible_area_to_path(area_or_canvas_id := -1, abs_path := "") -> int:
	var area_id := _resolve_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return ERR_DOES_NOT_EXIST
	if abs_path == "":
		return ERR_INVALID_PARAMETER

	var mk := _ensure_parent_dir_for_file(abs_path)
	if mk != OK:
		return mk

	var f := File.new()
	var err := f.open(abs_path, File.WRITE)
	if err != OK:
		return err

	f.store_line(AREA_TEXT_MAGIC)
	f.store_line("# Each line: ax ay v")
	f.store_line("# v = 5 for rainbow, else packed int from pack_color8().")

	_ensure_area_runtime(area_id)
	var members: Array = drawing_areas.get(area_id, [])
	if members.empty():
		f.close()
		return OK

	for mem in members:
		var cid := int(mem.get("canvas_id", -1))
		if cid == -1 or !_ensure_canvas(cid):
			continue

		var center: Vector2 = mem.get("center", mem.get("offset", Vector2.ZERO))
		var ax0 := int(center.x - CANVAS_HALF.x)
		var ay0 := int(center.y - CANVAS_HALF.y)

		for y in range(CANVAS_H):
			for x in range(CANVAS_W):
				var pos := Vector2(x, y)

				var col: Color = _final_color_at(cid, area_id, pos)
				if int(col.a8) == 0:
					continue

				var is_rgb := _visible_is_rgb_at(cid, area_id, pos)
				var v := 5 if is_rgb else pack_color8(Color8(col.r8, col.g8, col.b8, col.a8))

				var ax := ax0 + x
				var ay := ay0 + y
				f.store_line(str(ax) + " " + str(ay) + " " + str(v))

	f.close()
	return OK


func save_visible_area_to_desktop(area_or_canvas_id := -1, filename := "my_area.txt") -> int:
	var desktop := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)

	var abs_path := desktop.plus_file(filename)
	return save_visible_area_to_path(area_or_canvas_id, abs_path)


func save_visible_area_to_documents(area_or_canvas_id := -1, filename := "my_area.txt") -> int:
	var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	var abs_path := docs.plus_file(filename)
	return save_visible_area_to_path(area_or_canvas_id, abs_path)

func load_area_from_path(area_or_canvas_id := -1, abs_path := "", wipe_first := true) -> int:
	var area_id := _resolve_area_id(int(area_or_canvas_id))
	if area_id == -1:
		return ERR_DOES_NOT_EXIST
	if abs_path == "":
		return ERR_INVALID_PARAMETER

	var f := File.new()
	var err := f.open(abs_path, File.READ)
	if err != OK:
		return err

	_ensure_area_runtime(area_id)

	if wipe_first:
		shared_wipe_drawing_area(area_id)

	var edits := []
	edits.resize(0)

	var first_line := ""
	if !f.eof_reached():
		first_line = f.get_line().strip_edges()

	if first_line != AREA_TEXT_MAGIC and first_line != "":
		if !first_line.begins_with("#"):
			var t0 = _line_tokens(first_line)
			if t0.size() >= 3:
				var ax0 := int(t0[0])
				var ay0 := int(t0[1])
				var v0 := int(t0[2])
				edits.append([Vector2(ax0, ay0), v0])

	while !f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var t = _line_tokens(line)
		if t.size() < 3:
			continue

		var ax := int(t[0])
		var ay := int(t[1])
		var v := int(t[2])

		if area_hit(area_id, Vector2(ax, ay)).empty():
			continue

		edits.append([Vector2(ax, ay), v])

	f.close()

	if edits.empty():
		return OK

	# Apply as one undoable shared action
	stroke_begin_shared_area(area_id)
	_stroke_add_shared_area_chunked(edits, area_id, 1024)
	stroke_commit_shared_area(area_id)

	return OK

# ------------------------
# Networking
# ------------------------

func _send_canvas_update_packet(canvasData, canvas_id):
	var total := int(canvasData.size())
	var i := 0

	var my_id := int(Network.STEAM_ID)

	var area_id := get_area_id(int(canvas_id))
	var targets := []
	if area_id != -1:
		targets = area_get_recipients_or_empty(area_id) 

	while i < total:
		var chunk := []
		var end := min(i + MAX_PIXELS_PER_PACKET, total)
		for j in range(i, end):
			chunk.append(canvasData[j])

		var pkt := {"type": "chalk_packet", "data": chunk, "canvas_id": canvas_id}

		# Default behavior if no recipients set
		if targets.empty():
			Network._send_P2P_Packet(pkt, "peers", 2, Network.CHANNELS.CHALK)
		else:
			for sid_any in targets:
				var sid := int(sid_any)
				if sid == my_id:
					continue
				Network._send_P2P_Packet(pkt, str(sid), 2, Network.CHANNELS.CHALK)

		i = end



func _send_friendly_canvas_update_packet(vanilla_pixels, modded_pixels, canvas_id):
	var total := int(vanilla_pixels.size())
	if total <= 0:
		return

	# Keep arrays aligned (safety)
	if int(modded_pixels.size()) < total:
		total = int(modded_pixels.size())

	var my_id := int(Network.STEAM_ID)

	var area_id := get_area_id(int(canvas_id))
	var targets := []
	if area_id != -1:
		targets = area_get_recipients_or_empty(area_id)  # [] means "default behavior"
	
	var send_host_vanilla = false
	if (area_id in CanvasManager._spawned_area_ids) and !Mommy.hosted_server and !(Network.KNOWN_GAME_MASTER in Mommy.mod_user_id_array): #Make your owned spawned in drawing areas send host closest vanilla color if not hosted server and host doesnnt have mod
		send_host_vanilla = true

	var use_lobby := targets.empty()

	var lobby_ids := []
	if use_lobby:
		var lobby_cnt := int(Steam.getNumLobbyMembers(Mommy.lobby_id))
		lobby_ids.resize(lobby_cnt)
		for k in range(lobby_cnt):
			lobby_ids[k] = int(Steam.getLobbyMemberByIndex(Mommy.lobby_id, k))

	# Hosted-server delay logic
	var host_id := int(Network.KNOWN_GAME_MASTER)

	# Determine whether host is in the relevant recipient set
	var host_in_recipients := false
	if Mommy.hosted_server:
		if use_lobby:
			for sid in lobby_ids:
				if int(sid) == host_id:
					host_in_recipients = true
					break
		else:
			for sid_any in targets:
				if int(sid_any) == host_id:
					host_in_recipients = true
					break

	var do_delay := false
	if Mommy.hosted_server and host_in_recipients:
		do_delay = true

	# DELAY (because for some reason hosted servers send chalk packets out a second time after recieving them lmaoo
	if do_delay:
		# Send ALL chunks to HOST immediately
		if host_id != my_id:
			var i := 0
			while i < total:
				var end := min(i + MAX_PIXELS_PER_PACKET, total)
				var modded_chunk := []
				for j in range(i, end):
					modded_chunk.append(modded_pixels[j])

				Network._send_P2P_Packet(
					{"type": "chalk_packet", "data": modded_chunk, "canvas_id": canvas_id},
					str(host_id),
					2,
					Network.CHANNELS.CHALK
				)
				i = end

		var others := []
		if use_lobby:
			for sid2 in lobby_ids:
				var s2 := int(sid2)
				if s2 == host_id:
					continue
				if s2 == my_id:
					continue
				others.append(s2)
		else:
			for sid3_any in targets:
				var s3 := int(sid3_any)
				if s3 == host_id:
					continue
				if s3 == my_id:
					continue
				others.append(s3)

		# Send to everyone else after 1 second
		if others.size() > 0:
			call_deferred(
				"_send_friendly_canvas_update_packet_after_delay",
				vanilla_pixels.duplicate(true),
				modded_pixels.duplicate(true),
				int(canvas_id),
				others
			)

		return

	# NO-DELAY
	var i2 := 0
	while i2 < total:
		var end2 := min(i2 + MAX_PIXELS_PER_PACKET, total)

		var vanilla_chunk2 := []
		var modded_chunk2 := []
		for j2 in range(i2, end2):
			vanilla_chunk2.append(vanilla_pixels[j2])
			modded_chunk2.append(modded_pixels[j2])

		if use_lobby:
			for sid4 in lobby_ids:
				var steam_id := int(sid4)
				if steam_id == my_id:
					continue

				var is_mod := false
				if (steam_id in Mommy.mod_user_id_array) or ((steam_id == Network.KNOWN_GAME_MASTER) && !send_host_vanilla): #Make your owned spawned in drawing areas send host closest vanilla color if not hosted server and host doesnnt have mod
					is_mod = true

				var payload := vanilla_chunk2
				if is_mod:
					payload = modded_chunk2

				Network._send_P2P_Packet(
					{"type": "chalk_packet", "data": payload, "canvas_id": canvas_id},
					str(steam_id),
					2,
					Network.CHANNELS.CHALK
				)
		else:
			for sid5_any in targets:
				var sid5 := int(sid5_any)
				if sid5 == my_id:
					continue 

				var is_mod2 := false
				if (sid5 in Mommy.mod_user_id_array) or (sid5 == Network.KNOWN_GAME_MASTER):
					is_mod2 = true

				var payload2 := vanilla_chunk2
				if is_mod2:
					payload2 = modded_chunk2

				Network._send_P2P_Packet(
					{"type": "chalk_packet", "data": payload2, "canvas_id": canvas_id},
					str(sid5),
					2,
					Network.CHANNELS.CHALK
				)

		i2 = end2


func _send_friendly_canvas_update_packet_after_delay(vanilla_pixels, modded_pixels, canvas_id: int, recipients: Array) -> void:
	yield(get_tree().create_timer(1.0), "timeout")

	var total := int(vanilla_pixels.size())
	if total <= 0 or recipients.empty():
		return
	if int(modded_pixels.size()) < total:
		total = int(modded_pixels.size())

	var my_id := int(Network.STEAM_ID)

	var i := 0
	while i < total:
		var end := min(i + MAX_PIXELS_PER_PACKET, total)

		var vanilla_chunk := []
		var modded_chunk := []
		for j in range(i, end):
			vanilla_chunk.append(vanilla_pixels[j])
			modded_chunk.append(modded_pixels[j])

		for sid_any in recipients:
			var sid := int(sid_any)
			if sid == my_id:
				continue

			var is_mod := false
			if (sid in Mommy.mod_user_id_array) or (sid == Network.KNOWN_GAME_MASTER):
				is_mod = true

			var payload := vanilla_chunk
			if is_mod:
				payload = modded_chunk

			Network._send_P2P_Packet(
				{"type": "chalk_packet", "data": payload, "canvas_id": canvas_id},
				str(sid),
				2,
				Network.CHANNELS.CHALK
			)

		i = end

# Sends a full exported pixel array in MAX_PIXELS_PER_PACKET chunks.
func _send_chalk_pixel_data_chunked(pixel_data: Array, canvas_id: int, recipient_id: int) -> void:
	recipient_id = int(recipient_id)
	canvas_id = int(canvas_id)

	var total := int(pixel_data.size())
	if total <= 0:
		return

	var i := 0
	while i < total:
		var end := min(i + MAX_PIXELS_PER_PACKET, total)
		var chunk := []
		for j in range(i, end):
			chunk.append(pixel_data[j])

		Network._send_P2P_Packet(
			{"type": "chalk_packet", "data": chunk, "canvas_id": canvas_id},
			str(recipient_id),
			2,
			Network.CHANNELS.CHALK
		)

		i = end

		yield(get_tree(), "idle_frame")


func update_joiner(id):
	
	for canvas_id in pixel_data_map: #make sure joiners get spawned area chalk packets
		var area_id := get_area_id(int(canvas_id))
		var targets := []
		if area_id != -1:
			targets = area_get_recipients_or_empty(area_id)  # [] means "default behavior"
			if not targets.empty():
				area_add_recipients(area_id, [id])
			

	var steam_id = int(id)
	Mommy._refresh_all_members()
	if !Network.GAME_MASTER: #still need to send vanilla
		yield(get_tree().create_timer(2.0), "timeout")
		
		if Mommy.hosted_server: #cove servers are slowly degrading chalk drawings over time for some reason. incompetent. lets try to combat this.
			for canvas_id in pixel_data_map:
				canvas_id = int(canvas_id)
				if steam_id in Mommy.mod_user_id_array:
					var pixel_data = export_pixel_data(canvas_id)
					var st = _send_chalk_pixel_data_chunked(pixel_data, canvas_id, steam_id)
					if st is GDScriptFunctionState:
						yield(st, "completed")
				else:
					var pixel_data2 = export_pixel_data_vanilla(canvas_id)
					var st2 = _send_chalk_pixel_data_chunked(pixel_data2, canvas_id, steam_id)
					if st2 is GDScriptFunctionState:
						yield(st2, "completed")
			return
		else:	#send to them because host wont be able to (because host was never a target)
			if steam_id in Mommy.mod_user_id_array:
				for canvas_id in pixel_data_map:
					var area_id := get_area_id(int(canvas_id))
					if (area_id in CanvasManager._spawned_area_ids) and !(Network.KNOWN_GAME_MASTER in Mommy.mod_user_id_array): #send cuz we sent the hoost vanilla colors LMAOOOO
						var pixel_data2 = export_pixel_data(canvas_id)
						var st3 = _send_chalk_pixel_data_chunked(pixel_data2, int(canvas_id), steam_id)
						if st3 is GDScriptFunctionState:
							yield(st3, "completed")
						continue
					var targets = area_get_recipients_or_empty(area_id)
					if targets.empty():						
						continue
					if not (int(Network.KNOWN_GAME_MASTER) in targets):
						var pixel_data2 = export_pixel_data(canvas_id)
						var st3 = _send_chalk_pixel_data_chunked(pixel_data2, int(canvas_id), steam_id)
						if st3 is GDScriptFunctionState:
							yield(st3, "completed")
			elif !(Network.KNOWN_GAME_MASTER in Mommy.mod_user_id_array): # ppl with my mod r cool and will send vanilla stuff out
				for canvas_id in pixel_data_map:
					var pixel_data2 = export_pixel_data_vanilla(canvas_id)
					var st4 = _send_chalk_pixel_data_chunked(pixel_data2, int(canvas_id), steam_id)
					if st4 is GDScriptFunctionState:
						yield(st4, "completed")
			return
	#yield(get_tree().create_timer(1.0), "timeout")
	for canvas_id in pixel_data_map: 	#send to them because host wont be able to (because host was never a target)
		canvas_id = int(canvas_id)
		if steam_id in Mommy.mod_user_id_array:
			var pixel_data = export_pixel_data(canvas_id)
			var st5 = _send_chalk_pixel_data_chunked(pixel_data, canvas_id, steam_id)
			if st5 is GDScriptFunctionState:
				yield(st5, "completed")
		else:
			var pixel_data2 = export_pixel_data_vanilla(canvas_id)
			var st6 = _send_chalk_pixel_data_chunked(pixel_data2, canvas_id, steam_id)
			if st6 is GDScriptFunctionState:
				yield(st6, "completed")


