extends Node

signal canvas_mouse(canvas_id, pixel_xy, m1_down, m2_down, blocked)
signal chalk_select(chalk_color)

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

# ---- raycast config ----
export(int) var canvas_layer_bit := 19     # CanvasArea will live on this bit
export(float) var ray_length := 10000.0
export(float) var print_interval_sec := 0.25
export(bool) var debug_print := true
export(bool) var debug_compact := true   # true = only "canvas=(x,y) id=.. blocked=.."
export(bool) var plane_snap := true      # turn this off if you want to compare behavior

# ---- PERFECT PRECISION config ----
# If true, we ignore CanvasArea's px/py and compute pixel coords from the canvas collision box face.
# This removes the "3x3 mush" feeling because we do a hard plane hit + hard grid mapping.
export(bool) var pixel_perfect := true

# Default grid size if CanvasArea doesn't expose one (vanilla canvases are 200x200)
export(Vector2) var default_canvas_size := Vector2(200, 200)

# Only canvas 0-3 have a size (per your note). Others will not clamp if this is true.
export(bool) var clamp_only_ids_0_3 := true

# Use the SAME mouse coordinate space the base game uses (world_viewport / pixelize)
export(bool) var use_vanilla_mouse := true

var _cam = null
var _player = null
var _world_viewport = null

var _canvas_mask := 0
var _world_mask := 0
var _exclude := []
var _last_print_ms := 0
var _print_interval_ms := 250
var _last_try_ms := 0

func _ready():
	add_to_group("DrawManager")
	
	Mommy = get_tree().get_nodes_in_group("Mommy")[0] #Mommy??
	COLOR_LEVELS = Mommy.COLOR_LEVELS
	COLOR_BITS = int(log(COLOR_LEVELS) / log(2))
	COLOR_MASK = COLOR_LEVELS - 1

	_canvas_mask = 1 << canvas_layer_bit
	_world_mask = 0x7fffffff # all 20 physics bits in Godot 3.x
	_print_interval_ms = int(print_interval_sec * 1000.0)

	set_process(true)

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

