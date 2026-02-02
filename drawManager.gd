extends Node
class_name DrawManager

onready var _PlayerData = get_node_or_null("/root/PlayerData")
onready var Mommy = get_tree().get_nodes_in_group("Mommy")[0]
onready var Management = get_tree().get_nodes_in_group("CanvasManager")[0]
onready var ChangeManager = get_tree().get_nodes_in_group("ChangeManager")[0]
onready var CanvasManager = get_tree().get_nodes_in_group("CanvasManager")[0]
var KeybindAPI
var color_picker
var player_node
var paint_node

const ColorPickerScene  = preload("res://mods/PurplePuppy-PuppyPaint/ColorPicker/TempColorPicker.tscn")
var _picker: CanvasLayer = null
var color_picking = false
var color_selected = false
var used_array = []

# --- Paint state ---
var last_grid_pos = null          # LOCAL: last canvas-local pos
var _last_area_pos = null         # SHARED(AREA): last area-space pos

# --- DEBUG / test mode ---
var _debug_local_mode := false          # F1 toggle
var _debug_layer_cycle_dir := 0
var _active_area_id := -1              # F4 combined area id (for sanity)
var _stroke_active := false
var _stroke_canvas_id := -1            # last hovered canvas id while stroking
var _stroke_area_id := -1              # SHARED stroke session area id
var _force_new_stroke := false

# --- temporary "my strokes only" hold (F6 hold) ---
var _my_only_hold := false

# --- Active area tracking (NEW) ---
var last_drawing_area := -1    
var active_drawing_area := -1  
var active_drawing_area_default = false

#Chalk Item Variables
var chalk_Name_ID_array = [
	["chalk_eraser", -1],
	["chalk_white", 0],
	["chalk_black", 1],
	["chalk_red", 2],
	["chalk_blue", 3],
	["chalk_yellow", 4],
	["chalk_special", 5],
	["chalk_green", 6]
]

var color_map := {
	0: Color8(255, 238, 218, 255),
	1: Color8(5, 11, 21, 255),
	2: Color8(172, 0, 41, 255),
	3: Color8(0, 133, 131, 255),
	4: Color8(230, 157, 0, 255),
	6: Color8(125, 162, 36, 255),
   -1: Color8(0, 0, 0, 0)
}
var _stroke_area_lock_id := -1   # area id the current stroke belongs to (locked at stroke begin)

var holding_chalk = false
var chalk_item_name = null
var chalk_color = null
var chalk_color_override = null
var old_chalk_color_override = null
var chalk_dither_pattern = "default"
var chalk_dither_low_frequency = false

#event info
var shift_state = false
var m1_state = false
var alt_state = false
var control_state = false
var rmb_state = false

# ---- canvas mouse feed (from DrawManager) ----
export(bool) var flip_canvas_x := false
export(bool) var flip_canvas_y := false
export(int) var canvas_event_timeout_ms := 120

export(float) var canvas_px_offset_x := 0
export(float) var canvas_px_offset_y := 0
export(int, "floor", "round", "ceil") var canvas_px_quantize := 1
export(int) var post_capture_release_lockout_ms := 150

var DrawManager = null
var _hover_canvas_id := -1
var _hover_px := Vector2(-1, -1)
var _hover_blocked := false
var _hover_m1 := false
var _last_canvas_event_ms := 0

var _was_mouse_captured := false
var _lockout_until_ms := 0
var _f6_area_id := -1


# =========================
# READY / INIT
# =========================

func _ready():
	Mommy.connect("_cycle_pattern", self, "_cycle_pattern")
	Mommy.connect("_color_pick", self, "show_color_picker")
	Mommy.connect("_color_pick_up", self, "hide_color_picker")

	_picker = ColorPickerScene.instance()
	add_child(_picker)

	color_picker = _picker.get_node("PanelContainer/VBoxContainer/Control/ColorPicker")
	color_picker.connect("color_updated", self, "_on_picker_color_updated")

	add_to_group("Daddy")

	while get_tree().get_nodes_in_group("CastManager").size() == 0:
		yield(get_tree(), "idle_frame")
	DrawManager = get_tree().get_nodes_in_group("CastManager")[0]
	DrawManager.connect("canvas_mouse", self, "_on_canvas_mouse")

	while not get_tree().current_scene.get_node_or_null("Viewport/main/entities/player"):
		yield(get_tree(), "idle_frame")

	player_node = get_tree().current_scene.get_node_or_null("Viewport/main/entities/player")
	paint_node = player_node.get_node("paint_node")

	while ChangeManager == null:
		yield(get_tree(), "idle_frame")
		ChangeManager = get_tree().get_nodes_in_group("ChangeManager")[0]
	while CanvasManager == null:
		yield(get_tree(), "idle_frame")
		CanvasManager = get_tree().get_nodes_in_group("CanvasManager")[0]		
	if CanvasManager and !CanvasManager.is_connected("request_send_packet", self, "_on_canvas_manager_request_send_packet"):
			CanvasManager.connect("request_send_packet", self, "_on_canvas_manager_request_send_packet")
	_refresh_all_members()
	
