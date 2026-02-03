extends Node
class_name CanvasManager
var Daddy

var load_in_data = {}
var replacement_tilemap_nodes = {}

# Track spawned replacement roots too (so we can queue_free them when wiping)
var replacement_roots := {} # canvas_id -> Spatial

var ray_detector
var cam
var _hud
var _actor_man
var current_zone = "main_zone"
var current_zone_owner = -1
var lp
var world

var last_mouse_pos: Vector3 = Vector3.ZERO
var _have_mouse_pos := false

onready var Mommy = get_tree().get_nodes_in_group("Mommy")[0]
const TileMapReplacementScene := preload("res://mods/PurplePuppy-PuppyPaint/CanvasSceneOverrides/TileMapReplacement.tscn")
onready var ray_detector_scene = preload("res://mods/PurplePuppy-PuppyPaint/Canvas/RayDetector.tscn")
onready var _PlayerData = get_node_or_null("/root/PlayerData")
onready var _OptionsMenu = get_node_or_null("/root/OptionsMenu")

var ChangeManager

#canvas spawn state

const MAX_CUSTOM_CANVASES := 2
const RESERVED_CANVAS_IDS := [0, 1, 2, 3]

# world-space lift
export(float) var ground_lift := 0.02

# world spacing for 2-canvas setups
export(float) var combined_world_spacing := (20.0 - 0.001) #to get rid of the centerline

# area-space offsets for ChangeManager.create_drawing_area
export(int) var combined_area_offset_px := 100

# how long to wait for the actor node to appear
export(int) var actor_wait_frames := 6

# store spawned canvas ids (ours)
var _spawned_canvas_ids := []  
var _spawned_area_ids := []        
var _canvas_actor_nodes := {}    

enum CombinedOrientation { HORIZONTAL, VERTICAL }


export(float) var moveSpeed := 8.0
export(float) var fastSpeed := 16.0
export(float) var rotateSpeed := 100.0
export(float) var fastRotateSpeed := 150.0   

var move_input_enabled := false
var _fast_mode := false

var _axis_fwd := 0.0
var _axis_right := 0.0
var _axis_up := 0.0
var _axis_yaw := 0.0
var _axis_pitch := 0.0

var _movable_areas := {}



func _ready():
	add_to_group("CanvasManager")

	while ChangeManager == null:
		yield(get_tree(), "idle_frame")
		ChangeManager = get_tree().get_nodes_in_group("ChangeManager")[0]
	while get_tree().get_nodes_in_group("Daddy").size() == 0:
		yield(get_tree(), "idle_frame")
	Daddy = get_tree().get_nodes_in_group("Daddy")[0]
	
	if _PlayerData and !_PlayerData.is_connected("_chalk_update", self, "_chalk_update"):
		_PlayerData.connect("_chalk_update", self, "_chalk_update")

	ray_detector = ray_detector_scene.instance()
	get_tree().current_scene.add_child(ray_detector)
	ray_detector.translation = Vector3.ZERO

	update_dynamic_nodes()
	set_physics_process(false)


func spawn_replacement_tilemap(canvas_id):
	print("Spawning replacement Canvas! ID:" + str(canvas_id))
	var spatial_node = TileMapReplacementScene.instance()

	add_child(spatial_node)

	var replacement_node = spatial_node.get_node("Viewport/TileMap")
	replacement_tilemap_nodes[canvas_id] = replacement_node
	replacement_roots[canvas_id] = spatial_node
	return spatial_node


func apply_load_in_data() -> void:
	if load_in_data.empty():
		return

	var keys = load_in_data.keys()
	for key in keys:
		var canvas_data = load_in_data[key]
		if replacement_tilemap_nodes.has(key) and is_instance_valid(replacement_tilemap_nodes[key]):
			replacement_tilemap_nodes[key].set_pixel_array(canvas_data)
		load_in_data.erase(key)