func _process(_dt):
	# camera/player may not exist yet
	if _cam == null or !is_instance_valid(_cam):
		var now := OS.get_ticks_msec()
		if now - _last_try_ms > 200:
			_last_try_ms = now
			_try_get_camera_and_player()
		if _cam == null:
			return

	var vp = _cam.get_viewport()
	if vp == null:
		return

	var mp_vp = _get_mouse_pos_in_camera_viewport(vp)

	# Build ray
	var from = _cam.project_ray_origin(mp_vp)
	var dir = _cam.project_ray_normal(mp_vp)
	var to = from + dir * ray_length

	var space = _cam.get_world().direct_space_state

	# 1) Canvas-only hit (areas only, so walls don't stop it)
	var hit_canvas = space.intersect_ray(from, to, _exclude, _canvas_mask, false, true)
	if hit_canvas.empty():
		return

	var canvas_area = hit_canvas.collider
	if canvas_area == null or !is_instance_valid(canvas_area):
		return

	# Must be our CanvasArea script (has mapping method)
	if !canvas_area.has_method("world_to_pixel_info"):
		return

	# Build a better exclude list for "world blockers" so the canvas prop doesn't block itself
	var exclude_world := _exclude.duplicate()
	exclude_world.append(canvas_area)
	var p = canvas_area.get_parent()
	var i = 0
	while p != null and i < 4:
		exclude_world.append(p)
		p = p.get_parent()
		i += 1

	# 2) World blocker hit (BODIES ONLY) so trigger areas (metal_detect etc) won't block
	var hit_world = space.intersect_ray(from, to, exclude_world, _world_mask, true, false)

	var d_canvas = from.distance_to(hit_canvas.position)
	var blocked := false
	var blocker_obj = null
	var d_body := -1.0

	if !hit_world.empty():
		d_body = from.distance_to(hit_world.position)
		if d_body + 0.02 < d_canvas:
			blocked = true
			blocker_obj = hit_world.collider

			# IMPORTANT: ignore the canvas prop's own collisions (common ancestor check)
			if blocker_obj != null and is_instance_valid(blocker_obj):
				if _shares_close_ancestor(blocker_obj, canvas_area, 10):
					blocked = false
					blocker_obj = null

	# Convert to pixels using the canvas itself
	var info = canvas_area.world_to_pixel_info(hit_canvas.position)
	if info.empty():
		return

	# --- IMPORTANT: pick a real canvas id if CanvasArea provides one ---
	# (this is the piece that broke; previous versions pulled from info.canvas_id)
	var canvas_id := _get_canvas_id(canvas_area, info)

	var size_px := _get_canvas_pixel_size(canvas_area, info)

	# ---- PERFECT PRECISION PATH ----
	# Derive a stable local-face intersection point, then map local x/y -> pixel grid deterministically.
	var px_f := 0.0
	var py_f := 0.0
	if pixel_perfect:
		var ext3 := _get_canvas_box_extents(canvas_area, info)
		if ext3.x <= 0.0 or ext3.y <= 0.0:
			return

		# Convert the ray into canvas local space
		var gt = canvas_area.global_transform
		var inv = gt.affine_inverse()

		var oL = inv.xform(from)
		var dL = inv.basis.xform(dir)

		# Choose which face to use. Use the same-side face as the physics hit to avoid "wrong face" spikes.
		var hitL = inv.xform(hit_canvas.position)
		var side = sign(hitL.z)
		if side == 0.0:
			side = 1.0

		# If plane_snap off, still do face-hit math (this is the whole precision trick),
		# but you can flip it off to compare.
		var target_z = float(ext3.z) * side

		if abs(dL.z) < 0.00001:
			return

		var t = (target_z - oL.z) / dL.z
		if t <= 0.0:
			return

		var pL = oL + dL * t  # local-space hit on the canvas face plane

		# Map local x/y to UV 0..1
		# local x in [-ext.x, +ext.x] => u in [0,1]
		# local y in [-ext.y, +ext.y] => v in [0,1] (flip so top is 0 if your pixel y grows downward)
		var u = (pL.x / (ext3.x * 2.0)) + 0.5
		var v = 0.5 - (pL.y / (ext3.y * 2.0))

		# Convert UV to pixel coords
		px_f = u * size_px.x
		py_f = v * size_px.y
	else:
		# Fallback to canvas' own mapping if you want to compare behavior
		if !info.has("px") or !info.has("py"):
			return
		px_f = float(info.px)
		py_f = float(info.py)

	# Clamp / bounds behavior
	var do_clamp := true
	if clamp_only_ids_0_3 and !(canvas_id == 0 or canvas_id == 1 or canvas_id == 2 or canvas_id == 3):
		do_clamp = false

	if do_clamp:
		# keep inside canvas bounds but preserve subpixel
		# clamp to (size-ε) so floor() never becomes "size"
		px_f = clamp(px_f, 0.0, size_px.x - 0.001)
		py_f = clamp(py_f, 0.0, size_px.y - 0.001)

	# Perfect cell selection: click anywhere in a square => that cell always
	var px_cell := int(floor(px_f))
	var py_cell := int(floor(py_f))

	var m1 := Input.is_mouse_button_pressed(BUTTON_LEFT)
	var m2 := Input.is_mouse_button_pressed(BUTTON_RIGHT)

	# NOTE: pixel_xy is CELL coords (integers in a Vector2) for perfect pixel art feel.
	emit_signal("canvas_mouse", canvas_id, Vector2(px_cell, py_cell), m1, m2, blocked)

	# Debug print (throttled)
	if debug_print:
		_print_throttled(_format_debug(canvas_id, px_cell, py_cell, blocked, blocker_obj))

func _try_get_camera_and_player() -> void:
	var root := get_tree().current_scene
	if root == null:
		return

	_player = root.get_node_or_null("Viewport/main/entities/player")
	_cam = null

	# vanilla mouse source uses this group
	var wv = get_tree().get_nodes_in_group("world_viewport")
	if wv.size() > 0:
		_world_viewport = wv[0]

	_exclude.clear()
	if _player != null and is_instance_valid(_player):
		_exclude.append(_player)
		_cam = _player.find_node("Camera", true, false)