func _on_canvas_manager_request_send_packet(packet, recipients, channel) -> void:
	var net = get_node_or_null("/root/Network")
	if net and net.has_method("_send_P2P_Packet"):
		net._send_P2P_Packet(packet, recipients, channel)
		_dbg_notify("CanvasManager -> sent packet type=" + str(packet.get("type","?")) +
			" to=" + str(recipients) + " ch=" + str(channel), 0)
	else:
		_dbg_notify("No /root/Network._send_P2P_Packet available to send packets", 1)

func _update_last_area_from_canvas(canvas_id: int, blocked: bool) -> void:
	if canvas_id == -1:
		return
	if ChangeManager == null or !ChangeManager.has_method("get_area_id"):
		return

	var a := int(ChangeManager.get_area_id(canvas_id))
	last_drawing_area = a
	active_drawing_area = a

	# always update hover context (even if blocked)
	if ChangeManager.has_method("set_hover_context"):
		ChangeManager.set_hover_context(canvas_id, a)

	active_drawing_area_default = _compute_active_default(a, canvas_id)



	
func _compute_active_default(area_id: int, canvas_id_hint := -1) -> bool:
	# Prefer CanvasManager truth if available.
	if CanvasManager != null and CanvasManager.has_method("is_custom_area"):
		return !bool(CanvasManager.is_custom_area(area_id))

	if canvas_id_hint != -1:
		return (canvas_id_hint == 0 or canvas_id_hint == 1 or canvas_id_hint == 2 or canvas_id_hint == 3)

	return true

# =========================
# SMALL HELPERS
# =========================

func _dbg_notify(msg: String, level := 0) -> void:
	if _PlayerData:
		_PlayerData._send_notification(msg, level)

func _cm_call(method_name: String, args: Array = []) -> bool:
	if ChangeManager == null:
		_dbg_notify("ChangeManager missing for call: " + method_name, 1)
		return false
	if !ChangeManager.has_method(method_name):
		_dbg_notify("ChangeManager missing method: " + method_name, 1)
		return false
	ChangeManager.callv(method_name, args)
	return true

func _cm_call_first(methods: Array, args: Array) -> bool:
	for m in methods:
		if ChangeManager != null and ChangeManager.has_method(m):
			ChangeManager.callv(m, args)
			return true
	return false

func _cur_area_id() -> int:
	if ChangeManager == null or !ChangeManager.has_method("get_area_id"):
		return 0

	# If we're in a stroke, prefer the stroke's bound area (shared-area strokes)
	if _stroke_active:
		if _stroke_area_id != -1:
			return int(_stroke_area_id)
		# fallback: derive from the stroke canvas if needed
		if _stroke_canvas_id != -1:
			return int(ChangeManager.get_area_id(int(_stroke_canvas_id)))

	# Otherwise, use last hovered drawing area (sticky)
	if last_drawing_area != -1:
		return int(last_drawing_area)

	# Final fallback: current hover canvas (non-sticky)
	if _hover_canvas_id != -1:
		return int(ChangeManager.get_area_id(int(_hover_canvas_id)))

	return 0


func _dbg_get_id_for_actions() -> int:
	# All undo/redo and area operations should use the AREA id.
	# ChangeManager can resolve canvas->area too, but area is always correct.
	return _cur_area_id()


func _dbg_dump_area(area_id: int) -> void:
	if ChangeManager == null:
		return

	var lv := false
	var ls := true
	if ChangeManager.get("local_view_enabled") != null:
		lv = bool(ChangeManager.local_view_enabled.get(area_id, false))
	if ChangeManager.get("local_show_shared") != null:
		ls = bool(ChangeManager.local_show_shared.get(area_id, true))

	var layers_n := -1
	if ChangeManager.get("local_layers") != null:
		var layers: Array = ChangeManager.local_layers.get(area_id, [])
		layers_n = layers.size()

	var su := 0
	var sr := 0
	var lu := 0
	var lr := 0
	if ChangeManager.get("shared_undo_area") != null:
		su = (ChangeManager.shared_undo_area.get(area_id, []) as Array).size()
	if ChangeManager.get("shared_redo_area") != null:
		sr = (ChangeManager.shared_redo_area.get(area_id, []) as Array).size()
	if ChangeManager.get("local_undo") != null:
		lu = (ChangeManager.local_undo.get(area_id, []) as Array).size()
	if ChangeManager.get("local_redo") != null:
		lr = (ChangeManager.local_redo.get(area_id, []) as Array).size()

	_dbg_notify("AREA " + str(area_id) +
		" | local_view=" + str(lv) +
		" show_shared=" + str(ls) +
		" layers=" + str(layers_n) +
		" | shared U/R=" + str(su) + "/" + str(sr) +
		" local U/R=" + str(lu) + "/" + str(lr), 0)


# =========================
# CHALK STATE (IMPORTANT)
# =========================