# happens every time a world is left
func remove_children():
	for child in get_children():
		child.queue_free()

	replacement_tilemap_nodes.clear()
	replacement_roots.clear()
	load_in_data.clear()
	ChangeManager.reset_all_drawing_spaces()
	_spawned_canvas_ids.clear()
	_spawned_area_ids.clear()
	_canvas_actor_nodes.clear()
	ray_detector = null
	lp = null
	cam = null
	Daddy = null
	world = null
	current_zone_owner = -1
	var current_zone = "main_zone"


# Sensors

func _gety(pos):
	if ray_detector:
		var ray_position = pos + Vector3(0, 20, 0)
		ray_detector.detect_collision_at(ray_position)
		yield (get_tree().create_timer(1.0 / 80.0), "timeout")
		ray_detector.detect_collision_at(ray_position)
		yield (get_tree().create_timer(1.0 / 80.0), "timeout")
		ray_detector.detect_collision_at(ray_position)
		var ground_y = ray_detector.get_ground_y()
		if ground_y != null:
			ground_y -=  0.0086999999999999
			return ground_y
		else:
			pos.y -= 0.9868
			return pos.y


func _get_player_facing_direction():
	if cam:
		var forward = cam.global_transform.basis.z.normalized()
		if abs(forward.x) > abs(forward.z):
			return "right" if forward.x > 0 else "left"
		else:
			return "down" if forward.z > 0 else "up"


func _chalk_update(pos):
	last_mouse_pos = pos
	_have_mouse_pos = true


func update_dynamic_nodes():
	if not cam:
		var viewport = get_node_or_null("/root/world/Viewport")
		if viewport:
			cam = viewport.get_camera()
		else:
			return false

	if not _hud:
		_hud = get_node_or_null("/root/playerhud")
		if not _hud:
			return false

	if not lp:
		lp = get_tree().current_scene.get_node_or_null("Viewport/main/entities/player")
		if not lp:
			return false

	if not _actor_man:
		_actor_man = get_node_or_null("/root/world")
		if not _actor_man:
			return false

	if not ray_detector:
		ray_detector = ray_detector_scene.instance()
		get_tree().current_scene.add_child(ray_detector)
		ray_detector.translation = Vector3.ZERO
	
	if not Daddy:
		while get_tree().get_nodes_in_group("Daddy").size() == 0:
			yield(get_tree(), "idle_frame")
		Daddy = get_tree().get_nodes_in_group("Daddy")[0]
	
	if not world:
		world = get_tree().get_nodes_in_group("world")[0]
		if not world:
			return false

	if PlayerData.player_saved_zone:
		current_zone = PlayerData.player_saved_zone
	
	if (current_zone == "island_big_zone") or (current_zone == "island_med_zone") or (current_zone == "island_tiny_zone"): #dude wtf?? private islands should fuck off... why does this work
		current_zone_owner = lp.current_zone_owner
	else:
		current_zone_owner = -1
	return true

func spawn_single_at_mouse() -> Dictionary:
	if !update_dynamic_nodes():
		_dbg("spawn_single_at_mouse: dynamic nodes missing")
		return {}

	if !_have_mouse_pos:
		_dbg("No mouse position yet (need a _chalk_update tick)")
		return {}

	if !_can_spawn_more(1):
		_dbg("Spawn denied: already at max (2 canvases). Press clear first.")
		return {}

	var center: Vector3 = yield(_get_spawn_center_pos(), "completed")
	if center == null:
		_dbg("spawn_single_at_mouse: failed to get ground y")
		return {}

	var cid := _spawn_canvas_actor(center)
	if cid == -1:
		_dbg("spawn_single_at_mouse: failed to spawn actor")
		return {}

	var actor = _find_actor_node(cid)
	if actor == null:
		_dbg("spawn_single_at_mouse: actor node not found (cid=" + str(cid) + ")")
		return {}

	_canvas_actor_nodes[cid] = actor
	_face_actor_to_camera_yaw(actor)

	_spawned_canvas_ids.append(cid)
	
	var area_id := int(cid)


	if area_id != -1 and !_spawned_area_ids.has(area_id):
		_spawned_area_ids.append(area_id)
	
	_register_movable_single(area_id, cid, actor)
	
	if Mommy.hosted_server:
		var id_list := []
		for member in Network.LOBBY_MEMBERS:
			if (int(member["steam_id"]) != int(Network.STEAM_ID)) && (int(member["steam_id"]) != int(Network.KNOWN_GAME_MASTER)): #paranoid
				id_list.append(member["steam_id"])
		ChangeManager.area_set_recipients(area_id, id_list)
	
	ChangeManager.seed_area_surface(cid, 1, true)
	Daddy.notify_spawn_canvas()
	return {
		"kind": "single",
		"canvas_id": cid,
		"area_id": area_id,
		"center": center
	}


