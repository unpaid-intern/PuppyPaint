extends Node

var Mommy
# Declare member variables here. Examples:
# var a = 2
# var b = "text"


# Called when the node enters the scene tree for the first time.
func _ready():
	add_to_group("NetworkManager")
	var Mommy = get_tree().get_nodes_in_group("Mommy")[0] #Mommy??