func _update_chalk_state() -> void:
	if !is_instance_valid(player_node):
		holding_chalk = false
		chalk_item_name = null
		chalk_color = null
		return

	var held = player_node.get("held_item")
	var held_id = null
	if typeof(held) == TYPE_DICTIONARY and held.has("id"):
		held_id = held["id"]

	var match_found := false
	var matched_name = null
	var matched_color_id = null

	for pair in chalk_Name_ID_array:
		if held_id == pair[0]:
			match_found = true
			matched_name = pair[0]
			matched_color_id = pair[1]
			break

	if match_found:
		if !holding_chalk or chalk_item_name != matched_name:
			chalk_dither_pattern = "default"
			chalk_dither_low_frequency = false
			chalk_color_override = null
			old_chalk_color_override = null

			if color_picker:
				color_picker.set_selected_color(get_chalk_color_by_name(matched_name))
				old_chalk_color_override = get_chalk_color_by_name(matched_name)

			if color_picking:
				hide_color_picker()

		holding_chalk = true
		chalk_item_name = matched_name
		chalk_color = matched_color_id
	else:
		if holding_chalk:
			holding_chalk = false
			chalk_item_name = null
			chalk_color = null
			last_grid_pos = null
			_last_area_pos = null

			chalk_dither_pattern = "default"
			chalk_dither_low_frequency = false
			chalk_color_override = null
			old_chalk_color_override = null

			if color_picking:
				hide_color_picker()


# =========================
# MEMBER PING (unchanged)
# =========================

func _refresh_all_members() -> void:
	yield(get_tree().create_timer(3.0), "timeout")
	var cnt = Steam.getNumLobbyMembers(Mommy.lobby_id)
	var owners := []
	for i in range(cnt):
		var m = Steam.getLobbyMemberByIndex(Mommy.lobby_id, i)
		var v = Steam.getLobbyMemberData(Mommy.lobby_id, m, Mommy.MOD_KEY)
		if m == Steam.getSteamID():
			continue
		if v == Mommy.MOD_VAL:
			owners.append(Steam.getFriendPersonaName(m))

	yield(get_tree().create_timer(3.0), "timeout")
	if owners.size() > 0:
		var msg := ""
		for i in range(owners.size()):
			if i > 0:
				msg += ", "
			msg += owners[i]
		msg += " using EASEL :3"
		if _PlayerData:
			_PlayerData._send_notification(msg, 1)

	# Alt drives picker visibility (also handled in _input)
	if alt_state and holding_chalk:
		if not _picker or not _picker.get_node("PanelContainer").visible:
			show_color_picker()
	else:
		hide_color_picker()


# =========================
# COLOR PICKER
# =========================

func show_color_picker() -> void:
	if _picker && holding_chalk && chalk_color != 5 && chalk_color != -1:
		color_picking = true
		var panel = _picker.get_node("PanelContainer")
		_picker.show()
		panel.show()

func hide_color_picker() -> void:
	color_picking = false
	color_selected = false
	used_array.clear()
	if _picker:
		var panel = _picker.get_node("PanelContainer")
		panel.hide()

func _on_picker_color_updated(color: Color) -> void:
	chalk_color_override = color
	color_selected = true