func spawn_double_horizontal_at_mouse() -> Dictionary:
	return _spawn_double_at_mouse(CombinedOrientation.HORIZONTAL)


func spawn_double_vertical_at_mouse() -> Dictionary:
	return _spawn_double_at_mouse(CombinedOrientation.VERTICAL)


func clear_all_spawned() -> int:
	if !update_dynamic_nodes():
		_dbg("clear_all_spawned: dynamic nodes missing")
		return 0

	var n := _spawned_canvas_ids.size()

	var areas = _spawned_area_ids.duplicate()
	for area_id in areas:
		remove_drawing_space(int(area_id))

	_spawned_canvas_ids.clear()
	_spawned_area_ids.clear()
	_canvas_actor_nodes.clear()

	_movable_areas.clear()
	move_set_enabled(false)

	return n


	_spawned_canvas_ids.clear()
	_spawned_area_ids.clear()
	_canvas_actor_nodes.clear()

	_movable_areas.clear()
	move_set_enabled(false)
	
	return n


func debug_spawn_status() -> Dictionary:
	return {
		"spawned_canvases": _spawned_canvas_ids.duplicate(),
		"spawned_areas": _spawned_area_ids.duplicate(),
		"have_mouse_pos": _have_mouse_pos,
		"zone": current_zone
	}


func _spawn_double_at_mouse(orientation: int) -> Dictionary:
	if !update_dynamic_nodes():
		_dbg("_spawn_double_at_mouse: dynamic nodes missing")
		return {}

	if !_have_mouse_pos:
		_dbg("No mouse position yet (need a _chalk_update tick)")
		return {}

	if !_can_spawn_more(2):
		_dbg("Spawn denied: need 2 slots (max is 2). Press clear first.")
		return {}

	var center: Vector3 = yield(_get_spawn_center_pos(), "completed")
	if center == null:
		_dbg("_spawn_double_at_mouse: failed to get ground y")
		return {}

	var pos_pair := _compute_double_positions(center, orientation, combined_world_spacing)
	var pos1: Vector3 = pos_pair["pos1"]
	var pos2: Vector3 = pos_pair["pos2"]

	var cid1 := _spawn_canvas_actor(pos1)
	if cid1 == -1:
		_dbg("double spawn: failed to spawn canvas #1")
		return {}

	var cid2 := _spawn_canvas_actor(pos2)
	if cid2 == -1:
		_dbg("double spawn: failed to spawn canvas #2")
		_wipe_canvas_actor(cid1)
		return {}

	var actor1 = _find_actor_node(cid1)
	var actor2 = _find_actor_node(cid2)
	if actor1 == null or actor2 == null:
		_dbg("double spawn: actor nodes not found (cid1=" + str(cid1) + ", cid2=" + str(cid2) + ")")
		_wipe_canvas_actor(cid1)
		_wipe_canvas_actor(cid2)
		return {}

	_canvas_actor_nodes[cid1] = actor1
	_canvas_actor_nodes[cid2] = actor2

	_face_actor_to_camera_yaw(actor1)
	_face_actor_to_camera_yaw(actor2)

	_spawned_canvas_ids.append(cid1)
	_spawned_canvas_ids.append(cid2)

	# Create combined drawing area with ±100 offsets
	var area_id := -1

	var members := []
	if orientation == CombinedOrientation.HORIZONTAL:
		members = [
			{"canvas_id": cid1, "offset": Vector2(-combined_area_offset_px, 0)},
			{"canvas_id": cid2, "offset": Vector2(combined_area_offset_px, 0)}
		]
	else:
		members = [
			{"canvas_id": cid1, "offset": Vector2(0, combined_area_offset_px)},
			{"canvas_id": cid2, "offset": Vector2(0, -combined_area_offset_px)}
		]

	area_id = int(ChangeManager.create_drawing_area(members))
	if area_id != -1:
		_spawned_area_ids.append(area_id)
		_register_movable_double(area_id, orientation, center, cid1, cid2, actor1, actor2)
		
		if Mommy.hosted_server:
			var id_list := []
			for member in Network.LOBBY_MEMBERS:
				if (int(member["steam_id"]) != int(Network.STEAM_ID)) && (int(member["steam_id"]) != int(Network.KNOWN_GAME_MASTER)): #paranoid
					id_list.append(member["steam_id"])
			ChangeManager.area_set_recipients(area_id, id_list)
		
		ChangeManager.seed_area_surface(area_id, 1, true)
		Daddy.notify_spawn_canvas()

	return {
		"kind": "double",
		"orientation": orientation,
		"canvas_ids": [cid1, cid2],
		"area_id": area_id,
		"center": center,
		"pos1": pos1,
		"pos2": pos2
	}


