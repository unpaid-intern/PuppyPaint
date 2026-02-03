extends Node

signal canvas_mouse(canvas_id, pixel_xy, m1_down, m2_down, blocked)
signal chalk_select(chalk_color)

var Mommy

#raycast config
export(int) var canvas_layer_bit := 19
export(float) var ray_length := 10000.0
export(float) var print_interval_sec := 0.25
export(bool) var debug_print := false
export(bool) var debug_compact := true
export(bool) var plane_snap := true 

export(bool) var pixel_perfect := true

export(Vector2) var default_canvas_size := Vector2(200, 200)

export(bool) var clamp_only_ids_0_3 := true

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
	add_to_group("CastManager")

	_canvas_mask = 1 << canvas_layer_bit
	_world_mask = 0x7fffffff
	_print_interval_ms = int(print_interval_sec * 1000.0)

	set_process(true)

func _process(_dt):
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

	var from = _cam.project_ray_origin(mp_vp)
	var dir = _cam.project_ray_normal(mp_vp)
	var to = from + dir * ray_length

	var space = _cam.get_world().direct_space_state

	var hit_canvas = space.intersect_ray(from, to, _exclude, _canvas_mask, false, true)
	if hit_canvas.empty():
		return

	var canvas_area = hit_canvas.collider
	if canvas_area == null or !is_instance_valid(canvas_area):
		return

	if !canvas_area.has_method("world_to_pixel_info"):
		return

	var exclude_world := _exclude.duplicate()
	exclude_world.append(canvas_area)
	var p = canvas_area.get_parent()
	var i = 0
	while p != null and i < 4:
		exclude_world.append(p)
		p = p.get_parent()
		i += 1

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

			if blocker_obj != null and is_instance_valid(blocker_obj):
				if _shares_close_ancestor(blocker_obj, canvas_area, 10):
					blocked = false
					blocker_obj = null

	var info = canvas_area.world_to_pixel_info(hit_canvas.position)
	if info.empty():
		return

	var canvas_id := _get_canvas_id(canvas_area, info)

	var size_px := _get_canvas_pixel_size(canvas_area, info)

	var px_f := 0.0
	var py_f := 0.0
	if pixel_perfect:
		var ext3 := _get_canvas_box_extents(canvas_area, info)
		if ext3.x <= 0.0 or ext3.y <= 0.0:
			return

		var gt = canvas_area.global_transform
		var inv = gt.affine_inverse()

		var oL = inv.xform(from)
		var dL = inv.basis.xform(dir)

		var hitL = inv.xform(hit_canvas.position)
		var side = sign(hitL.z)
		if side == 0.0:
			side = 1.0

		var target_z = float(ext3.z) * side

		if abs(dL.z) < 0.00001:
			return

		var t = (target_z - oL.z) / dL.z
		if t <= 0.0:
			return

		var pL = oL + dL * t

		var u = (pL.x / (ext3.x * 2.0)) + 0.5
		var v = 0.5 - (pL.y / (ext3.y * 2.0))

		# Convert UV to pixel coords
		px_f = u * size_px.x
		py_f = v * size_px.y
	else:
		if !info.has("px") or !info.has("py"):
			return
		px_f = float(info.px)
		py_f = float(info.py)

	var do_clamp := true
	if clamp_only_ids_0_3 and !(canvas_id == 0 or canvas_id == 1 or canvas_id == 2 or canvas_id == 3):
		do_clamp = false

	if do_clamp:
		px_f = clamp(px_f, 0.0, size_px.x - 0.001)
		py_f = clamp(py_f, 0.0, size_px.y - 0.001)

	var px_cell := int(floor(px_f))
	var py_cell := int(floor(py_f))

	var m1 := Input.is_mouse_button_pressed(BUTTON_LEFT)
	var m2 := Input.is_mouse_button_pressed(BUTTON_RIGHT)

	emit_signal("canvas_mouse", canvas_id, Vector2(px_cell, py_cell), m1, m2, blocked)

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

func _get_mouse_pos_in_camera_viewport(vp: Viewport) -> Vector2:
	var dst_vis := vp.get_visible_rect()
	var dst_size := dst_vis.size

	# Root viewport (what the window mouse is actually relative to)
	var root := get_tree().root
	var src_vis := root.get_visible_rect()

	# IMPORTANT: subtract src_vis.position to account for letterboxing / stretch offsets
	var mp_src := root.get_mouse_position() - src_vis.position

	# Scale into the camera viewport's coordinate space
	if src_vis.size.x > 0.0 and src_vis.size.y > 0.0:
		mp_src.x = mp_src.x * (dst_size.x / src_vis.size.x)
		mp_src.y = mp_src.y * (dst_size.y / src_vis.size.y)

	# Clamp to camera viewport bounds
	mp_src.x = clamp(mp_src.x, 0.0, dst_size.x - 0.001)
	mp_src.y = clamp(mp_src.y, 0.0, dst_size.y - 0.001)
	return mp_src



func _get_canvas_id(canvas_area, info) -> int:
	var v = canvas_area.get("canvas_id")
	if v != null:
		return int(v)

	v = canvas_area.get("id")
	if v != null:
		return int(v)
	v = canvas_area.get("canvas_index")
	if v != null:
		return int(v)

	if info.has("canvas_id"):
		return int(info.canvas_id)
	if info.has("id"):
		return int(info.id)

	return int(canvas_area.get_instance_id())

func _get_canvas_pixel_size(canvas_area, info) -> Vector2:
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
	if info.has("extents"):
		return info.extents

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
