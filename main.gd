# Things to do before stamps rework and art mod
# 
# Make mouse position like, a signal sent out by each canvas individually with id, pos, m1state parameter, no more paint node reliance! - done
#
# Get rid of the testing script, it’s stupid. Make a new prototype art script that will contain the stuff that’s in there (color picker, pattern brushes) and each 
#
# add things to spawn in canvases yknow... like an api is supposed to do haha
#
# Find way to orient camera above a canvas.
#
# Add correlated canvases to the steam network somehow. ie player owns canvas one & canvas two, or large canvas? Make it scalable in case we want to like, idk, idk, idk, allow more than two canvases for mod owners over network. ..... HELL NO, im not doing that shit - 6 month later me
#
# Add more redundant comments lol.
#
# if a vanilla player joinz send em like, all the vanilla colors cuz like, the host will only have da modded c ol orz LOL
#
# 6 month later me here, dedicated servers send chalk packets out a second time WTF??? hellll noooo
#
# if color is 0 0 0 255 it reverts to regular chalk color???? tf? 
#
# Then we either rework stamps, or start on PuppyPaint, stamps will take around 20 hours if not more, art will take hundreds.
# Need way to fetch if a player is a server hoster, a server mod, a regular game host.
# Sooo lots of if valid instance
#
# ok actually scratch that, this is puppypaint now, and stamps will use it instead of easel, rip easel. ass hole - 6 month later me. 
# it was only ever separate from puppy paint for toes, who was fussy anyways lmaoooo

extends Node

var dev_privileges = false #true for trusted people, speeds up releases.
var editor = true

var KeybindsAPI #ty bb wolf <3


const replacement_prop_canvas = preload("res://mods/PurplePuppy-PuppyPaint/CanvasSceneOverrides/replacement_prop_canvas.tscn")

#emulates default chalk behavior
#but only sometimes
#its more like a scratch pad
#this script is a real mess... fix it future me

# The pathetic compromise:
onready var COLOR_LEVELS = 128
# basically this reduces the total colors available down from 
# 16,777,216 to 262,144
# just so lower integer ranges can represent all possible values
# RIP alpha channel, oh well, noone was going to use you lol
# this is needed because int values above a certain threshold will get... 
# scrambled, for lack of a better term, when sent over p2p via steam
# I am unsure why this happens, but i spent like 4 hrs trying to solve it a different way and
# nothing worked, so i threw in the towel
# so far 64 seems to be working ok, i think being limited to 262,144 colors isnt such a big deal
# only 262,144??? pathetic. time to scrap easel
# could maybe crank it up to 128 but, eh, consistency is important
# 128 works fine, ugh. maybe...

# RELEVANT:
# Color level, max colors representable, integer range sent over network from 0-max value
# 4	  	  64		  63
# 8		  512		  511
# 16	  4096		  4095
# 32	  32,768	  32,767
# 64	  262,144	  262,143
# 256	  16,777,216  16,777,215


var Players
var set_config_data = {}
var set_keybind_config_data = {}

var in_game = null
var hosted_server = null

signal _bucket_paste
signal _eraser_select
signal _color_pick
signal _color_pick_up
signal set_config_settings
signal game_entered
signal game_exit

var prefix = "[PurplePuppy-PuppyPaint]"

var keybind_config_data = {
	"_color_pick" : 16777240,
	"_bucket_paste" : 90,
	"_eraser_select" : 88
}

# Cool config options i can think of
# Maybe show stamps could be togglable if you like, click on one right :3
var drawMan
var Use_Full_Rgb = true 
var Host_Friendly = false
var Improved_Rainbow_Chalk = false
var Transparent_Prop_Canvas = true
var Show_Stamps = true
var Autosave = true
#var Autosave_Time_Seconds = 100


#FIX LATER
var config_data = {
	"Use_Full_Rgb" : true,  #will still show full rgb but colors wont be available from your end.
	"Host_Friendly" : false, 
#either host sees vanilla colors and you lose the colors upon leaving, 
#or the full rgb colors will be saved when you leave but host cant see modded colors.
	"Improved_Rainbow_Chalk" : false,
	"Transparent_Prop_Canvas": true,
	"Show_Stamps" : true,
	"Autosave" : true
	#"Autosave_Time_Seconds" : 100
}

#SCARY NETWORK STUFF
# advertise that we have rgb compatibility
var lobby_id: int = 0
var local_steam_id: int
const MOD_KEY = "has_easel"
const MOD_VAL = "s ssorry iits hrafs to typpt whit paww s"
var mod_user_id_array: Array = []
var has_children = false