func _get_spawn_center_pos() -> Vector3:
	var pos := last_mouse_pos
	var y = yield(_gety(last_mouse_pos), "completed")
	pos.y = float(y) + ground_lift
	return pos


func _compute_double_positions(center: Vector3, orientation: int, spacing: float) -> Dictionary:
	update_dynamic_nodes()
#VERTICAL: separate along camera forward/back on XZ plane
#HORIZONTAL: separate along camera right/left
	var yaw := 0.0
	if cam:
		yaw = cam.global_transform.basis.get_euler().y

	var forward := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)

	var half := spacing * 0.5
	var pos1: Vector3
	var pos2: Vector3

	if orientation == CombinedOrientation.VERTICAL:
		pos1 = center - forward * half
		pos2 = center + forward * half
	else:
		pos1 = center - right * half
		pos2 = center + right * half

	return {"pos1": pos1, "pos2": pos2}


func _spawn_canvas_actor(target_pos: Vector3) -> int:
	update_dynamic_nodes()
	var cid
	if !Mommy.hosted_server:
		cid = Network._sync_create_actor("canvas", target_pos, current_zone, -1, Network.STEAM_ID, Vector3.ZERO, current_zone_owner)
		return cid
	else:
		randomize()
		var id = randi()
		var dict = {"actor_type": "canvas", "at": target_pos, "zone": current_zone, "actor_id": id, "creator_id": Network.STEAM_ID, "rot": Vector3.ZERO, "zone_owner": current_zone_owner}
		world._instance_actor(dict) #spawn local
		for member in Network.LOBBY_MEMBERS:
			if (int(member["steam_id"]) != int(Network.STEAM_ID)) && (int(member["steam_id"]) != int(Network.KNOWN_GAME_MASTER)): #paranoid
				Network._send_P2P_Packet({"type": "instance_actor", "params": dict}, str(member["steam_id"]), 2, Network.CHANNELS.GAME_STATE)
		return id
		




func _find_actor_node(actor_id):
	for node in get_tree().get_nodes_in_group("actor"):
		if !is_instance_valid(node):
			continue

		# safer than int(node.actor_id) casts
		if node.get("actor_id") != null and node.actor_id == actor_id:
			return node

	return null



func _face_actor_to_camera_yaw(actor_node: Node) -> void:
	if actor_node == null or cam == null:
		return
	# Same strategy as your old mod: rotate by delta yaw
	var cam_yaw: float = cam.global_transform.basis.get_euler().y
	var current_yaw: float = actor_node.rotation.y
	var delta_yaw: float = cam_yaw - current_yaw
	actor_node.rotate_object_local(Vector3.UP, delta_yaw)


