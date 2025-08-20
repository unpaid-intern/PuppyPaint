#Eva reference duhh
extends Spatial 

onready var notifier = $VisibilityNotifier

var Manager

export  var canvas_size = 9.0
export  var canvas_id = 0
export (NodePath) var inherit_id
export  var circular = true

var aabb_padding : float = 15.0

func _ready():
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

func set_vars(size, id): #only used for the four default canvases around the map
	canvas_size = size
	canvas_id = id
	$Viewport/TileMap.canvas_id = id
	$Viewport/TileMap.default_canvas = true

func _on_screen_entered():
	visible = true
	$Viewport/TileMap.isvisible = true

func _on_screen_exited():
	visible = false
	$Viewport/TileMap.isvisible = false

func _options_update():
	visible = not OptionsMenu.chalk_disabled
	$Viewport/TileMap.isvisible = OptionsMenu.chalk_disabled
