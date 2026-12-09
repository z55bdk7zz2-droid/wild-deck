## Headless tests: godot --headless --path godot res://tests/tests.tscn
## 1) every card and upgrade runs, 2) every encounter option runs, 3) a bot plays full chapters.
extends Node

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("FAIL: ", what)


func _ready() -> void:
	await test_cards()
	test_events()
	test_map()
	await test_bot_runs(int(OS.get_environment("SIM_RUNS")) if OS.get_environment("SIM_RUNS") else 15)
	print("TESTS DONE, failures: ", fails)
	get_tree().quit(1 if fails else 0)


func test_cards() -> void:
	var n := 0
	for id in Data.CARDS:
		var d: Dictionary = Data.CARDS[id]
		if d.get("c") == null:
			continue
		var r := RunState.new_run()
		var b := Battle.new(r, ["drill", "saw"])
		b.busy = false
		b.energy = 9
		b.hand = [{"id": id, "u": 999}]
		var hp_before := 0
		for e in b.foes:
			hp_before += e.hp
		await b.play(0, b.foes[0])
		check(b.hand.size() >= 0 and (b.disc.size() + b.exh.size()) >= 1 or b.over, "card played: " + id)
		var hp_after := 0
		for e in b.foes:
			hp_after += e.hp
		if d.t == "atk":
			check(hp_after < hp_before, "attack hurts: " + id)
		n += 1
	print("cards ok: ", n)


func test_events() -> void:
	var n := 0
	for i in Data.EVENTS.size():
		for k in Data.EVENTS[i].o.size():
			var r := RunState.new_run()
			r.ch = ["boreal", "savannah", "rainforest", "marine"].find(Data.EVENTS[i].get("b", "boreal"))
			r.ev = i
			var hp := r.P.hp
			var deck_n := r.deck.size()
			var res := r.choose_event(k)
			check(res == "" or res == "remove", "event result %d:%d" % [i, k])
			check(r.P.hp >= 1 and r.P.hp <= r.P.max_hp, "event hp %d:%d" % [i, k])
			n += 1
	print("event options ok: ", n)


func test_map() -> void:
	for c in Data.BIOMES.size():
		var r := RunState.new_run()
		var m := r.gen_map(c)
		check(m.has("boss"), "map has boss")
		for nd in m.values():
			if nd.id != "boss":
				check(nd.next.size() > 0, "node has next " + nd.id)
			if nd.type in ["battle", "elite", "boss"]:
				for k in nd.foes:
					check(Data.FOES.has(k), "foe exists " + k)
	print("maps ok")


## Simple bot: blocks when an attack is coming, otherwise attacks the weakest foe.
func bot_turn(b: Battle) -> void:
	for _g in 30:
		if b.busy or b.over:
			return
		var best := -1
		var need := b.incoming() - b.P.block
		var score := -1.0
		for i in b.hand.size():
			if not b.can_play(i):
				continue
			var d: Dictionary = Data.CARDS[b.hand[i].id]
			var is_blk: bool = d.t != "atk" and String(d.d).contains("Block")
			var s := 0.0
			if d.t == "pwr":
				s = 9
			elif int(d.c) == 0:
				s = 8
			elif need > 0 and is_blk:
				s = 7 + int(d.c)
			elif d.t == "atk":
				s = 5 + int(d.c)
			else:
				s = 1
			if s > score:
				score = s
				best = i
		if best < 0:
			return
		var tg: Unit = null
		for e in b.alive():
			if tg == null or e.hp < tg.hp:
				tg = e
		await b.play(best, tg)


func play_battle(r: RunState, keys: Array) -> bool:
	var b := Battle.new(r, keys)
	var result := {"won": false}
	b.finished.connect(func(w): result.won = w)
	await b.start()
	var turns := 0
	while not b.over and turns < 60:
		turns += 1
		await bot_turn(b)
		if not b.over:
			await b.end_turn()
	return result.won


## Full runs: the deck carries across chapters, like a real player's run.
func test_bot_runs(n: int) -> void:
	var reached := {}
	var wins := 0
	for t in n:
		var r := RunState.new_run()
		var alive := true
		var done := false
		while alive and not done:
			var opts := r.avail()
			if opts.is_empty():
				break
			var nd := r.enter(opts[r.rnd(opts.size())])
			match nd.type:
				"battle", "elite", "boss":
					alive = await play_battle(r, nd.foes)
					if alive and nd.type == "boss":
						if r.is_last_chapter():
							done = true
						else:
							var k0 := r.random_charm()
							if k0:
								r.gain_charm(k0)
							r.camp_train()
							r.next_chapter()
						continue
					if alive:
						if r.has("bandana"):
							r.P.hp = mini(r.P.max_hp, r.P.hp + Data.cs(5))
						if nd.type == "elite":
							var k := r.random_charm()
							if k:
								r.gain_charm(k)
						if r.deck.size() < 24:
							r.deck.append(r.reward_opts(nd.type == "elite")[0])
				"rest":
					r.P.hp = mini(r.P.max_hp, r.P.hp + r.rest_heal())
				"treasure":
					var k := r.random_charm()
					if k:
						r.gain_charm(k)
					r.deck.append(r.treasure_opts()[0])
				"encounter":
					r.pick_event()
					if r.choose_event(0) == "remove" and r.deck.size() > 5:
						r.deck.remove_at(0)
		reached[r.ch + 1] = reached.get(r.ch + 1, 0) + 1
		if done:
			wins += 1
	print("bot full runs: %d, wins %d, ended in chapter: %s" % [n, wins, reached])
	check(reached.size() > 1 or wins > 0, "bot gets past chapter 1 at least once")