func _wipe_canvas_actor(canvas_id: int) -> void:
	if canvas_id in RESERVED_CANVAS_IDS:
		return

	# wipe actor in-world
	if !Mommy.hosted_server:
		Network._send_actor_action(canvas_id, "_wipe_actor", [canvas_id])
	else:
		var params := []
		for member in Network.LOBBY_MEMBERS:
			if (int(member["steam_id"]) != int(Network.STEAM_ID)) && (int(member["steam_id"]) != int(Network.KNOWN_GAME_MASTER)): #paranoid
				Network._send_P2P_Packet({"type": "actor_action", "actor_id": canvas_id, "action": "_wipe_actor", "params": params}, str(member["steam_id"]), 2, Network.CHANNELS.ACTOR_ACTION)
	if lp != null:
		lp._wipe_actor(canvas_id)

	# local cleanup for replacement tracking
	if replacement_roots.has(canvas_id):
		var root = replacement_roots[canvas_id]
		if is_instance_valid(root):
			root.queue_free()
		replacement_roots.erase(canvas_id)

	if replacement_tilemap_nodes.has(canvas_id):
		replacement_tilemap_nodes.erase(canvas_id)
	if load_in_data.has(canvas_id):
		load_in_data.erase(canvas_id)
	if _canvas_actor_nodes.has(canvas_id):
		_canvas_actor_nodes.erase(canvas_id)
	_remove_canvas_from_movable_areas(canvas_id)

func _remove_canvas_from_movable_areas(canvas_id) -> void:
	var to_remove := []
	for area_id in _movable_areas.keys():
		var a = _movable_areas[area_id]
		var cids: Array = a.get("canvas_ids", [])
		for c in cids:
			if c == canvas_id:
				to_remove.append(area_id)
				break
	for area_id in to_remove:
		_movable_areas.erase(area_id)


func remove_drawing_space(area_id: int) -> void:
	# 1) wipe ChangeManager state for the drawing space
	if is_instance_valid(ChangeManager) and ChangeManager.has_method("wipe_drawing_space"):
		ChangeManager.wipe_drawing_space(area_id)

	# 2) figure out which canvases belong to this space (you already track this in _movable_areas)
	var cids := []
	if _movable_areas.has(area_id):
		cids = _movable_areas[area_id].get("canvas_ids", [])
	else:
		# single-canvas case (your singles use area_id == canvas_id)
		cids = [area_id]

	# 3) wipe the actors / replacement data for each canvas
	for cid in cids:
		_wipe_canvas_actor(int(cid))

	# 4) clean up CanvasManager bookkeeping
	_movable_areas.erase(area_id)
	_spawned_area_ids.erase(area_id)
	for cid in cids:
		_spawned_canvas_ids.erase(int(cid))
		_canvas_actor_nodes.erase(int(cid))


func _can_spawn_more(required: int) -> bool:
	return (_spawned_canvas_ids.size() + required) <= MAX_CUSTOM_CANVASES


func _dbg(msg: String) -> void:
	if _PlayerData and _PlayerData.has_method("_send_notification"):
		_PlayerData._send_notification(msg, 1)
	else:
		print(msg)

func is_custom_area(area_id: int) -> bool:
	if _spawned_area_ids.has(area_id):
		return true

	if _spawned_canvas_ids.has(area_id):
		return true

	return false


func remove_current_drawing_space() -> bool:
	if Daddy == null:
		return false

	var area_id := -1
	if Daddy.get("last_drawing_area") != null:
		area_id = int(Daddy.last_drawing_area)
	elif Daddy.get("active_drawing_area") != null:
		area_id = int(Daddy.active_drawing_area)

	if area_id == -1:
		return false

	return remove_single_drawing_space(area_id)

# ============================================================
# NEW: Remove a single drawing space (area_id OR canvas_id)
# ============================================================

