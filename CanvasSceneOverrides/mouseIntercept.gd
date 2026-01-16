# todo: stop the paintnode in the player.gd to save processing time
# get transform origin of each node in replacementtilemps
# have paint_emulate script that will do the cam raycast thing at every delta, and emulate how we paint, taking rot and other colliders into account.|
# make it able to emit a signal hover and signal m1down with: canvasid, vec2pos as parameters
# make default paint behavior able to be toggled!

# then we worry about how to:
# save both canvas states (only one if not vanilla compatable) in dictionaries
# figure out undo / redo tracking nightmare
# figure out where to store said dictionaries (probably not inside the very expendable / deletable nodes themselves. art data is precious, of course.

# steal canvas spawning from easel and whatnot
# mess with stamps
# add chalks chalk names and associated colors
# make the threads stick around, maybe make that worker pool we were talking about.
extends Area

signal surface_mouse(pixel_xy, m1_down)

export(int) var canvas_layer_bit := 19
export(float) var ray_length := 10000.0

export(int) var pixel_w := 200
export(int) var pixel_h := 200
export(bool) var flip_v := true

# Print throttling
export(float) var print_interval_sec := 1.0

# If you can never reach 0/199 at the visible edges, try 0.75..0.90
# (smaller = easier to hit corners)
export(float) var mapping_scale := 1.0

# Optional: ignore hits if something is in front of the canvas
export(bool) var respect_world_blockers := true

var _cam = null
var _player = null

var _canvas_mask := 0
var _world_mask := 0x7fffffff

var _last_print_ms := 0
var _interval_ms := 1000

var _exclude := []
var _exclude_dirty := true

onready var _cs: CollisionShape = get_node_or_null("CollisionShape")
onready var _root_canvas = get_parent().get_parent() # MeshInstance -> chalk_canvas

func _ready():
	set_process(true)
	monitorable = true

	for i in range(20):
		set_collision_layer_bit(i, false)
	set_collision_layer_bit(canvas_layer_bit, true)
	set_collision_mask(0)

	_canvas_mask = 1 << canvas_layer_bit
	_interval_ms = int(print_interval_sec * 1000.0)
	if _interval_ms < 100:
		_interval_ms = 100

	_try_get_cam()
	_try_get_player()
	_build_exclude()

func _try_get_cam():
	_cam = get_viewport().get_camera()
	if _cam == null:
		var root := get_tree().current_scene
		if root:
			_cam = root.get_node_or_null("Viewport/main/entities/player/Camera")

func _try_get_player():
	if is_instance_valid(_player):
		return
	var root := get_tree().current_scene
	if root == null:
		return
	var p := root.get_node_or_null("Viewport/main/entities/player")
	if p and is_instance_valid(p):
		_player = p
		_exclude_dirty = true

func _build_exclude():
	_exclude.clear()
	_exclude.append(self)

	if is_instance_valid(_player):
		_exclude.append(_player)
		for n in _player.get_children():
			if n is CollisionObject:
				_exclude.append(n)

	_exclude_dirty = false

func _process(_dt):
	# if your dummyPlug toggles visibility offscreen, this prevents 20 canvases raycasting constantly
	if !is_visible_in_tree():
		return

	if _cam == null:
		_try_get_cam()
		if _cam == null:
			return

	if !is_instance_valid(_player):
		_try_get_player()
	if _exclude_dirty:
		_build_exclude()

	if _cs == null or _cs.shape == null or !(_cs.shape is BoxShape):
		return

	var cam_vp = _cam.get_viewport()
	if cam_vp == null:
		cam_vp = get_viewport()

	# Godot 3.x mouse position
	var mp = cam_vp.get_mouse_position()

	var from = _cam.project_ray_origin(mp)
	var to = from + _cam.project_ray_normal(mp) * ray_length
	var space = get_world().direct_space_state

	# Canvas-only hit (areas only)
	var hit_canvas = space.intersect_ray(from, to, [], _canvas_mask, false, true)
	if hit_canvas.empty():
		return

	# Only the hovered canvas instance continues
	if hit_canvas.collider != self:
		return

	# Optional world blocker test (bodies only)
	if respect_world_blockers:
		var hit_body = space.intersect_ray(from, to, _exclude, _world_mask, true, false)
		if !hit_body.empty():
			var d_canvas = from.distance_to(hit_canvas.position)
			var d_body = from.distance_to(hit_body.position)
			if d_body + 0.001 < d_canvas:
				return # blocked: do nothing

	# Map hit point -> local (CollisionShape local)
	var box := _cs.shape as BoxShape
	var e := box.extents
	var local_cs := _cs.to_local(hit_canvas.position)

	# thickness axis = smallest extent; the other two are the plane axes
	var thickness_axis := _min_axis(e)
	var u_axis := 0
	var v_axis := 1
	if thickness_axis == 0:
		u_axis = 1
		v_axis = 2
	elif thickness_axis == 1:
		u_axis = 0
		v_axis = 2
	else:
		u_axis = 0
		v_axis = 1

	var ex_u := _axis_value(e, u_axis) * mapping_scale
	var ex_v := _axis_value(e, v_axis) * mapping_scale
	if ex_u <= 0.00001 or ex_v <= 0.00001:
		return

	var lv_u := _axis_value(local_cs, u_axis)
	var lv_v := _axis_value(local_cs, v_axis)

	var u := (lv_u / (ex_u * 2.0)) + 0.5
	var v := (lv_v / (ex_v * 2.0)) + 0.5

	u = clamp(u, 0.0, 1.0)
	v = clamp(v, 0.0, 1.0)
	if flip_v:
		v = 1.0 - v

	# 0..199
	var px := int(floor(u * float(pixel_w)))
	if px >= pixel_w:
		px = pixel_w - 1
	var py := int(floor(v * float(pixel_h)))
	if py >= pixel_h:
		py = pixel_h - 1

	var m1 := Input.is_mouse_button_pressed(BUTTON_LEFT)
	emit_signal("surface_mouse", Vector2(px, py), m1)

	_print_throttled(_canvas_label() + " " + str(px) + " " + str(py))

func _canvas_label() -> String:
	# chalk_canvas root has dummyPlug with exported canvas_id
	if _root_canvas != null:
		var cid = _root_canvas.get("canvas_id")
		if typeof(cid) == TYPE_INT:
			return "canvas=" + str(cid)
	return "canvas=" + str(get_instance_id())

func _print_throttled(s: String) -> void:
	var now := OS.get_ticks_msec()
	if now - _last_print_ms < _interval_ms:
		return
	_last_print_ms = now
	print(s)

func _min_axis(v: Vector3) -> int:
	if v.x <= v.y and v.x <= v.z:
		return 0
	if v.y <= v.x and v.y <= v.z:
		return 1
	return 2

func _axis_value(v: Vector3, axis: int) -> float:
	if axis == 0:
		return v.x
	if axis == 1:
		return v.y
	return v.z
