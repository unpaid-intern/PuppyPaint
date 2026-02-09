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
var last_grid_pos = null          # last canvas-local pos
var _last_area_pos = null         # SHARED(AREA): last area-space pos

# --- DEBUG / test mode ---
var _debug_local_mode := false          # F1 toggle
var _debug_layer_cycle_dir := 0
var _active_area_id := -1              
var _stroke_active := false
var _stroke_canvas_id := -1            # last hovered canvas id while stroking
var _stroke_area_id := -1              # SHARED stroke session area id
var _force_new_stroke := false

var _my_only_hold := false

# --- Active area tracking ---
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

var shift_state = false
var m1_state = false
var alt_state = false
var control_state = false
var rmb_state = false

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


func _ready():
	Mommy.connect("_bucket_paste", self, "_bucket_paste")
	Mommy.connect("_eraser_select", self, "_eraser_select")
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

func _update_last_area_from_canvas(canvas_id: int, blocked: bool) -> void:
	if canvas_id == -1:
		return
	if ChangeManager == null or !ChangeManager.has_method("get_area_id"):
		return

	var a := int(ChangeManager.get_area_id(canvas_id))
	last_drawing_area = a
	active_drawing_area = a

	if ChangeManager.has_method("set_hover_context"):
		ChangeManager.set_hover_context(canvas_id, a)

	active_drawing_area_default = _compute_active_default(a, canvas_id)


func _get_my_chat_color_html() -> String:
	var base_col := Color(1, 1, 1, 1)

	if typeof(Globals.cosmetic_data) == TYPE_DICTIONARY and typeof(PlayerData.cosmetics_equipped) == TYPE_DICTIONARY:
		var idx = PlayerData.cosmetics_equipped.get("primary_color", null)
		if idx != null and Globals.cosmetic_data.has(idx):
			var file = Globals.cosmetic_data[idx].get("file", null)
			if file != null and file.get("main_color") != null:
				base_col = file.main_color

	var final_col := base_col * Color(0.95, 0.9, 0.9, 1.0)
	return final_col.to_html()


func notify_spawn_canvas():
	if Mommy.dev_privileges:
		return

	var color_html := _get_my_chat_color_html()
	Network._send_message("%u created a drawing area!", color_html, false)

func _eraser_select():
	
#	ChangeManager.save_visible_area_to_path(active_drawing_area, "file path")
#	ChangeManager.load_area_from_path(active_drawing_area, "file path", true)
#	return
	
	var erase_col: Color = color_map.get(-1, Color8(0, 0, 0, 0))
	if chalk_color_override != erase_col:
		_PlayerData._send_notification("Eraser Selected", 0)
	chalk_color_override = erase_col
	old_chalk_color_override = erase_col
	color_selected = true

	if color_picker:
		color_picker.set_selected_color(erase_col)

	
func _bucket_paste():
	
	if control_state or Input.is_key_pressed(KEY_CONTROL):
		return
		
	if _hover_canvas_id == -1 or _hover_blocked:
		return
	if player_node and player_node.busy:
		return
	if !holding_chalk:
		return

	if _stroke_active:
		ChangeManager.stroke_commit_shared(_stroke_canvas_id)
		_stroke_active = false
		_stroke_canvas_id = -1
		last_grid_pos = null

	var fill_v
	if chalk_color == 5:
		fill_v = 5
	elif chalk_color_override != null:
		fill_v = chalk_color_override
	else:
		fill_v = color_map.get(chalk_color, Color8(0, 0, 0, 0))

	var area_pos = ChangeManager.canvas_to_area_pos(_hover_canvas_id, _hover_px)

	ChangeManager.bucket_fill_auto_area(_hover_canvas_id, area_pos, fill_v)
	# prevent continuity bridging
	last_grid_pos = null
	return

func _compute_active_default(area_id: int, canvas_id_hint := -1) -> bool:
	if CanvasManager != null and CanvasManager.has_method("is_custom_area"):
		return !bool(CanvasManager.is_custom_area(area_id))

	if canvas_id_hint != -1:
		return (canvas_id_hint == 0 or canvas_id_hint == 1 or canvas_id_hint == 2 or canvas_id_hint == 3)

	return true

func _notify(msg: String, level := 0) -> void:
	if _PlayerData:
		_PlayerData._send_notification(msg, level)

func _cm_call(method_name: String, args: Array = []) -> bool:
	if ChangeManager == null:
		return false
	if !ChangeManager.has_method(method_name):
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

	if _stroke_active:
		if _stroke_area_id != -1:
			return int(_stroke_area_id)
		if _stroke_canvas_id != -1:
			return int(ChangeManager.get_area_id(int(_stroke_canvas_id)))

	if last_drawing_area != -1:
		return int(last_drawing_area)

	if _hover_canvas_id != -1:
		return int(ChangeManager.get_area_id(int(_hover_canvas_id)))

	return 0


func _dbg_get_id_for_actions() -> int:
	return _cur_area_id()