func remove_single_drawing_space(id: int) -> bool:
	# Accepts either:
	# - area_id (combined areas), OR
	# - canvas_id (single canvas areas OR one member of a combined area)
	# Returns true if something was removed.

	if !update_dynamic_nodes():
		_dbg("remove_single_drawing_space: dynamic nodes missing")
		return false

	var target_id := int(id)
	if target_id == -1:
		return false

	# Resolve to an area_id if this id is actually a canvas_id inside a combined area
	var resolved_area_id := target_id

	# If it's not a known area, try to find an area that contains this canvas id
	if !_movable_areas.has(resolved_area_id):
		for area_id in _movable_areas.keys():
			var a: Dictionary = _movable_areas[area_id]
			var cids: Array = a.get("canvas_ids", [])
			for cid in cids:
				if int(cid) == target_id:
					resolved_area_id = int(area_id)
					break
			if resolved_area_id != target_id:
				break

	# Only allow removing spaces we spawned/track (prevents nuking base game canvases)
	# - single-canvas custom areas use area_id == canvas_id (so check both lists)
	var is_custom := false
	if _spawned_area_ids.has(resolved_area_id) or _spawned_canvas_ids.has(resolved_area_id):
		is_custom = true
	else:
		# Also allow if resolved_area_id exists in _movable_areas AND any of its canvases are ours
		if _movable_areas.has(resolved_area_id):
			var a2: Dictionary = _movable_areas[resolved_area_id]
			var cids2: Array = a2.get("canvas_ids", [])
			for cid2 in cids2:
				if _spawned_canvas_ids.has(int(cid2)):
					is_custom = true
					break

	if !is_custom:
		_dbg("remove_single_drawing_space: id not recognized as custom (" + str(id) + ")")
		return false

	# This does:
	# - ChangeManager.wipe_drawing_space(area_id)
	# - wipe actor(s) for canvases in that space
	# - clear replacement + bookkeeping vars
	remove_drawing_space(resolved_area_id)
	return true


# ============================================================
# MOVEMENT API (NEW) — callable + test harness support
# ============================================================

func move_set_enabled(v: bool) -> void:
	move_input_enabled = v
	if !v:
		move_stop_all()
	_update_move_processing()

func move_set_fast(v: bool) -> void:
	_fast_mode = v

func move_set_forward_axis(v: float) -> void:
	_axis_fwd = v
	_update_move_processing()

func move_set_right_axis(v: float) -> void:
	_axis_right = v
	_update_move_processing()

func move_set_up_axis(v: float) -> void:
	_axis_up = v
	_update_move_processing()

func move_set_yaw_axis(v: float) -> void:
	_axis_yaw = v
	_update_move_processing()

func move_set_pitch_axis(v: float) -> void:
	_axis_pitch = v
	_update_move_processing()

func move_stop_all() -> void:
	_axis_fwd = 0
	_axis_right = 0
	_axis_up = 0
	_axis_yaw = 0
	_axis_pitch = 0
	_update_move_processing()

func _movement_active() -> bool:
	return abs(_axis_fwd) > 0.0001 \
		or abs(_axis_right) > 0.0001 \
		or abs(_axis_up) > 0.0001 \
		or abs(_axis_yaw) > 0.0001 \
		or abs(_axis_pitch) > 0.0001

func _update_move_processing() -> void:
	# only tick while an axis is non-zero (no lock during testing)
	set_physics_process(_movement_active())