#Stole module loader from bb wolf because it looked simpler than whatever i was doing and i want to pretend to be competent
const PREFIX = "PurplePuppy"
const MODULES_LIST = {
	"CanvasManager": preload("res://mods/PurplePuppy-PuppyPaint/Canvas/canvasManager.gd"), #canvas spawning and tracking
	"RainbowManager": preload("res://mods/PurplePuppy-PuppyPaint/rainbowManager.gd"), #rainbow chalk :(
	"ChangeManager": preload("res://mods/PurplePuppy-PuppyPaint/changeManager.gd"), #keeps track of layers, undo redo, buffers, chalk sending and loading etc
	"CastManager": preload("res://mods/PurplePuppy-PuppyPaint/castManager.gd") #Gets mouse position relative to each canvas, emulates default chalk behavior
}
var modules = {}

func _ready():
	
	print(prefix + " INITIATING... PLEASE STAND BY")
	add_to_group("Mommy")
	
	for module in MODULES_LIST:
		var resource = MODULES_LIST[module]
		
		modules[module] = resource.new()
		modules[module].set_name(module.replace(PREFIX, ""))
		add_child(modules[module])
	
	KeybindsAPI = get_node_or_null("/root/BlueberryWolfiAPIs/KeybindsAPI")
	KeybindsAPI.connect("_keybind_changed", self, "_on_keybind_changed")
	
		
	var keybind_file = _get_keybind_config_file()
	load_or_create_keybind_config(keybind_file)
	
	var cfg_file = _get_config_file()
	load_or_create_main_config(cfg_file)
		
	if KeybindsAPI:
		var _color_pick = KeybindsAPI.register_keybind({
			"action_name": "_color_pick", 
			"title": "PPaint Menu", 
			"key": keybind_config_data["_color_pick"], 
		})
	
		KeybindsAPI.connect(_color_pick, self, "_color_pick")
		KeybindsAPI.connect(_color_pick + "_up", self, "_color_pick_up")
		
	
		var _bucket_paste = KeybindsAPI.register_keybind({
			"action_name": "_bucket_paste", 
			"title": "PPaint Bucket Tool", 
			"key": keybind_config_data["_bucket_paste"], 
		})
	
		KeybindsAPI.connect(_bucket_paste, self, "_bucket_paste")
		
	
		var _eraser_select = KeybindsAPI.register_keybind({
			"action_name": "_eraser_select", 
			"title": "PPaint Eraser", 
			"key": keybind_config_data["_eraser_select"], 
		})
	
		KeybindsAPI.connect(_eraser_select, self, "_eraser_select")
		
	local_steam_id = Steam.getSteamID()
	print("[HAS EASELAPI] local SteamID = ", local_steam_id)

	Steam.connect("lobby_created",   self, "_on_lobby_created")
	Steam.connect("lobby_joined",    self, "_on_lobby_joined")
	Steam.connect("lobby_chat_update", self, "_on_lobby_chat_update")
	Network.connect("_new_player_join", self, "easel_user_update")
	
	_refresh_all_members()
	
	print("[HAS EASELAPI] setup complete")
	

func _process(delta):
	if has_children:
		return
	var player_node = get_tree().current_scene.get_node_or_null("Viewport/main/entities/player")
	if is_instance_valid(player_node):
		_on_game_entered()
		has_children = true

func _bucket_paste():
	emit_signal("_bucket_paste")
	
func _eraser_select():
	emit_signal("_eraser_select")
	
func _color_pick():
	emit_signal("_color_pick")
	
func _color_pick_up():
	emit_signal("_color_pick_up")


#SCARY NETWORK STUFF
func _on_lobby_created(success: int, this_lobby_id: int) -> void:
	remove_children()
	print("[HAS EASELAPI] _on_lobby_created:", success, this_lobby_id)
	if success == 1:
		lobby_id = this_lobby_id
		Steam.setLobbyMemberData(lobby_id, MOD_KEY, MOD_VAL)
		print("[HAS EASELAPI] setLobbyMemberData -> ", MOD_KEY, " : ", MOD_VAL)
		_refresh_all_members()
	else:
		push_error("[HAS EASELAPI] failed to create lobby")

func _on_lobby_joined(this_lobby_id: int, _perm: int, _locked: bool, response: int) -> void:
	remove_children()
	print("[HAS EASELAPI] _on_lobby_joined:", this_lobby_id, response)
	if response == Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		lobby_id = this_lobby_id
		Steam.setLobbyMemberData(lobby_id, MOD_KEY, MOD_VAL)
		print("[HAS EASELAPI] setLobbyMemberData -> ", MOD_KEY, " : ", MOD_VAL)
		_refresh_all_members(true)
	else:
		push_error("[HAS EASELAPI] failed to join lobby")

