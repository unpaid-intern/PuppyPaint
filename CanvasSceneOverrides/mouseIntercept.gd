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

signal surface_mouse(local_xy, m1_down)

export(bool) var use_xz := true
export(float) var ray_length := 10000.0
export(int) var canvas_layer_bit := 19   # choose a free bit 0..19

var _cam : Camera = null
var _mask := 0
var _dbg_frame := 0

func _ready():
	# Ensure this Area can be hit by raycasts
	monitorable = true

	# Put this Area on its own layer; clear all first
	for i in range(20):
		set_collision_layer_bit(i, false)
	set_collision_layer_bit(canvas_layer_bit, true)

	# This Area doesn’t need to detect anything via its mask
	set_collision_mask(0)
	_mask = 1 << canvas_layer_bit

	# Keep transform simple; parent mesh handles scale/rot
	transform = Transform.IDENTITY

	_try_get_cam()

	var cs := get_node_or_null("CollisionShape")
	set_process(true)

func _try_get_cam() -> void:
	# Always try this exact path from the *current scene* (user requested)
	var root := get_tree().current_scene
	if root:
		_cam = root.get_node_or_null("Viewport/main/entities/player/Camera")
	if _cam:
		print("[CanvasArea] acquired camera: ", _cam.get_path())

func _process(_dt):
	if !_cam:
		_try_get_cam()
		if _cam == null:
			return

	var mp := get_viewport().get_mouse_position()
	
	var from := _cam.project_ray_origin(mp)
	var dir  := _cam.project_ray_normal(mp)
	var to   := from + dir * ray_length


	var space := get_world().direct_space_state
	# collide_with_bodies = false, collide_with_areas = true; ray mask limited to our layer
	var hit := space.intersect_ray(from, to, [], _mask, false, true)

	if hit.size() > 0:
		var col = hit.collider
		print(hit.position)
		if col == self:
			var local3 := to_local(hit.position)
			var lx := local3.x
			var ly := (local3.z if use_xz else local3.y)
			emit_signal("surface_mouse", Vector2(lx, ly), Input.is_mouse_button_pressed(BUTTON_LEFT))