func _max_slots() -> int:
	if CanvasManager != null and CanvasManager.get("MAX_CUSTOM_CANVASES") != null:
		return int(CanvasManager.MAX_CUSTOM_CANVASES)
	return 2

func _slots_used() -> int:
	if CanvasManager != null and CanvasManager.has_method("debug_spawn_status"):
		var st = CanvasManager.debug_spawn_status()
		if typeof(st) == TYPE_DICTIONARY:
			var arr = st.get("spawned_canvases", [])
			if typeof(arr) == TYPE_ARRAY:
				return int(arr.size())
	return 0

func _notify_slots(prefix: String, used: int, level: int) -> void:
	_notify(prefix + " (" + str(used) + "/" + str(_max_slots()) + ")", level)

func _can_undo(area_id: int) -> bool:
	if ChangeManager == null:
		return false

	if _debug_local_mode:
		if ChangeManager.get("local_undo") == null:
			return true
		var s = ChangeManager.local_undo.get(area_id, [])
		return (s as Array).size() > 0
	else:
		if ChangeManager.get("shared_undo_area") != null:
			var s2 = ChangeManager.shared_undo_area.get(area_id, [])
			return (s2 as Array).size() > 0
		if ChangeManager.get("shared_undo") != null:
			var s3 = ChangeManager.shared_undo.get(area_id, [])
			return (s3 as Array).size() > 0
		return true

func _can_redo(area_id: int) -> bool:
	if ChangeManager == null:
		return false

	if _debug_local_mode:
		if ChangeManager.get("local_redo") == null:
			return true
		var s = ChangeManager.local_redo.get(area_id, [])
		return (s as Array).size() > 0
	else:
		if ChangeManager.get("shared_redo_area") != null:
			var s2 = ChangeManager.shared_redo_area.get(area_id, [])
			return (s2 as Array).size() > 0
		if ChangeManager.get("shared_redo") != null:
			var s3 = ChangeManager.shared_redo.get(area_id, [])
			return (s3 as Array).size() > 0
		return true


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
		msg += " using PuppyPaint :3"
		Network._update_chat(msg, false)

	if alt_state and holding_chalk:
		if not _picker or not _picker.get_node("PanelContainer").visible:
			show_color_picker()
	else:
		hide_color_picker()


func show_color_picker() -> void:
	if _picker && holding_chalk && chalk_color != 5:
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


func _input(event):
	if player_node and player_node.busy:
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


			if alt and (event.scancode == KEY_9 or event.scancode == KEY_KP_9):
				if CanvasManager == null:
					return

				var used := _slots_used()
				if (_max_slots() - used) < 1:
					_notify_slots("Not enough slots!", used, 1)
					return

				var r = CanvasManager.spawn_single_at_mouse()
				if r is GDScriptFunctionState:
					r = yield(r, "completed")

				var used_after := _slots_used()
				if typeof(r) == TYPE_DICTIONARY and r.size() > 0:
					_notify_slots("Spawned drawing space", used_after, 0)
				return

			if alt and (event.scancode == KEY_0 or event.scancode == KEY_KP_0):
				if CanvasManager == null:
					return

				var used2 := _slots_used()
				if (_max_slots() - used2) < 2:
					_notify_slots("Not enough slots!", used2, 1)
					return

				var r2 = CanvasManager.spawn_double_horizontal_at_mouse()
				if r2 is GDScriptFunctionState:
					r2 = yield(r2, "completed")

				var used_after2 := _slots_used()
				if typeof(r2) == TYPE_DICTIONARY and r2.size() > 0:
					_notify_slots("Spawned large drawing space", used_after2, 0)
				return
				
			if ctrl and alt and (event.scancode == KEY_MINUS or event.scancode == KEY_KP_SUBTRACT):
				if CanvasManager == null:
					return

				CanvasManager.clear_all_spawned()
				_notify("Drawing spaces cleared!", 0)
				return
			if alt and (event.scancode == KEY_MINUS or event.scancode == KEY_KP_SUBTRACT):
				if CanvasManager == null:
					return

				if area_id == -1:
					return


				if !bool(CanvasManager.is_custom_area(int(area_id))):
					return

				var before := _slots_used()
				CanvasManager.remove_drawing_space(int(area_id))
				var after := _slots_used()

				var removed := before - after
				if removed >= 2:
					_notify_slots("Removed large drawing space", after, 1)
				elif removed == 1:
					_notify_slots("Removed drawing space", after, 1)

				return

			var plus_pressed := false
			if event.scancode == KEY_EQUAL:
				plus_pressed = true

			if alt and plus_pressed:
				if area_id == -1:
					return
				var rr = ChangeManager.publish_my_strokes_to_shared(int(area_id), false)
				if rr is GDScriptFunctionState:
					rr = yield(rr, "completed")
				_notify("Restored your artwork!", 0)
				return



			if ctrl and event.scancode == KEY_Z:
				id_for_actions = _dbg_get_id_for_actions()

				if shft:
					if !_can_redo(int(id_for_actions)):
						_notify("Nothing left to redo!", 1)
						return

					if _debug_local_mode:
						_cm_call("redo_local", [id_for_actions])
					else:
						_cm_call("redo_shared", [id_for_actions])

					_notify("Redo", 0)
				else:
					if !_can_undo(int(id_for_actions)):
						_notify("Nothing left to undo!", 1)
						return

					if _debug_local_mode:
						_cm_call("undo_local", [id_for_actions])
					else:
						_cm_call("undo_shared", [id_for_actions])

					_notify("Undo", 0)

				return

			if ctrl and event.scancode == KEY_Y:
				id_for_actions = _dbg_get_id_for_actions()

				if !_can_redo(int(id_for_actions)):
					_notify("Nothing left to redo!", 1)
					return

				if _debug_local_mode:
					_cm_call("redo_local", [id_for_actions])
				else:
					_cm_call("redo_shared", [id_for_actions])

				_notify("Redo", 0)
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
# PATTERN CYCLE (removed for now)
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