func _on_lobby_chat_update(lobbyid, changeid, memberid, chat_state):
	if chat_state == Steam.CHAT_MEMBER_STATE_CHANGE_ENTERED:
		Steam.setLobbyMemberData(lobbyid, MOD_KEY, MOD_VAL)
		_refresh_all_members()

func _refresh_all_members(message = false) -> void:
	var cnt = Steam.getNumLobbyMembers(lobby_id)
	print("[HAS EASELAPI] lobby has ", cnt, " members")
	
	var owners := []
	for i in range(cnt):
		var m = Steam.getLobbyMemberByIndex(lobby_id, i)
		var v = Steam.getLobbyMemberData(lobby_id, m, MOD_KEY)
		
		var owner = false
		if v == MOD_VAL:
			_add_user(m)
			owner = true
			owners.append(Steam.getFriendPersonaName(m))
		
		var name = Steam.getFriendPersonaName(m)
		print("[HAS EASELAPI]  member ", name, " HAS EASEL -> ", owner)
		
func _add_user(steam_id):
	steam_id = int(steam_id)
	if steam_id in mod_user_id_array:
		return
	mod_user_id_array.append(steam_id)
	var name = Steam.getFriendPersonaName(steam_id)
	print("[HAS EASELAPI]  → keeping track of mod user: ", name)

func easel_user_update(steam_id):
	yield(get_tree().create_timer(3.0), "timeout")
	steam_id = int(steam_id)
	if steam_id in mod_user_id_array:
		var name = Steam.getFriendPersonaName(steam_id)
		PlayerData._send_notification(name + " is using EASEL", 1)

func _on_game_entered():
	print("entered game")
	drawMan = preload("res://mods/PurplePuppy-PuppyPaint/drawManager.gd").new() #emulates default chalk behavior
	add_child(drawMan)
	in_game = true
	hosted_server = null
	validate_host()
	
	
func validate_host(): #for those pesky modded servers.
	
	hosted_server = true

	if Network.GAME_MASTER:
		hosted_server = false
		print("YOU ARE HOST")
		return

	var target_id := int(Network.KNOWN_GAME_MASTER)
	if target_id == 0:
		print("No known host id")
		return

	var real_host_found := false

	for actor in get_tree().get_nodes_in_group("actor"):
		if not is_instance_valid(actor):
			continue
		if actor.actor_type != "player":
			continue
		if actor.dead_actor:
			continue

		if int(actor.owner_id) == target_id:
			real_host_found = true
			break

	hosted_server = not real_host_found


func remove_children():
	in_game = false
	hosted_server = null
	$CanvasManager.remove_children()
	for child in get_children():
		if child.name != "CanvasManager" && child.name != "RainbowManager" && child.name != "CastManager" && child.name != "ChangeManager" && child.name != "NetworkManager": #practical? - yes. lets make it longer - 6 month later me
			child.queue_free()
	has_children = false
	
func _get_gdweave_dir()->String:
	if editor:
		return "D:/Trash/GDWeave"
	else:
		var game_directory: = OS.get_executable_path().get_base_dir()
		var folder_override: String
		var final_directory: String
		for argument in OS.get_cmdline_args():
			if argument.begins_with("--gdweave-folder-override="):
				folder_override = argument.trim_prefix("--gdweave-folder-override=").replace("\\", "/")
		if folder_override:
			var relative_path: = game_directory.plus_file(folder_override)
			var is_relative: = not ":" in relative_path and Directory.new().file_exists(relative_path)
			final_directory = relative_path if is_relative else folder_override
		else:
			final_directory = game_directory.plus_file("GDWeave")
		return final_directory
		
func _ensure_dir_exists(dir_path: String) -> bool:
	var dir = Directory.new()
	if not dir.dir_exists(dir_path):
		return dir.make_dir_recursive(dir_path) == OK
	return true

	
func _get_config_dir()->String:
	var gdweave_dir = _get_gdweave_dir()
	var config_path = gdweave_dir.plus_file("configs")
	return config_path
	
func _get_config_file()->String:
	var gdweave_dir = _get_gdweave_dir()
	var config_path = gdweave_dir.plus_file("configs").plus_file("PurplePuppy.PuppyPaint.json")
	return config_path
	
func _get_keybind_dir()->String:
	var gdweave_dir = _get_gdweave_dir()
	var config_path = gdweave_dir.plus_file("mods").plus_file("PurplePuppy-PuppyPaint")
	return config_path