# =========================
# INPUT (TEST KEYS)
# =========================
func _input(event):
	if !CanvasManager.lp:
		CanvasManager.update_dynamic_nodes()
		return
	if CanvasManager.lp.busy:
		return
	if event is InputEventKey:
		if event.pressed and !event.echo:
			# --- modifier tracking ---
			if event.scancode == KEY_SHIFT:
				shift_state = true
			elif event.scancode == KEY_CONTROL:
				control_state = true
			elif event.scancode == KEY_ALT:
				alt_state = true
				if holding_chalk and !color_picking:
					show_color_picker()

			var ctrl = event.control or control_state
			var shft = event.shift or shift_state
			var alt  = event.alt or alt_state

			var area_id := _cur_area_id()
			var id_for_actions := _dbg_get_id_for_actions()

			if event.scancode == KEY_M:
				# must be hovering a canvas pixel and not blocked
				if _hover_canvas_id == -1 or _hover_blocked:
					return
				if player_node and player_node.busy:
					return
				if !holding_chalk:
					return

				# If a brush stroke is active, commit it before the fill so we don't mix previews
				if _stroke_active:
					ChangeManager.stroke_commit_shared(_stroke_canvas_id)
					_stroke_active = false
					_stroke_canvas_id = -1
					last_grid_pos = null

				# Compute the "selected color" exactly like your brush
				var fill_v
				if chalk_color == 5:
					fill_v = 5
				elif chalk_color_override != null:
					fill_v = chalk_color_override
				else:
					fill_v = color_map.get(chalk_color, Color8(0, 0, 0, 0))

				# Convert hover canvas pixel -> area-space pixel so fill can cross combined canvases
				var area_pos = ChangeManager.canvas_to_area_pos(_hover_canvas_id, _hover_px)

				# Auto chooses local if overlay is ON, else shared
				ChangeManager.bucket_fill_auto_area(_hover_canvas_id, area_pos, fill_v)

				# prevent continuity bridging
				last_grid_pos = null
				return

			# =========================
			# CanvasManager spawn tests
			# =========================

			# F8: Spawn single at mouse
			if event.scancode == KEY_H:
				if CanvasManager:
					var r = CanvasManager.spawn_single_at_mouse()
					if r is GDScriptFunctionState:
						r = yield(r, "completed")

					if typeof(r) == TYPE_DICTIONARY and r.size() > 0:
						_dbg_notify("Spawn SINGLE -> canvas_id=" + str(r.get("canvas_id", -1)) +
							" area_id=" + str(r.get("area_id", -1)) +
							" center=" + str(r.get("center", Vector3.ZERO)), 0)
					else:
						_dbg_notify("Spawn SINGLE failed (see earlier notify)", 1)
				else:
					_dbg_notify("CanvasManager missing", 1)
				return

			# F9: Spawn DOUBLE HORIZONTAL at mouse
			if event.scancode == KEY_J:
				if CanvasManager:
					var r2 = CanvasManager.spawn_double_horizontal_at_mouse()
					if r2 is GDScriptFunctionState:
						r2 = yield(r2, "completed")

					if typeof(r2) == TYPE_DICTIONARY and r2.size() > 0:
						_dbg_notify("Spawn DOUBLE(H) -> cids=" + str(r2.get("canvas_ids", [])) +
							" area_id=" + str(r2.get("area_id", -1)) +
							" center=" + str(r2.get("center", Vector3.ZERO)), 0)
					else:
						_dbg_notify("Spawn DOUBLE(H) failed (see earlier notify)", 1)
				else:
					_dbg_notify("CanvasManager missing", 1)
				return

			# F10: Spawn DOUBLE VERTICAL at mouse
			if event.scancode == KEY_K:
				if CanvasManager:
					var r3 = CanvasManager.spawn_double_vertical_at_mouse()
					if r3 is GDScriptFunctionState:
						r3 = yield(r3, "completed")

					if typeof(r3) == TYPE_DICTIONARY and r3.size() > 0:
						_dbg_notify("Spawn DOUBLE(V) -> cids=" + str(r3.get("canvas_ids", [])) +
							" area_id=" + str(r3.get("area_id", -1)) +
							" center=" + str(r3.get("center", Vector3.ZERO)), 0)
					else:
						_dbg_notify("Spawn DOUBLE(V) failed (see earlier notify)", 1)
				else:
					_dbg_notify("CanvasManager missing", 1)
				return

			# F11: Clear ALL spawned
			if event.scancode == KEY_L:
				if CanvasManager:
					var n = CanvasManager.clear_all_spawned()
					if n is GDScriptFunctionState:
						n = yield(n, "completed")
					_dbg_notify("Cleared spawned canvases: " + str(n), 0)
				else:
					_dbg_notify("CanvasManager missing", 1)
				return

			# (Optional) F12: dump status
			if event.scancode == KEY_F12:
				if CanvasManager:
					var s = CanvasManager.debug_spawn_status()
					_dbg_notify("CanvasManager status: " + str(s), 0)
				return


			# UNDO/REDO
			if ctrl and event.scancode == KEY_Z:
				id_for_actions = _dbg_get_id_for_actions() # <- uses last hovered area

				if _debug_local_mode:
					if shft:
						_cm_call("redo_local", [id_for_actions])
						_dbg_notify("Local REDO area=" + str(id_for_actions), 0)
					else:
						_cm_call("undo_local", [id_for_actions])
						_dbg_notify("Local UNDO area=" + str(id_for_actions), 0)
				else:
					if shft:
						_cm_call("redo_shared", [id_for_actions])
						_dbg_notify("Shared REDO area=" + str(id_for_actions), 0)
					else:
						_cm_call("undo_shared", [id_for_actions])
						_dbg_notify("Shared UNDO area=" + str(id_for_actions), 0)
				return



			# Layer ops (unchanged)
			if event.scancode == KEY_EQUAL:
				var new_id := -1
				if ChangeManager:
					new_id = int(ChangeManager.local_layer_create(area_id, "Layer"))
				if new_id != -1:
					_cm_call("local_layer_set_active", [area_id, new_id])
				_dbg_notify("Create local layer -> id=" + str(new_id) + " (area_id=" + str(area_id) + ")", 0)
				return

			if event.scancode == KEY_MINUS:
				var active_id := -1
				if ChangeManager and ChangeManager.get("local_active_layer") != null:
					active_id = int(ChangeManager.local_active_layer.get(area_id, -1))
				_cm_call("local_layer_delete", [area_id, active_id])
				_dbg_notify("Delete active local layer id=" + str(active_id) + " (area_id=" + str(area_id) + ")", 0)
				return

			if event.scancode == KEY_BRACKETLEFT or event.scancode == KEY_BRACKETRIGHT:
				_debug_layer_cycle_dir = -1 if event.scancode == KEY_BRACKETLEFT else 1

				var layers: Array = []
				if ChangeManager and ChangeManager.get("local_layers") != null:
					layers = ChangeManager.local_layers.get(area_id, [])

				if layers.empty():
					_dbg_notify("No local layers to cycle (area_id=" + str(area_id) + ")", 0)
					_debug_layer_cycle_dir = 0
					return

				var cur := -1
				if ChangeManager and ChangeManager.get("local_active_layer") != null:
					cur = int(ChangeManager.local_active_layer.get(area_id, -1))
				if cur == -1:
					cur = int(layers[-1].get("id", -1))

				var idx := 0
				for i in range(layers.size()):
					if int(layers[i].get("id", -1)) == cur:
						idx = i
						break
				idx = (idx + _debug_layer_cycle_dir + layers.size()) % layers.size()

				var next_id := int(layers[idx].get("id", -1))
				_cm_call("local_layer_set_active", [area_id, next_id])

				_dbg_notify("Active local layer -> id=" + str(next_id) + " name=" + str(layers[idx].get("name","Layer")), 0)
				_debug_layer_cycle_dir = 0
				return

			if event.scancode == KEY_V:
				var layers2: Array = []
				var active_id2 := -1
				if ChangeManager and ChangeManager.get("local_layers") != null:
					layers2 = ChangeManager.local_layers.get(area_id, [])
				if ChangeManager and ChangeManager.get("local_active_layer") != null:
					active_id2 = int(ChangeManager.local_active_layer.get(area_id, -1))

				for L in layers2:
					if int(L.get("id",-1)) == active_id2:
						var curv := bool(L.get("visible", true))
						_cm_call("local_layer_set_visible", [area_id, active_id2, !curv])
						_dbg_notify("Layer vis id=" + str(active_id2) + " -> " + ("ON" if !curv else "OFF"), 0)
						return

			# ESC cancel
			if event.scancode == KEY_ESCAPE:
				if _stroke_active:
					if _debug_local_mode:
						_cm_call("stroke_cancel_local_area", [_stroke_area_id])
						_dbg_notify("Stroke CANCEL (LOCAL AREA) area_id=" + str(_stroke_area_id), 0)
					else:
						_cm_call_first(["stroke_cancel_shared_area", "stroke_cancel_shared"], [_stroke_area_id])
						_dbg_notify("Stroke CANCEL (SHARED AREA) area_id=" + str(_stroke_area_id), 0)

					_stroke_active = false
					_stroke_canvas_id = -1
					_stroke_area_id = -1
					last_grid_pos = null
					_last_area_pos = null
				else:
					_dbg_notify("No active stroke to cancel", 0)
				return

		elif !event.pressed:
			if event.scancode == KEY_SHIFT:
				shift_state = false
			elif event.scancode == KEY_CONTROL:
				control_state = false
			elif event.scancode == KEY_ALT:
				alt_state = false
				if color_picking:
					hide_color_picker()

			# F6 release
			if event.scancode == KEY_F6:
				_my_only_hold = false
				if _f6_area_id != -1:
					_cm_call_first(["my_strokes_solo_end"], [_f6_area_id])
				else:
					_cm_call_first(["my_strokes_solo_end"], [_cur_area_id()])
				_f6_area_id = -1
				_dbg_notify("F6 release: restored view", 0)

	elif event is InputEventMouseButton:
		if event.button_index == BUTTON_LEFT:
			m1_state = event.pressed
			if !event.pressed:
				last_grid_pos = null
				_last_area_pos = null

		if event.button_index == BUTTON_RIGHT:
			rmb_state = event.pressed

			last_grid_pos = null
			_last_area_pos = null
			_hover_canvas_id = -1
			_last_canvas_event_ms = 0

			if !rmb_state:
				_lockout_until_ms = OS.get_ticks_msec() + post_capture_release_lockout_ms
				if m1_state:
					_force_new_stroke = true





