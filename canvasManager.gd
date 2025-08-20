extends Node

var load_in_data = {}
var replacement_tilemap_nodes = {}


func _ready():
	add_to_group("CanvasManager")


#Yeahhhhh baby lets make this script 2000 lines long 
#canvas spawning and methods below. 

func spawn_replacement_tilemap(canvas_id):
	print("Spawning replacement Canvas! ID:" + str(canvas_id))
	var scene = preload("res://mods/PurplePuppy-Testing/CanvasSceneOverrides/TileMapReplacement.tscn")
	var spatial_node = scene.instance()

	add_child(spatial_node)

	var replacement_node = spatial_node.get_node("Viewport/TileMap")
	replacement_tilemap_nodes[canvas_id] = replacement_node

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

func remove_children():
	for child in get_children():
		child.queue_free()
	replacement_tilemap_nodes.clear()
	load_in_data.clear()