func _on_canvas_mouse(canvas_id, pixel_xy, m1_down, m2_down, blocked) -> void:
	_last_canvas_event_ms = OS.get_ticks_msec()
	_hover_canvas_id = int(canvas_id)
	_hover_px = _fix_canvas_px(pixel_xy)
	_hover_m1 = bool(m1_down)

	var b := bool(blocked)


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


# MAIN LOOP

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
		# If you're holding a stroke and RMB blocks, end it.
		if _stroke_active:
			_end_active_stroke(true)
		return


	if color_picking:
		_pick_process()
		return

	if now - _last_canvas_event_ms > canvas_event_timeout_ms:
		_hover_canvas_id = -1
		_hover_blocked = false
		_hover_m1 = false


	if _force_new_stroke:
		if _stroke_active:
			_end_active_stroke(true)
		_force_new_stroke = false


	if _stroke_active and (!holding_chalk or !m1_state):
		_end_active_stroke(true)
		return


	var hover_ok := (_hover_canvas_id != -1 and !_hover_blocked)

	var hover_area := _get_area_id_for_canvas(_hover_canvas_id) if hover_ok else -1

	if _stroke_active:
		if !hover_ok:
			_end_active_stroke(true)
		elif _stroke_area_lock_id != -1 and hover_area != _stroke_area_lock_id:
			_end_active_stroke(true)

	hover_ok = (_hover_canvas_id != -1 and !_hover_blocked)
	hover_area = _get_area_id_for_canvas(_hover_canvas_id) if hover_ok else -1

	if holding_chalk:
		var painting_now = (m1_state and hover_ok and !rmb_state and !color_picking)

		if !_stroke_active and painting_now:
			_stroke_active = true
			_stroke_canvas_id = _hover_canvas_id
			_stroke_area_lock_id = hover_area
			last_grid_pos = null
			_last_area_pos = null

			if _debug_local_mode:
				_stroke_area_id = -1
				_cm_call("stroke_begin_local", [_stroke_canvas_id])
			else:
				_stroke_area_id = hover_area
				_cm_call_first(["stroke_begin_shared_area", "stroke_begin_shared"], [_stroke_area_id])
				
		if _stroke_active:
			if _debug_local_mode:
				if _hover_canvas_id != _stroke_canvas_id or _hover_blocked:
					_end_active_stroke(true)
					_force_new_stroke = true
					return
			else:
				if _hover_canvas_id == -1 or _hover_blocked:
					_end_active_stroke(true)
					_force_new_stroke = true
					return

				_stroke_canvas_id = _hover_canvas_id

		if _stroke_active:
			if _debug_local_mode:
				if hover_ok and _hover_canvas_id != _stroke_canvas_id:
					_cm_call("stroke_commit_local", [_stroke_canvas_id])

					_stroke_canvas_id = _hover_canvas_id
					_cm_call("stroke_begin_local", [_stroke_canvas_id])

					last_grid_pos = null
					_last_area_pos = null

			if hover_ok and _hover_m1:
				_paint_process_canvas(_hover_px, true)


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
		var c = ChangeManager.get_rgba_at(pos, _hover_canvas_id)
		if c != false:
			sample_color = c

	if sample_color == null:
		return
	if typeof(sample_color) == TYPE_COLOR and sample_color.a == 0:
		return

	if is_rgb and ChangeManager != null:
		pass

	chalk_color_override = sample_color
	color_selected = true
	color_picker.set_selected_color(sample_color)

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

	if chalk_dither_pattern == "grid":
		data_area = _apply_grid_pattern_area(data_area)
	elif chalk_dither_pattern == "checkerboard":
		data_area = _apply_checkerboard_pattern_area(data_area)

	_cm_call_first(["stroke_add_shared_area"], [data_area, _stroke_area_id])

	_last_area_pos = area_pos
	last_grid_pos = null



#stuff below is all thats left of the script at the time toes stole it. 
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

	_stroke_active = false
	_stroke_canvas_id = -1
	_stroke_area_id = -1
	_stroke_area_lock_id = -1
	last_grid_pos = null
	_last_area_pos = null