# =========================
# PATTERN CYCLE (unchanged)
# =========================

func _cycle_pattern():
	if !(player_node and player_node.busy) && alt_state:
		_refresh_all_members()
		return

	if (player_node and player_node.busy) or !holding_chalk:
		return

	match chalk_dither_pattern:
		"default":
			chalk_dither_pattern = "grid"
		"grid":
			chalk_dither_pattern = "checkerboard"
		"checkerboard":
			chalk_dither_pattern = "default"
		_:
			chalk_dither_pattern = "default"

	chalk_dither_low_frequency = false
	_communicate_pattern_change()


func _communicate_pattern_change(reset_override = false):
	var sparce_check = ""
	if chalk_dither_low_frequency:
		sparce_check = "sparce "
	if reset_override:
		if (chalk_color_override != null) && !(old_chalk_color_override == chalk_color_override):
			if chalk_dither_pattern == "default":
				if _PlayerData:
					_PlayerData._send_notification("RGB color reset!", 0)
			else:
				if _PlayerData:
					_PlayerData._send_notification("Using " + chalk_dither_pattern + ", RGB color reset!", 0)
		elif not chalk_dither_pattern == "default":
			if _PlayerData:
				_PlayerData._send_notification("Using " + sparce_check + chalk_dither_pattern + " pattern!", 0)
		chalk_color_override = null
		old_chalk_color_override = null
	else:
		if _PlayerData:
			_PlayerData._send_notification("Using " + sparce_check + chalk_dither_pattern + " pattern!", 0)


