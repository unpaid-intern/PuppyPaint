extends Node2D

export var width := 200
export var height := 200

var isvisible := true

var Mommy
var ChangeManager

var image: Image
var texture: ImageTexture

# These must exist because other code expects them sometimes
var canvas_id := -1
var default_canvas := false

var _registered := false
var _register_attempts := 0
const _MAX_REGISTER_ATTEMPTS := 120  # safety net

func _ready() -> void:
	Mommy = get_tree().get_nodes_in_group("Mommy")[0]
	ChangeManager = get_tree().get_nodes_in_group("ChangeManager")[0]

	# --- Render resources must stay local to this node ---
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

	# --- REQUIRED self-register for DEFAULT canvases (hail-mary block) ---
	if get_parent().get_parent().get_parent().name != "CanvasManager":
		canvas_id = get_parent().get_parent().get_parent().actor_id
		default_canvas = true
		var Manager = get_tree().get_nodes_in_group("CanvasManager")[0]
		Manager.replacement_tilemap_nodes[canvas_id] = self

	# Do NOT early return. We may get canvas_id later via set_vars()
	call_deferred("_try_register")

	# No per-canvas processing after gutting
	set_process(false)


# Called by external scripts after they assign canvas_id (e.g. set_vars)
func ensure_registered() -> void:
	_try_register()


func _try_register() -> void:
	if _registered:
		return

	if canvas_id == -1:
		# keep trying briefly, in case set_vars comes slightly later
		if _register_attempts < _MAX_REGISTER_ATTEMPTS:
			_register_attempts += 1
			call_deferred("_try_register")
		return

	ChangeManager.register_canvas(canvas_id, self, image, texture, width, height, default_canvas)

	_registered = true
	_register_attempts = 0

func set_pixel_array(pixels, id = canvas_id) -> void:
# CanvasManager.apply_load_in_data() calls this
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
