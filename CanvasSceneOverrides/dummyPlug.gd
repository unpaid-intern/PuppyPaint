#eva reference duhh
extends Spatial

onready var notifier = $VisibilityNotifier

var Manager
var ChangeManager

export var canvas_size = 9.0
export var canvas_id = 0
export (NodePath) var inherit_id
export var circular = true

var aabb_padding : float = 15.0

func _ready():
	ChangeManager = get_tree().get_nodes_in_group("ChangeManager")[0]

	var mesh_aabb = $MeshInstance.get_aabb()
	var pad = Vector3(aabb_padding, aabb_padding, aabb_padding)
	var big_aabb = AABB(
		mesh_aabb.position - pad,
		mesh_aabb.size + pad * 2
	)
	notifier.aabb = big_aabb

	notifier.connect("screen_entered", self, "_on_screen_entered")
	notifier.connect("screen_exited",  self, "_on_screen_exited")
	OptionsMenu.connect("_options_update", self, "_options_update")

	# Apply initial options state once at boot
	_options_update()


func set_vars(size, id): # only used for the four default canvases around the map
	canvas_size = size
	canvas_id = id

	var tm = $Viewport/TileMap
	tm.canvas_id = id
	tm.canvas_size = canvas_size
	tm.default_canvas = true

	# Ensure the tilemap registers now that id is valid
	tm.ensure_registered()

	# Apply current visibility AFTER registration
	_apply_visibility(visible)


func _on_screen_entered():
	_apply_visibility(true)


func _on_screen_exited():
	_apply_visibility(false)


func _options_update():
	# If chalk is disabled, canvases should be hidden.
	var v = not OptionsMenu.chalk_disabled
	_apply_visibility(v)


func _apply_visibility(v: bool) -> void:
	visible = v

	# keep the node var consistent (other code reads it)
	$Viewport/TileMap.isvisible = v

	# source-of-truth: tell ChangeManager directly
	if ChangeManager != null and canvas_id != -1:
		ChangeManager.set_canvas_visible(canvas_id, v)
