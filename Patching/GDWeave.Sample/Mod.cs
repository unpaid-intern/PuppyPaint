﻿using GDWeave;
using util.LexicalTransformer;

namespace PurplePuppy.PuppyPaint;

public class Mod : IMod
{
	public Mod(IModInterface mi)
	{
		var config = new Config(mi.ReadConfig<ConfigFileSchema>());

		/*
		Template for doing optional patches
		use: PurplePuppy.PuppyPaint.json
		with

		{
		  "transparentCanvasProp": true
		}

				if (config.transparentCanvasProp)
				{
					patches here
				}


		template:

				mi.RegisterScriptMod(
						new TransformationRuleScriptModBuilder()
							.ForMod(mi)
							.Named("Control Patch") // Making sure patching *is* being done
							.Patching("res://Scenes/World/world.gdc")
							.AddRule(
								new TransformationRuleBuilder()
									.Named("Amend default global chat message(s)")
									.Do(Operation.Append)
									.Matching(
										TransformationPatternFactory.CreateGdSnippetPattern(
											"""
											Network._update_chat("Welcome to GLOBAL chat!")
											"""
										)
									)
									.With(
										"""

										Network._update_chat(["Your backpack is starting to smell sorta fishy...", "You're back! Try not to drown this time?", "Listen, can we just be reel for a moment?"][randi() % 3])

										""",
										2
									)
							)
							.Build()
					);
		*/
		mi.RegisterScriptMod(
				new TransformationRuleScriptModBuilder()
					.ForMod(mi)
					.Named("World Prop Canvas Patch")
					.Patching("res://Scenes/World/world.gdc")
					.AddRule(
						new TransformationRuleBuilder()
							.Named("Use override prop canvas scene")
							.Do(Operation.ReplaceAll)
							.Matching(
								TransformationPatternFactory.CreateGdSnippetPattern(
									"""
									"canvas": [preload("res://Scenes/Entities/Props/prop_canvas.tscn"), false, 1],
									"""
								)
							)
							.With(
								"""

								"canvas": [preload("res://mods/PurplePuppy-PuppyPaint/CanvasSceneOverrides/replacement_prop_canvas.tscn"), false, 1],

								""",
								1
							)
					)
					.Build()
			);
		mi.RegisterScriptMod(
				new TransformationRuleScriptModBuilder()
					.ForMod(mi)
					.Named("PlayerData Chalk Notiification Patch")
					.Patching("res://Scenes/Singletons/playerdata.gdc")
					.AddRule(
						new TransformationRuleBuilder()
							.Named("Get rid of annoying drawinng zone notification")
							.Do(Operation.Append)
							.Matching(
								TransformationPatternFactory.CreateGdSnippetPattern(
									"""
									func _send_notification(text, type = 0):
									"""
								)
							)
							.With(
								"""

								if text == "mouse must be on a drawing zone!":
									return

								""",
								1
							)
					)
					.Build()
			);
		mi.RegisterScriptMod(
				new TransformationRuleScriptModBuilder()
					.ForMod(mi)
					.Named("Canvas Scene Patching")
					.Patching("res://Scenes/Entities/ChalkCanvas/chalk_canvas.gdc")
					.AddRule(
						new TransformationRuleBuilder()
							.Named("Add array to collect initial canvas data")
							.Do(Operation.Append)
							.Matching(
								TransformationPatternFactory.CreateGdSnippetPattern(
									"""
									var send_load = []
									"""
								)
							)
							.With(
								"""

								var queued_pixel_array = []

								"""
							)
					)
					.AddRule(
						new TransformationRuleBuilder()
							.Named("Prevent initialization of canvas scene")
							.Do(Operation.Append)
							.Matching(
								TransformationPatternFactory.CreateGdSnippetPattern(
									"""
									func _ready():
									"""
								)
							)
							.With(
								"""

								PlayerData.connect("_chalk_recieve", self, "_queue_array")
								parasitize()
								return

								""",
								1
							)
					)
					.AddRule(
						new TransformationRuleBuilder()
							.Named("Replace tilemap node, and kill it basically")
							.Do(Operation.Append)
							.Matching(
								TransformationPatternFactory.CreateGdSnippetPattern(
									"""
									return final
									"""
								)
							)
							.With(
								"""

								func parasitize():
									$Viewport / TileMap.clear()
									$Viewport / TileMap.visible = false
									$Viewport / TileMap.set_process(false)
									$Viewport / TileMap.set_physics_process(false)
									$Viewport / TileMap.set_process_input(false)
									$Viewport / TileMap.set_process_unhandled_input(false)
									$Viewport / TileMap.set_process_unhandled_key_input(false)
									$GridMap.clear()
									$GridMap.visible = false
									$GridMap.set_process(false)
									$GridMap.set_physics_process(false)
									$Area.set_process(false)
									$Area.set_physics_process(false)
									$MeshInstance.visible = false
									$Area.monitoring = false
									$VisibilityNotifier.visible = false
									$VisibilityNotifier.aabb = AABB(Vector3.ZERO, Vector3.ZERO)
									$Timer.stop()
									$Timer.set_paused(true)
									$Viewport.set_process(false)
									$Viewport.set_physics_process(false)
									canvas_boundry = canvas_size * 10
									canvas_mid = 0
									$Area.scale = Vector3.ONE * canvas_size
									var spawner = get_tree().get_nodes_in_group("CanvasManager")[0]
									var TileMapReplacementSpatial = spawner.spawn_replacement_tilemap(canvas_id)
									TileMapReplacementSpatial.global_transform = global_transform
									TileMapReplacementSpatial.set_vars(canvas_size, canvas_id)
									yield(get_tree().create_timer(0.25), "timeout")
									spawner.load_in_data[canvas_id] = queued_pixel_array.duplicate()
									spawner.apply_load_in_data()
									PlayerData.disconnect("_chalk_recieve", self, "_queue_array")

								func _queue_array(array, id):
									if id != canvas_id: return
									for pd in array:
										queued_pixel_array.append(pd.duplicate(true))

								"""
							)
					)
					.Build()
			);
	}

	public void Dispose()
	{
		// Post-injection cleanup (optional)
	}
}