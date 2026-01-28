extends Node

onready var _PlayerData = get_node_or_null("/root/PlayerData")
onready var Mommy = get_tree().get_nodes_in_group("Mommy")[0]
onready var Management = get_tree().get_nodes_in_group("CanvasManager")[0]
onready var ChangeManager = get_tree().get_nodes_in_group("ChangeManager")[0]

var KeybindAPI
var color_picker
var player_node
var paint_node

const ColorPickerScene  = preload("res://mods/PurplePuppy-Testing/ColorPicker/TempColorPicker.tscn")
var _picker: CanvasLayer = null
var color_picking = false
var color_selected = false
var used_array = []

# Relevant Chalk Canvas node variables
var chalk_canvas_node_array = null
var chalk_canvas_node = null
var GridMap_node = null
var TileMap_node = null


# Data relevant Chalk Canvas variables
	
var last_grid_id = 0
var current_zone = "main_zone"
var last_grid_pos = null
var _using_world_canvas = true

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

var holding_chalk = false
var chalk_item_name = null
var chalk_color = null
var chalk_color_override = false
var old_chalk_color_override = false
var chalk_dither_pattern = "default"
var chalk_dither_low_frequency = false
var allow_manual_drawing = true

#event info

var shift_state = false
var m1_state = false
var alt_state = false
var control_state = false
var rmb_state = false

# ---- canvas mouse feed (from DrawManager) ----
export(bool) var flip_canvas_x := false
export(bool) var flip_canvas_y := false
export(int) var canvas_event_timeout_ms := 120 # prevents stale "last canvas" when cursor leaves canvas


# NEW: pixel offsets (use -1,-1 to fix the +1,+1 issue)
export(float) var canvas_px_offset_x := 0
export(float) var canvas_px_offset_y := 0
export(int, "floor", "round", "ceil") var canvas_px_quantize := 1 # 0=floor, 1=round, 2=ceil
# --- camera-look capture / warp guard ---
export(int) var post_capture_release_lockout_ms := 150 # increase if you still see bridges (100-250 usually fine)

var DrawManager = null
var _hover_canvas_id := -1
var _hover_px := Vector2(-1, -1)
var _hover_blocked := false
var _hover_m1 := false
var _last_canvas_event_ms := 0

var _was_mouse_captured := false
var _lockout_until_ms := 0

func _ready():
	Mommy.connect("_cycle_pattern", self, "_cycle_pattern")
	Mommy.connect("_color_pick", self, "show_color_picker")
	Mommy.connect("_color_pick_up", self, "hide_color_picker")
	
	_picker = ColorPickerScene.instance()
	add_child(_picker)
	
	color_picker = _picker.get_node("PanelContainer/VBoxContainer/Control/ColorPicker")
	color_picker.connect("color_updated", self, "_on_picker_color_updated")
	
	add_to_group("Daddy")
	
	# wait for DrawManager (raycast) so we can listen to canvas_mouse events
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
	_refresh_all_members()


func _refresh_all_members() -> void:
	
	yield(get_tree().create_timer(3.0), "timeout")
	
	var cnt = Steam.getNumLobbyMembers(Mommy.lobby_id)
	
	var owners := []
	for i in range(cnt):
		var m = Steam.getLobbyMemberByIndex(Mommy.lobby_id, i)
		var v = Steam.getLobbyMemberData(Mommy.lobby_id, m, Mommy.MOD_KEY)
		
		if m == Steam.getSteamID():
			continue
		
		var owner = false
		if v == Mommy.MOD_VAL:
			owner = true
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

	if alt_state and holding_chalk:
		if not _picker or not _picker.get_node("PanelContainer").visible:
			show_color_picker()
	else:
		hide_color_picker()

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


func _input(event):
	if event is InputEventKey: 
		if event.scancode == KEY_SHIFT:
			shift_state = event.pressed
		if event.scancode == KEY_CONTROL:
			control_state = event.pressed
		if event.scancode == KEY_ALT:
			alt_state = event.pressed

	elif event is InputEventMouseButton:
		if event.button_index == BUTTON_LEFT:
			m1_state = event.pressed
			if not event.pressed:
				last_grid_pos = null

		if event.button_index == BUTTON_RIGHT:
			rmb_state = event.pressed
			# When RMB toggles, kill continuity + invalidate hover so we don't bridge
			last_grid_pos = null
			_hover_canvas_id = -1
			_last_canvas_event_ms = 0
			# On RMB release, add a small lockout so we ignore the "center-of-screen" sample + warp frame
			if not rmb_state:
				_lockout_until_ms = OS.get_ticks_msec() + post_capture_release_lockout_ms