func _get_keybind_config_file()->String:
	var gdweave_dir = _get_gdweave_dir()
	var config_path = gdweave_dir.plus_file("mods").plus_file("PurplePuppy-PuppyPaint").plus_file("Hotkeys.json")
	return config_path

func save_config(path, data):
	var file = File.new()
	if file.open(path, File.WRITE) == OK:
		file.store_string(JSON.print(data, "\t"))
		file.close()
	else:
		print("Failed to write config to " + path)
		
func load_or_create_keybind_config(path: String) -> void:
	var base_dir = path.get_base_dir()
	if not _ensure_dir_exists(base_dir):
		print("Could not create keybind directory: ", base_dir)
		return

	var file = File.new()
	if file.file_exists(path) and file.open(path, File.READ) == OK:
		var parsed = JSON.parse(file.get_as_text())
		file.close()

		if parsed.error == OK and typeof(parsed.result) == TYPE_DICTIONARY:
			keybind_config_data = keybind_config_data.duplicate()
			for k in parsed.result.keys():
				keybind_config_data[k] = parsed.result[k]
			return

	# fallback: create from defaults
	keybind_config_data = keybind_config_data.duplicate()
	save_config(path, keybind_config_data)

func load_or_create_config(path):
	if not _ensure_config_dir_exists():
		print("Could not create config directory")
		return

	var file = File.new()
	if file.file_exists(path) and file.open(path, File.READ) == OK:
		var json = JSON.parse(file.get_as_text())
		file.close()
		if json.error == OK and typeof(json.result) == TYPE_DICTIONARY:
			set_keybind_config_data = json.result
			return
	# fallback on any failure:
	set_keybind_config_data = keybind_config_data.duplicate()
	var keybind_file = _get_keybind_config_file()
	save_config(keybind_file, set_keybind_config_data)

func _ensure_config_dir_exists() -> bool:
	var dir = Directory.new()
	var cfg_dir = _get_config_dir()
	if not dir.dir_exists(cfg_dir):
		return dir.make_dir_recursive(cfg_dir) == OK
	return true


func _on_keybind_changed(action_name: String, title: String, input_event: InputEvent) -> void:
	if action_name == "":
		return

	if input_event is InputEventKey:
		var scancode = input_event.scancode  # Godot 3.x
		print(prefix, "Action Name:", action_name, "Key Scancode:", scancode)

		if keybind_config_data.has(action_name):
			keybind_config_data[action_name] = scancode
			save_config(_get_keybind_config_file(), keybind_config_data)
		else:
			print(prefix, "Action name not found in config: ", action_name)
	else:
		print(prefix, "Input event is not a key event.")

#config stuff 

func _apply_config_to_vars() -> void:
	Use_Full_Rgb = bool(config_data.get("Use_Full_Rgb", true))
	Host_Friendly = bool(config_data.get("Host_Friendly", false))
	Improved_Rainbow_Chalk = bool(config_data.get("Improved_Rainbow_Chalk", true))
	Transparent_Prop_Canvas = bool(config_data.get("Transparent_Prop_Canvas", true))
	Show_Stamps = bool(config_data.get("Show_Stamps", true))
	Autosave = bool(config_data.get("Autosave", true))

func _sync_vars_to_config_data() -> void:
	config_data["Use_Full_Rgb"] = Use_Full_Rgb
	config_data["Host_Friendly"] = Host_Friendly
	config_data["Improved_Rainbow_Chalk"] = Improved_Rainbow_Chalk
	config_data["Transparent_Prop_Canvas"] = Transparent_Prop_Canvas
	config_data["Show_Stamps"] = Show_Stamps
	config_data["Autosave"] = Autosave

func load_or_create_main_config(path: String) -> void:
	if not _ensure_config_dir_exists():
		print("Could not create config directory")
		return

	var defaults = config_data.duplicate(true)

	var file = File.new()
	if file.file_exists(path) and file.open(path, File.READ) == OK:
		var parsed = JSON.parse(file.get_as_text())
		file.close()

		if parsed.error == OK and typeof(parsed.result) == TYPE_DICTIONARY:
			# merge: defaults + file overrides
			config_data = defaults
			for k in parsed.result.keys():
				config_data[k] = parsed.result[k]

			_apply_config_to_vars()
			return

	config_data = defaults
	_sync_vars_to_config_data()
	save_config(path, config_data)
	_apply_config_to_vars()

func save_main_config() -> void:
	_sync_vars_to_config_data()
	save_config(_get_config_file(), config_data)

func set_main_config_and_save(patch: Dictionary) -> void:
	for k in patch.keys():
		config_data[k] = patch[k]
	_apply_config_to_vars()
	save_config(_get_config_file(), config_data)

