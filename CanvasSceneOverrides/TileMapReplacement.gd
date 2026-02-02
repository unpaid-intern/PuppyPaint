# its almost too convinient how this game lends itself to modding canvases and chalk
# glad this is what ive been most interested in
# somehow making this has been harder than stamps... all for a couple people
# its worth it, of course. its nice when people use something you make. i love you, couple people who will appreciate this
# ...
# writing long irrelevant comments is fun
# maybe ill do it more, its a funny place to do it... gets lonely working on stuff like this
# webfishing is beautiful in its fragility

extends Node2D

export var width := 200
export var height := 200
var canvas_size

var isvisible := true

var Mommy
var ChangeManager

var image: Image
var texture: ImageTexture

var canvas_id := -1
var default_canvas := false

var _registered := false
var _register_attempts := 0
const _MAX_REGISTER_ATTEMPTS := 120  # safety 

func _ready() -> void:
	Mommy = get_tree().get_nodes_in_group("Mommy")[0]
	ChangeManager = get_tree().get_nodes_in_group("ChangeManager")[0]

	image = Image.new()
	image.create(width, height, false, Image.FORMAT_RGBA8)
	image.lock()
	image.fill(Color(0, 0, 0, 0))
	image.unlock()

	texture = ImageTexture.new()
	texture.create_from_image(image)

	$CanvasSprite.texture = texture
	$CanvasSprite.position = Vector2(100, 100)
	$CanvasSprite.scale = Vector2.ONE

	# hail-mary lol. yes, this is the most eloquent solution stfu
	if get_parent().get_parent().get_parent().name != "CanvasManager":
		canvas_id = get_parent().get_parent().get_parent().actor_id
		default_canvas = true
		var Manager = get_tree().get_nodes_in_group("CanvasManager")[0]
		Manager.replacement_tilemap_nodes[canvas_id] = self

	call_deferred("_try_register")

	set_process(false)


func ensure_registered() -> void:
	_try_register()


func _try_register() -> void:
	if _registered:
		return

	if canvas_id == -1:
		if _register_attempts < _MAX_REGISTER_ATTEMPTS:
			_register_attempts += 1
			call_deferred("_try_register")
		return

	ChangeManager.register_canvas(canvas_id, self, image, texture, width, height, default_canvas)

	_registered = true
	_register_attempts = 0

func set_pixel_array(pixels, id = canvas_id) -> void:
	ChangeManager.set_pixel_array(pixels, id)


func set_pixel_array_color8(pixels: Array, id = canvas_id) -> void:
	ChangeManager.set_pixel_array_color8(pixels, id)


func set_cell(x, y, intColor):
	ChangeManager.set_cell(x, y, intColor, canvas_id)


func set_and_send(data):
	ChangeManager.set_and_send(data, canvas_id)


func set_and_send_rainbow(data):
	ChangeManager.set_and_send_rainbow(data, canvas_id)


func clear() -> void:
	ChangeManager.clear(canvas_id)


func get_used_cells() -> Array:
	return ChangeManager.get_used_cells(canvas_id)


func is_cell_used(pos: Vector2) -> bool:
	return ChangeManager.is_cell_used(pos, canvas_id)


func get_rgba_at(pos: Vector2):
	return ChangeManager.get_rgba_at(pos, canvas_id)


func export_pixel_data() -> Array:
	return ChangeManager.export_pixel_data(canvas_id)


func export_pixel_data_vanilla() -> Array:
	return ChangeManager.export_pixel_data_vanilla(canvas_id)