func _cycle_pattern():
	var vanillaCanvasData = []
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
			
			
func _communicate_pattern_change(reset_override = false): #let em know what they are using so no flying blind. only temporary until ui is made
	var sparce_check = ""
	if chalk_dither_low_frequency:
		sparce_check = "sparce "
	if reset_override:
		if chalk_color_override && !(old_chalk_color_override == chalk_color_override):
			if chalk_dither_pattern == "default":
				if _PlayerData:
					_PlayerData._send_notification("RGB color reset!", 0)
			else:
				if _PlayerData:
					_PlayerData._send_notification("Using " + chalk_dither_pattern + ", RGB color reset!", 0)
		elif not chalk_dither_pattern == "default":
			if _PlayerData:
				_PlayerData._send_notification("Using " + sparce_check + chalk_dither_pattern + " pattern!", 0)
		chalk_color_override = false
		old_chalk_color_override = false
	else:
		if _PlayerData:
			_PlayerData._send_notification("Using " + sparce_check + chalk_dither_pattern + " pattern!", 0)


func get_chalk_color_by_name(name: String) -> Color:
	for pair in chalk_Name_ID_array:
		if pair[0] == name:
			var id = pair[1]
			return color_map.get(id, Color8(0, 0, 0, 0))
	return Color8(0, 0, 0, 255)


# ---- DrawManager signal handler ----
func _on_canvas_mouse(canvas_id, pixel_xy, m1_down, m2_down, blocked) -> void:
	_last_canvas_event_ms = OS.get_ticks_msec()
	_hover_canvas_id = int(canvas_id)
	_hover_px = _fix_canvas_px(pixel_xy)
	_hover_m1 = bool(m1_down)
	_hover_blocked = bool(blocked)
	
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


func _process(delta):
	if !is_instance_valid(player_node):
		Mommy.remove_children()
		set_process(false)  
		queue_free()
		return

	var now := OS.get_ticks_msec()

	# --- IMPORTANT: mouse capture guard (camera-look) ---
	# When captured, viewport mouse position is effectively "center", and on release it warps back.
	# We must clear continuity and briefly lock out painting to avoid a bridge stroke.
	var captured := (Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED)
	if captured:
		_was_mouse_captured = true
		last_grid_pos = null
		return
	if _was_mouse_captured:
		_was_mouse_captured = false
		last_grid_pos = null
		_hover_canvas_id = -1
		_last_canvas_event_ms = 0
		_lockout_until_ms = max(_lockout_until_ms, now + post_capture_release_lockout_ms)

	# lockout window after capture ends / RMB release
	if now < _lockout_until_ms:
		last_grid_pos = null
		return

	var chalk_Name_ID_match = null
	var match_found = false
	
	#Sets chalk values without unnecessary reentry (sorry if it looks needlessly complex)
	for chalk_Name_ID in chalk_Name_ID_array:
		if player_node.held_item["id"] == chalk_Name_ID[0]:
			chalk_Name_ID_match = [chalk_Name_ID[0], chalk_Name_ID[1]]
			match_found = true
			break
			
	if match_found:			
		if not holding_chalk:
			chalk_dither_pattern = "default"
			chalk_color_override = false
			old_chalk_color_override = false
			color_picker.set_selected_color(get_chalk_color_by_name(chalk_Name_ID_match[0]))
			old_chalk_color_override = get_chalk_color_by_name(chalk_Name_ID_match[0])
		holding_chalk = true
		var old_chalk_name = chalk_item_name
		chalk_item_name = chalk_Name_ID_match[0]
		chalk_color = chalk_Name_ID_match[1]
		if old_chalk_name != null && old_chalk_name != chalk_item_name: #send reminder (in case they forget dithering is on)
			_communicate_pattern_change(true)
			color_picker.set_selected_color(get_chalk_color_by_name(chalk_item_name))
			old_chalk_color_override = get_chalk_color_by_name(chalk_item_name)
	elif holding_chalk: #reset relevant canvas and chalk variables once when no longer holding any chalk item
		holding_chalk = false 
		chalk_item_name = null
		chalk_color = null
		chalk_canvas_node = null
		GridMap_node = null
		TileMap_node = null
		last_grid_id = null
		last_grid_pos = null		
		chalk_dither_pattern = "default"
		chalk_dither_low_frequency = false
		allow_manual_drawing = true
		_using_world_canvas = true
		chalk_color_override = false
		
	if (player_node and player_node.busy):
		return

	# RMB (extra guard, even if mouse mode doesn't flip for some reason)
	if rmb_state:
		last_grid_pos = null
		return
	
	if color_picking:
		_pick_process()
		return
	
	# timeout stale hover so we don't keep "painting" on a canvas when cursor leaves it
	if now - _last_canvas_event_ms > canvas_event_timeout_ms:
		_hover_canvas_id = -1

	if holding_chalk:
		# Not aiming at a canvas
		if _hover_canvas_id == -1:
			last_grid_pos = null
			return

		# Something between camera and canvas
		if _hover_blocked:
			last_grid_pos = null
			return

		# Track which canvas we're on
		if _hover_canvas_id != last_grid_id:
			last_grid_id = _hover_canvas_id
			last_grid_pos = null

		_paint_process_canvas(_hover_px, _hover_m1)