func get_chalk_color_by_name(name: String) -> Color:
	for pair in chalk_Name_ID_array:
		if pair[0] == name:
			var id = pair[1]
			return color_map.get(id, Color8(0, 0, 0, 0))
	return Color8(0, 0, 0, 255)


# =========================
# DRAW MANAGER SIGNAL
# =========================

func _on_canvas_mouse(canvas_id, pixel_xy, m1_down, m2_down, blocked) -> void:
	_last_canvas_event_ms = OS.get_ticks_msec()
	_hover_canvas_id = int(canvas_id)
	_hover_px = _fix_canvas_px(pixel_xy)
	_hover_m1 = bool(m1_down)

	var b := bool(blocked)

	# Circle bounds should behave like blocked (ends stroke / prevents drawing)
	if !b and ChangeManager != null and ChangeManager.has_method("canvas_pos_in_circle"):
		if !ChangeManager.canvas_pos_in_circle(_hover_canvas_id, _hover_px):
			b = true

	_hover_blocked = b

	_update_last_area_from_canvas(_hover_canvas_id, _hover_blocked)



func _hover_in_drawable_region() -> bool:
	if _hover_canvas_id == -1:
		return false
	if _hover_blocked:
		return false
	if ChangeManager != null and ChangeManager.has_method("canvas_pos_in_circle"):
		return bool(ChangeManager.canvas_pos_in_circle(_hover_canvas_id, _hover_px))
	return true


func _fix_canvas_px(p: Vector2) -> Vector2:
	var xf := float(p.x) + canvas_px_offset_x
	var yf := float(p.y) + canvas_px_offset_y

	var x := 0
	var y := 0
	match canvas_px_quantize:
		0:
			x = int(floor(xf))
			y = int(floor(yf))
		2:
			x = int(ceil(xf))
			y = int(ceil(yf))
		_:
			x = int(round(xf))
			y = int(round(yf))

	x = clamp(x, 0, 199)
	y = clamp(y, 0, 199)

	if flip_canvas_x:
		x = 199 - x
	if flip_canvas_y:
		y = 199 - y

	return Vector2(x, y)


# =========================
# MAIN LOOP
# =========================