func _physics_process(delta):
	# choose hovered area if available, else active
	if Daddy == null:
		return

	var area_id := -1
	if Daddy.get("last_drawing_area") != null:
		area_id = int(Daddy.last_drawing_area)
	elif Daddy.get("active_drawing_area") != null:
		area_id = int(Daddy.active_drawing_area)

	if area_id == -1:
		return

	# only move if we actually registered this as movable
	if !_movable_areas.has(area_id):
		return

	# Need camera + player ref for safety
	if !update_dynamic_nodes():
		return
	if cam == null:
		return

	var a: Dictionary = _movable_areas[area_id]
	var actors: Array = a.get("actors", [])
	if actors.empty():
		return

	# speed selection
	var ms := fastSpeed if _fast_mode else moveSpeed
	var rs := fastRotateSpeed if _fast_mode else rotateSpeed

	# camera-relative basis
	var cam_yaw = cam.global_transform.basis.get_euler().y
	var forward = Vector3(0, 0, -1).rotated(Vector3.UP, cam_yaw)
	var right   = Vector3(1, 0, 0).rotated(Vector3.UP, cam_yaw)

	# movement delta (XZ)
	var move_hor = (forward * _axis_fwd + right * _axis_right) * (delta * ms)

	# rotation delta (degrees/sec -> radians)
	var yaw_delta   = _axis_yaw   * delta * rs
	var pitch_delta = _axis_pitch * delta * rs

	# pull / init per-area state
	var centerpos: Vector3 = a.get("centerpos", Vector3.ZERO)
	var current_rotation: Vector3 = a.get("current_rotation", Vector3.ZERO)
	var groundoffset: float = float(a.get("groundoffset", 10.0))

	# initialize base_y lazily (no ray/yield in physics)
	if a.get("base_y", null) == null:
		# lift it up by groundoffset so pitch=0 is already floating
		a["base_y"] = centerpos.y + groundoffset

	# vertical adjust is base_y + groundoffset*sin(pitch)
	a["base_y"] = float(a["base_y"]) + (_axis_up * delta * ms)

	# update rotation (pitch clamped)
	if yaw_delta != 0:
		current_rotation.y += deg2rad(yaw_delta)
	if pitch_delta != 0:
		current_rotation.x += deg2rad(pitch_delta)
	current_rotation.x = clamp(current_rotation.x, 0.0, PI)

	# update centerpos (XZ move)
	centerpos.x += move_hor.x
	centerpos.z += move_hor.z

	# apply vertical lift
	centerpos.y = float(a["base_y"]) + groundoffset * sin(current_rotation.x)

	# write back
	a["centerpos"] = centerpos
	a["current_rotation"] = current_rotation
	_movable_areas[area_id] = a

	# apply transform to actor(s)
	if !bool(a.get("combined", false)):
		var actor = actors[0]
		if actor == null or !is_instance_valid(actor):
			return

		var t = actor.global_transform
		t.origin = centerpos
		actor.global_transform = t
		actor.rotation = current_rotation

		_send_actor_update(a.get("canvas_ids", [])[0], actor)
		return

	# combined (2 canvases): rotate offsets around center
	if actors.size() < 2:
		return
	var a1 = actors[0]
	var a2 = actors[1]
	if a1 == null or a2 == null or !is_instance_valid(a1) or !is_instance_valid(a2):
		return

	var origininitial: Vector3 = a.get("origininitial", centerpos)
	var s1i: Vector3 = a.get("screen1initial", centerpos)
	var s2i: Vector3 = a.get("screen2initial", centerpos)
	var rotinitial: Vector3 = a.get("rotinitial", Vector3.ZERO)

	var offset1 = s1i - origininitial
	var offset2 = s2i - origininitial

	var b_current = Basis(current_rotation)
	var b_initial = Basis(rotinitial)
	var delta_rot = b_current * b_initial.inverse()

	var rotated_offset1 = delta_rot.xform(offset1)
	var rotated_offset2 = delta_rot.xform(offset2)

	var t1 = a1.global_transform
	var t2 = a2.global_transform
	t1.origin = centerpos + rotated_offset1
	t2.origin = centerpos + rotated_offset2
	a1.global_transform = t1
	a2.global_transform = t2

	a1.rotation = current_rotation
	a2.rotation = current_rotation

	var cids = a.get("canvas_ids", [])
	if cids.size() >= 2:
		_send_actor_update(cids[0], a1)
		_send_actor_update(cids[1], a2)

func _send_actor_update(canvas_id, actor_node) -> void:
	var pkt = {
		"type": "actor_update",
		"actor_id": canvas_id,
		"pos": actor_node.global_transform.origin,
		"rot": actor_node.global_rotation
	}
	
	if !Mommy.hosted_server:
		Network._send_P2P_Packet(pkt, "peers", 2, Network.CHANNELS.ACTOR_UPDATE)   #do NOW
	else: #make not send to host
		for member in Network.LOBBY_MEMBERS:
			if (int(member["steam_id"]) != int(Network.STEAM_ID)) && (int(member["steam_id"]) != int(Network.KNOWN_GAME_MASTER)): #paranoid
				Network._send_P2P_Packet(pkt, str(member["steam_id"]), 2, Network.CHANNELS.ACTOR_UPDATE)
	