#Function that gets mouse position and finds associated canvas actor
func get_grid(mouse_pos):
	var grid = null
	if current_zone == "main_zone" && mouse_pos:
		if (mouse_pos.x > 48.571999 - 10 and mouse_pos.x < 48.571999 + 10) and (mouse_pos.z > - 51.041 - 10 and mouse_pos.z < - 51.041 + 10):
			grid = 0
		elif (mouse_pos.x > 69.57199900000001 - 10 and mouse_pos.x < 69.57199900000001 + 10) and (mouse_pos.z > - 54.952999 - 10 and mouse_pos.z < - 54.952999 + 10):
			grid = 1
		elif (mouse_pos.x > - 54.7896 - 10 and mouse_pos.x < - 54.7896 + 10) and (mouse_pos.z > - 115.719002 - 10 and mouse_pos.z < - 115.719002 + 10):
			grid = 2
		elif (mouse_pos.x > - 25.781099 - 10 and mouse_pos.x < - 25.781099 + 10) and (mouse_pos.z > - 34.5681 - 10 and mouse_pos.z < - 34.5681 + 10):
			grid = 3
		else:
			return -1
		return grid


#for selecting colors
func _pick_process():
	if color_picker.cursor_over():
		return

	# must be over a canvas + not blocked
	if _hover_canvas_id == -1 or _hover_blocked:
		return

	# only pick when clicking (use DrawManager-fed m1)
	if !_hover_m1:
		return

	var pos := Vector2(int(_hover_px.x), int(_hover_px.y))
	var colormatch = ChangeManager.get_rgba_at(pos, _hover_canvas_id)
	if colormatch:
		chalk_color_override = colormatch
		color_picker.set_selected_color(colormatch)


func _paint_process_canvas(new_grid_pos: Vector2, m1_down: bool): # start point for all tilemap changes
	if not m1_down:
		last_grid_pos = null
		return

	var size = 2
	if shift_state:
		size = 4
	elif control_state:
		size = 1
		
	var x := int(new_grid_pos.x)
	var z := int(new_grid_pos.y)
	var data := []
	
	var final_color
	#testing color match
	if chalk_color == 5:
		final_color = 5
	elif chalk_color_override:
		final_color = chalk_color_override
	else:
		final_color = color_map.get(chalk_color, Color8(0, 0, 0, 0))
		
	if last_grid_pos:
		# Fill gap between last and new
		var dist = last_grid_pos.distance_to(new_grid_pos)
		var steps = 1 + int(floor(dist / size))
		for s in range(steps):
			var dir = (last_grid_pos - new_grid_pos).normalized()
			var interp = new_grid_pos + dir * (s * size)
			var ix = int(interp.x)
			var iz = int(interp.y) # y component now used as z index

			for dx in range(size):
				for dz in range(size): # swapped dy for dz
					data.append([ix + dx, iz + dz, final_color])
	else:
		for dx in range(size):
			for dz in range(size): # swapped dy for dz
				data.append([x + dx, z + dz, final_color])

	#apply dithering pattern
	if chalk_dither_pattern == "grid":
		data = _apply_grid_pattern(data)
	elif chalk_dither_pattern == "checkerboard":
		data = _apply_checkerboard_pattern(data)

	var final = []
	for entry in data:
		var pos = Vector2(entry[0], entry[1])
		var color = entry[2]
		final.append([pos, color])
		
	if chalk_color == 5:
		ChangeManager.set_and_send_rainbow(final, last_grid_id)
	else:
		ChangeManager.set_and_send(final, last_grid_id)
		
	last_grid_pos = new_grid_pos
	

# Returns a checkerboard pattern by keeping only alternating cells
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
