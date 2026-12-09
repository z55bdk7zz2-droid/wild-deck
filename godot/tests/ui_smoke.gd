## Drives the real UI through every screen and saves screenshots (needs a renderer, e.g. xvfb + gl_compatibility).
## SHOT_DIR=/path godot --path godot --rendering-method gl_compatibility res://tests/ui_smoke.tscn
extends Node

var main: Control
var dir := ""
var n := 0


func _ready() -> void:
	dir = OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	DisplayServer.window_set_size(Vector2i(720, 1560))
	for f in ["user://run.json", "user://settings.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await wait(1.0)
	await shot("title")
	main._start_pressed()            # first time: story
	await wait(.6)
	await shot("story")
	main.settings.seen_intro = true
	main._start_pressed()            # tutorial offer
	await wait(.5)
	await shot("tutorial-offer")
	main.start_tutorial("title")
	await wait(1.5)
	await shot("tutorial-1")
	main.title()
	await wait(.3)
	main.settings.seen_tut = true
	main.new_run()
	await wait(.8)
	await shot("map")
	# first battle
	var first: String = main.run.avail()[0]
	main.enter_node(first)
	await wait(2.0)
	await shot("battle")
	var b: Battle = main.battle
	if b and b.hand.size():
		main._card_tapped(main.hand_box.get_child(0))
		await wait(.4)
		await shot("battle-selected")
	# win the fight quickly
	var turns := 0
	while main.battle and not main.battle.over and turns < 30:
		turns += 1
		await bot_turn(main.battle)
		await wait(.3)
		if main.battle and not main.battle.over:
			await main._end_turn()
			await wait(.3)
	await wait(1.5)
	await shot("after-battle")
	for f in [["pause", main.pause_menu], ["help", func(): main.help(main.close_ov)], ["keywords", func(): main.keywords(main.close_ov)],
			["settings", func(): main.settings_menu(main.close_ov)], ["deck", func(): main.pile("Your deck", main.run.deck, main.close_ov)],
			["charms", main.charm_list], ["rest", main.rest_screen], ["upgrade", main.upgrade_screen], ["treasure", main.treasure],
			["encounter", main.encounter], ["chapter-clear", main.chapter_clear]]:
		f[1].call()
		await wait(.5)
		await shot(f[0])
	main.card_help("wolf-bite")
	await wait(.4)
	await shot("card-help")
	main.hold_layer.visible = false
	main.run.next_chapter()
	main.run.next_chapter()
	main.pile("Your deck", main.run.deck, main.close_ov)
	await wait(.5)
	await shot("deck-grown-ch3")
	main.show_map()
	await wait(.5)
	await shot("map-2")
	# a boss fight intro and screen
	main.start_battle(["kraken"])
	await wait(.8)
	await shot("boss-intro")
	await wait(2.5)
	await shot("boss-battle")
	main.start_battle(["trawler", "barge", "slick"])
	await wait(1.5)
	await shot("three-foes")
	print("UI SMOKE DONE, shots: ", n)
	get_tree().quit(0)


func bot_turn(b: Battle) -> void:
	for _g in 12:
		if b.busy or b.over:
			return
		var best := -1
		for i in b.hand.size():
			if b.can_play(i):
				best = i
				break
		if best < 0:
			return
		await b.play(best, b.alive()[0] if b.alive().size() else null)
		await wait(.15)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	n += 1
	img.save_png("%s/%02d-%s.png" % [dir, n, name])