func _process(delta):
	if !is_instance_valid(player_node):
		Mommy.remove_children()
		set_process(false)
		queue_free()
		return

	var now := OS.get_ticks_msec()

	# capture guard
	var captured := (Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)
	if captured:
		_was_mouse_captured = true
		last_grid_pos = null
		_last_area_pos = null
		return
	if _was_mouse_captured:
		_was_mouse_captured = false
		last_grid_pos = null
		_last_area_pos = null
		_hover_canvas_id = -1
		_last_canvas_event_ms = 0
		_lockout_until_ms = max(_lockout_until_ms, now + post_capture_release_lockout_ms)

	if now < _lockout_until_ms:
		last_grid_pos = null
		_last_area_pos = null
		return

	# REQUIRED
	_update_chalk_state()

	# Stop if busy
	if (player_node and player_node.busy):
		return

	# RMB hard guard
	if rmb_state:
		last_grid_pos = null
		_last_area_pos = null
		# If you're holding a stroke and RMB takes over / blocks, end it.
		if _stroke_active:
			_end_active_stroke(true)
		return

	# picker mode
	if color_picking:
		_pick_process()
		return

	# stale hover timeout (raycast feed stopped)
	if now - _last_canvas_event_ms > canvas_event_timeout_ms:
		_hover_canvas_id = -1
		_hover_blocked = false
		_hover_m1 = false

	# Forced reset (your existing behavior)
	if _force_new_stroke:
		if _stroke_active:
			_end_active_stroke(true)
			_dbg_notify("Stroke COMMIT forced-reset", 0)
		_force_new_stroke = false

	# If stroke active but we lost chalk or released LMB, commit it
	if _stroke_active and (!holding_chalk or !m1_state):
		_end_active_stroke(true)
		return

	# ------------------------------------------------------------
	# NEW: END STROKE when leaving the drawing area OR switching areas
	# ------------------------------------------------------------
	var hover_ok := (_hover_canvas_id != -1 and !_hover_blocked)

	var hover_area := _get_area_id_for_canvas(_hover_canvas_id) if hover_ok else -1

	if _stroke_active:
		# 1) If raycast no longer intersects (or blocked) -> end stroke
		if !hover_ok:
			_end_active_stroke(true)
		# 2) If raycast hits a different drawing area -> end stroke
		elif _stroke_area_lock_id != -1 and hover_area != _stroke_area_lock_id:
			_end_active_stroke(true)

	# Re-evaluate after possibly ending stroke
	hover_ok = (_hover_canvas_id != -1 and !_hover_blocked)
	hover_area = _get_area_id_for_canvas(_hover_canvas_id) if hover_ok else -1

	# Start/continue strokes
	if holding_chalk:
		var painting_now = (m1_state and hover_ok and !rmb_state and !color_picking)

		# Start stroke (this will happen on re-entry while still holding LMB)
		if !_stroke_active and painting_now:
			_stroke_active = true
			_stroke_canvas_id = _hover_canvas_id
			_stroke_area_lock_id = hover_area
			last_grid_pos = null
			_last_area_pos = null

			if _debug_local_mode:
				_stroke_area_id = -1
				_cm_call("stroke_begin_local", [_stroke_canvas_id])
				_dbg_notify("Stroke BEGIN (LOCAL) cid=" + str(_stroke_canvas_id) + " area=" + str(_stroke_area_lock_id), 0)
			else:
				_stroke_area_id = hover_area
				_cm_call_first(["stroke_begin_shared_area", "stroke_begin_shared"], [_stroke_area_id])
				_dbg_notify("Stroke BEGIN (SHARED AREA) area_id=" + str(_stroke_area_id) + " start_cid=" + str(_stroke_canvas_id), 0)
				
		# If we are stroking and we leave the drawable region (circle bound counts as blocked),
		# end the stroke immediately so we don't draw a chord on re-entry.
		if _stroke_active:
			if _debug_local_mode:
				# LOCAL: canvas changes should segment strokes (your existing behavior)
				if _hover_canvas_id != _stroke_canvas_id or _hover_blocked:
					_end_active_stroke(true)
					_force_new_stroke = true
					return
			else:
				# SHARED(AREA): DO NOT end strokes just because canvas_id changes.
				# Only end if we truly left the drawable region (blocked) or lost hover.
				if _hover_canvas_id == -1 or _hover_blocked:
					_end_active_stroke(true)
					_force_new_stroke = true
					return

				# optional: keep this updated for debug/logging
				_stroke_canvas_id = _hover_canvas_id

		# While stroke active
		if _stroke_active:
			# LOCAL: segmented by canvas switching (ONLY within same area; area switching is handled above)
			if _debug_local_mode:
				if hover_ok and _hover_canvas_id != _stroke_canvas_id:
					_cm_call("stroke_commit_local", [_stroke_canvas_id])
					_dbg_notify("Stroke COMMIT (LOCAL) segment end cid=" + str(_stroke_canvas_id), 0)

					_stroke_canvas_id = _hover_canvas_id
					_cm_call("stroke_begin_local", [_stroke_canvas_id])
					_dbg_notify("Stroke BEGIN (LOCAL) segment start cid=" + str(_stroke_canvas_id), 0)

					last_grid_pos = null
					_last_area_pos = null

			# SHARED(AREA): paint while hovering within the locked area
			if hover_ok and _hover_m1:
				_paint_process_canvas(_hover_px, true)




# =========================
# PICK MODE
# =========================
func _pick_process():
	if color_picker.cursor_over():
		return
	if _hover_canvas_id == -1 or _hover_blocked:
		return
	if !_hover_m1:
		return

	var pos := Vector2(int(_hover_px.x), int(_hover_px.y))

	var sample_color = null
	var is_rgb := false

	if ChangeManager != null and ChangeManager.has_method("get_visible_sample"):
		var s = ChangeManager.get_visible_sample(_hover_canvas_id, pos)
		if typeof(s) == TYPE_DICTIONARY and bool(s.get("ok", false)):
			sample_color = s.get("color", null)
			is_rgb = bool(s.get("is_rgb", false))
	else:
		# fallback (shared-only)
		var c = ChangeManager.get_rgba_at(pos, _hover_canvas_id)
		if c != false:
			sample_color = c

	if sample_color == null:
		return
	if typeof(sample_color) == TYPE_COLOR and sample_color.a == 0:
		return

	# If you click a rainbow pixel, you probably want the *current tick color*.
	# (This makes it a normal override color you can paint with.)
	if is_rgb and ChangeManager != null:
		# either use the returned rgb_color or just sample_color (they should match)
		# sample_color = s.get("rgb_color", sample_color)
		pass

	chalk_color_override = sample_color
	color_selected = true
	color_picker.set_selected_color(sample_color)



# =========================
# PAINT (LOCAL vs SHARED AREA)
# =========================