func _register_movable_single(area_id, cid, actor) -> void:
	if area_id == -1 or actor == null or !is_instance_valid(actor):
		return

	var start_pos: Vector3 = actor.global_transform.origin
	var start_rot: Vector3 = actor.rotation

	_movable_areas[area_id] = {
		"combined": false,
		"orientation": CombinedOrientation.HORIZONTAL,
		"canvas_ids": [cid],
		"actors": [actor],
		"centerpos": start_pos,
		"current_rotation": start_rot,
		"base_y": start_pos.y,      # IMPORTANT
		"groundoffset": 10.0
	}


func _register_movable_double(area_id, orientation, center, cid1, cid2, actor1, actor2) -> void:
	if area_id == -1:
		return
	if actor1 == null or actor2 == null or !is_instance_valid(actor1) or !is_instance_valid(actor2):
		return

	var go := 10.0
	if orientation == CombinedOrientation.VERTICAL:
		go = 20.0

	var start_rot: Vector3 = actor1.rotation

	_movable_areas[area_id] = {
		"combined": true,
		"orientation": orientation,
		"canvas_ids": [cid1, cid2],
		"actors": [actor1, actor2],
		"centerpos": center,
		"current_rotation": start_rot,
		"base_y": center.y,      # IMPORTANT
		"groundoffset": go,

		"origininitial": center,
		"screen1initial": actor1.global_transform.origin,
		"screen2initial": actor2.global_transform.origin,
		"rotinitial": start_rot
	}


func _input(event):
	if !(event is InputEventKey):
		return

	if lp and lp.busy:
		return

	# Arrow keys -> yaw/pitch axes (always works, shift not required)
	if event.scancode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		if event.pressed:
			match event.scancode:
				KEY_LEFT:  move_set_yaw_axis(-1.2)   # slightly faster
				KEY_RIGHT: move_set_yaw_axis(1.2)
				KEY_UP:    move_set_pitch_axis(-1.2)
				KEY_DOWN:  move_set_pitch_axis(1.2)
		else:
			match event.scancode:
				KEY_LEFT, KEY_RIGHT: move_set_yaw_axis(0)
				KEY_UP, KEY_DOWN:    move_set_pitch_axis(0)
		return

	# Shift now acts ONLY as a "translation modifier" (no toggling, no fast mode)
	if event.scancode == KEY_SHIFT:
		# When shift is released, immediately stop translation axes so they can't stick
		if !event.pressed:
			move_set_forward_axis(0)
			move_set_right_axis(0)
			move_set_up_axis(0)
		return

	var shift_down := Input.is_key_pressed(KEY_SHIFT)

	# I/K forward/back, J/L left/right (translation requires shift)
	if event.scancode in [KEY_I, KEY_K, KEY_J, KEY_L]:
		if event.pressed:
			if !shift_down:
				return
			match event.scancode:
				KEY_I: move_set_forward_axis(1.15)   # slightly faster
				KEY_K: move_set_forward_axis(-1.15)
				KEY_J: move_set_right_axis(-1.15)
				KEY_L: move_set_right_axis(1.15)
		else:
			match event.scancode:
				KEY_I, KEY_K: move_set_forward_axis(0)
				KEY_J, KEY_L: move_set_right_axis(0)
		return

	# U/O up/down (same half-step style you used) (translation requires shift)
	if event.scancode in [KEY_U, KEY_O]:
		if event.pressed:
			if !shift_down:
				return
			match event.scancode:
				KEY_U: move_set_up_axis(-0.65)       # slightly faster than 0.5
				KEY_O: move_set_up_axis(0.65)
		else:
			move_set_up_axis(0)
		return
