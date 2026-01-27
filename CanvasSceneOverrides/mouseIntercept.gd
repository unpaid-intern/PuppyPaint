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
# this script
#  - puts this Area on the canvas layer
#  - converts a world hit position into (0..pixel_w-1, 0..pixel_h-1)
# DrawManager does the raycast once per frame.

export(int) var canvas_layer_bit := 19
export(int) var pixel_w := 200
export(int) var pixel_h := 200
export(bool) var flip_v := true

onready var _cs := get_node_or_null("CollisionShape")

func _ready():
	monitorable = true

	# Put ONLY on our canvas bit
	for i in range(20):
		set_collision_layer_bit(i, false)
	set_collision_layer_bit(canvas_layer_bit, true)

	# We don't need to detect anything by mask
	set_collision_mask(0)

func world_to_pixel_info(world_pos: Vector3) -> Dictionary:
	var canvas_id := _get_canvas_id()

	if _cs == null or _cs.shape == null or !(_cs.shape is BoxShape):
		return {
			"canvas_id": canvas_id,
			"px": 0, "py": 0,
			"u": 0.0, "v": 0.0,
			"local": Vector3.ZERO,
			"extents": Vector3.ZERO
		}

	var box = _cs.shape
	var e: Vector3 = box.extents

	# CollisionShape-local space handles offsets/rotations correctly
	var local_cs: Vector3 = _cs.to_local(world_pos)

	# thickness axis is the smallest extent; other two are the drawable plane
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

	var ex_u := _axis_value(e, u_axis)
	var ex_v := _axis_value(e, v_axis)

	var lv_u := _axis_value(local_cs, u_axis)
	var lv_v := _axis_value(local_cs, v_axis)

	var u := (lv_u / (ex_u * 2.0)) + 0.5
	var v := (lv_v / (ex_v * 2.0)) + 0.5

	var u_cl := clamp(u, 0.0, 1.0)
	var v_cl := clamp(v, 0.0, 1.0)
	if flip_v:
		v_cl = 1.0 - v_cl

	var px := int(floor(u_cl * float(pixel_w - 1)))
	var py := int(floor(v_cl * float(pixel_h - 1)))

	return {
		"canvas_id": canvas_id,
		"px": px, "py": py,
		"u": u, "v": v,
		"local": local_cs,
		"extents": e
	}

func _get_canvas_id() -> int:
	# CanvasArea -> MeshInstance -> chalk_canvas (root)
	var root := get_parent()
	if root != null:
		root = root.get_parent()

	if root != null:
		var tm = root.get_node_or_null("Viewport/TileMap")
		if tm != null:
			# TileMapReplacement sets canvas_id already
			var v = tm.get("canvas_id")
			if typeof(v) == TYPE_INT:
				return int(v)
	return -1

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