func _paint_process_canvas(new_grid_pos: Vector2, m1_down: bool):
	if !m1_down:
		last_grid_pos = null
		_last_area_pos = null
		return

	if !_stroke_active:
		return

	var size = 2
	if shift_state:
		size = 4
	elif control_state:
		size = 1

	var final_color
	if chalk_color == 5:
		final_color = 5
	elif chalk_color_override != null:
		final_color = chalk_color_override
	else:
		final_color = color_map.get(chalk_color, Color8(0, 0, 0, 0))

	# =========================
	# LOCAL MODE (canvas-local pixels)
	# =========================
	if _debug_local_mode:
		if _stroke_canvas_id == -1:
			return

		var x := int(new_grid_pos.x)
		var z := int(new_grid_pos.y)
		var data := []

		if last_grid_pos:
			var dist = last_grid_pos.distance_to(new_grid_pos)
			var steps = 1 + int(floor(dist / size))
			for s in range(steps):
				var dir = (last_grid_pos - new_grid_pos).normalized()
				var interp = new_grid_pos + dir * (s * size)
				var ix = int(interp.x)
				var iz = int(interp.y)
				for dx in range(size):
					for dz in range(size):
						data.append([ix + dx, iz + dz, final_color])
		else:
			for dx in range(size):
				for dz in range(size):
					data.append([x + dx, z + dz, final_color])

		if chalk_dither_pattern == "grid":
			data = _apply_grid_pattern(data)
		elif chalk_dither_pattern == "checkerboard":
			data = _apply_checkerboard_pattern(data)

		var final := []
		for entry in data:
			var pos = Vector2(entry[0], entry[1])
			var color = entry[2]
			final.append([pos, color])

		_cm_call("stroke_add_local", [final, _stroke_canvas_id])
		last_grid_pos = new_grid_pos
		_last_area_pos = null
		return

	# =========================
	# SHARED MODE (AREA-space pixels)
	# One stroke can cross multiple canvases seamlessly.
	# =========================
	if _stroke_area_id == -1:
		return
	if _hover_canvas_id == -1:
		return
	if ChangeManager == null or !ChangeManager.has_method("canvas_to_area_pos"):
		return

	var area_pos: Vector2 = ChangeManager.canvas_to_area_pos(_hover_canvas_id, Vector2(int(new_grid_pos.x), int(new_grid_pos.y)))
	var data_area := []

	if _last_area_pos != null:
		var dist_a = _last_area_pos.distance_to(area_pos)
		var steps_a = 1 + int(floor(dist_a / size))
		for s in range(steps_a):
			var dir_a = (_last_area_pos - area_pos).normalized()
			var interp_a = area_pos + dir_a * (s * size)
			var ix_a = int(round(interp_a.x))
			var iz_a = int(round(interp_a.y))
			for dx in range(size):
				for dz in range(size):
					data_area.append([Vector2(ix_a + dx, iz_a + dz), final_color])
	else:
		var ix0 = int(round(area_pos.x))
		var iz0 = int(round(area_pos.y))
		for dx in range(size):
			for dz in range(size):
				data_area.append([Vector2(ix0 + dx, iz0 + dz), final_color])

	# Apply dithers in AREA-space
	if chalk_dither_pattern == "grid":
		data_area = _apply_grid_pattern_area(data_area)
	elif chalk_dither_pattern == "checkerboard":
		data_area = _apply_checkerboard_pattern_area(data_area)

	_cm_call_first(["stroke_add_shared_area"], [data_area, _stroke_area_id])

	_last_area_pos = area_pos
	last_grid_pos = null


func _apply_checkerboard_pattern(array):
	var result := []
	for entry in array:
		var x = entry[0]
		var z = entry[1]
		if (x + z) % 2 == 0:
			result.append(entry)
	return result

func _apply_grid_pattern(array):
	var result := []
	for entry in array:
		var x = entry[0]
		var z = entry[1]
		if x % 2 == 0 or z % 2 == 0:
			continue
		result.append(entry)
	return result

# AREA variants (entries are [Vector2(pos), value])
func _apply_checkerboard_pattern_area(array):
	var result := []
	for entry in array:
		var p: Vector2 = entry[0]
		var x = int(p.x)
		var z = int(p.y)
		if (x + z) % 2 == 0:
			result.append(entry)
	return result

func _apply_grid_pattern_area(array):
	var result := []
	for entry in array:
		var p: Vector2 = entry[0]
		var x = int(p.x)
		var z = int(p.y)
		if x % 2 == 0 or z % 2 == 0:
			continue
		result.append(entry)
	return result

func _get_area_id_for_canvas(cid: int) -> int:
	if cid == -1:
		return -1
	if ChangeManager == null or !ChangeManager.has_method("get_area_id"):
		return -1
	return int(ChangeManager.get_area_id(cid))


func _end_active_stroke(commit := true) -> void:
	if !_stroke_active:
		return

	# Commit/cancel based on mode
	if _debug_local_mode:
		if commit:
			_cm_call("stroke_commit_local", [_stroke_canvas_id])
		else:
			_cm_call("stroke_cancel_local", [_stroke_canvas_id])
	else:
		if commit:
			_cm_call_first(["stroke_commit_shared_area", "stroke_commit_shared"], [_stroke_area_id])
		else:
			_cm_call_first(["stroke_cancel_shared_area", "stroke_cancel_shared"], [_stroke_area_id])

	# Reset stroke state
	_stroke_active = false
	_stroke_canvas_id = -1
	_stroke_area_id = -1
	_stroke_area_lock_id = -1
	last_grid_pos = null
	_last_area_pos = null