func _get_mouse_pos_in_camera_viewport(vp) -> Vector2:
	var vp_size = vp.get_visible_rect().size
	var mp := Vector2()

	# Default behavior uses world_viewport and divides by Globals.pixelize_amount
	if use_vanilla_mouse and _world_viewport != null and is_instance_valid(_world_viewport) and Globals.pixelize_amount != 0:
		mp = _world_viewport.get_mouse_position() / Globals.pixelize_amount
		# mp is already in the same space project_ray_* expects in this setup.
		# Keep it inside bounds (scaled bounds)
		vp_size = vp_size / Globals.pixelize_amount
	else:
		mp = vp.get_mouse_position()

	mp.x = clamp(mp.x, 0.0, vp_size.x)
	mp.y = clamp(mp.y, 0.0, vp_size.y)
	return mp

func _get_canvas_id(canvas_area, info) -> int:
	# Best: explicit property on the CanvasArea script
	var v = canvas_area.get("canvas_id")
	if v != null:
		return int(v)

	# Some scripts use different names; harmless to check
	v = canvas_area.get("id")
	if v != null:
		return int(v)
	v = canvas_area.get("canvas_index")
	if v != null:
		return int(v)

	# Second-best: what the canvas itself reports in its mapping info (this is what your old version did)
	if info.has("canvas_id"):
		return int(info.canvas_id)
	if info.has("id"):
		return int(info.id)

	# Last ditch: instance id (what you are seeing now)
	return int(canvas_area.get_instance_id())

func _get_canvas_pixel_size(canvas_area, info) -> Vector2:
	# Try to pull a size from the CanvasArea if it has one, otherwise fall back.
	# (We keep this permissive because mods differ.)
	if info.has("w") and info.has("h"):
		return Vector2(float(info.w), float(info.h))
	if info.has("width") and info.has("height"):
		return Vector2(float(info.width), float(info.height))
	if canvas_area.get("canvas_size") != null:
		var s = canvas_area.get("canvas_size")
		if typeof(s) == TYPE_VECTOR2:
			return s
	# Default
	return default_canvas_size

func _get_canvas_box_extents(canvas_area, info) -> Vector3:
	# Prefer extents from the canvas script if provided
	if info.has("extents"):
		return info.extents

	# Otherwise pull extents from a CollisionShape/BoxShape under the Area.
	var cs = canvas_area.find_node("CollisionShape", true, false)
	if cs != null and cs.shape != null and cs.shape is BoxShape:
		return cs.shape.extents

	# Last ditch: something sane (prevents div-by-zero)
	return Vector3(1, 1, 0.05)

func _shares_close_ancestor(a: Node, b: Node, depth := 8) -> bool:
	if a == b:
		return true

	var seen := {}
	var na: Node = a
	var i := 0
	while na != null and i < depth:
		seen[na] = true
		na = na.get_parent()
		i += 1

	var nb: Node = b
	i = 0
	while nb != null and i < depth:
		if seen.has(nb):
			return true
		nb = nb.get_parent()
		i += 1

	return false

func _print_throttled(s: String) -> void:
	var now := OS.get_ticks_msec()
	if now - _last_print_ms < _print_interval_ms:
		return
	_last_print_ms = now
	print(s)

func _format_debug(canvas_id: int, px: int, py: int, blocked: bool, blocker_obj) -> String:
	if debug_compact:
		return "canvas=(" + str(px) + "," + str(py) + ") id=" + str(canvas_id) + " blocked=" + str(blocked)

	var s := "canvas=(" + str(px) + "," + str(py) + ") id=" + str(canvas_id)
	s += " blocked=" + str(blocked)
	if blocked and blocker_obj != null and is_instance_valid(blocker_obj):
		s += " by " + str(blocker_obj) + " " + str(blocker_obj.get_path())
	return s
