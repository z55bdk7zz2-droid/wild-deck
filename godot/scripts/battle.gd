## Battle rules, ported from the web prototype. No UI here: the screen listens to the signals.
## With tree == null (tests) every pause is skipped and the battle runs instantly.
class_name Battle
extends RefCounted

signal floated(u: Unit, text: String, kind: String)  # floating number/label; kind: "", "b", "h", "s", "c"
signal sfx(name: String)
signal shake(u: Unit)
signal lunge(u: Unit)
signal changed
signal banner(text: String)
signal said(text: String)
signal finished(won: bool)

var run: RunState
var P: Unit
var R: RunState
var B: Battle
var tree: SceneTree
var foes: Array = []
var draw_pile: Array = []   # of {"id","u"}; drawn from the back
var hand: Array = []
var disc: Array = []
var exh: Array = []
var energy := 3
var turn := 0
var busy := true
var played := 0
var packed := 0
var uid := 0
var smog_held := 0
var antler_used := false
var antler_now := false
var end_now := false
var over := false
var mul := 1.0        # growth of the card being played (cards from earlier lands hit harder)
var in_card := false
var atks := 0         # attacks played this turn (Alpha's Mark)


func _init(r: RunState, keys: Array, t: SceneTree = null) -> void:
	run = r
	R = r
	P = r.P
	B = self
	tree = t
	for i in keys.size():
		var u := Unit.foe(keys[i], i, Data.FOES[keys[i]])
		if not r.tut:
			u.max_hp = roundi(u.max_hp * float(Data.FOE_HP[r.ch]))
			u.hp = u.max_hp
		u.mi = 0 if (u.boss or u.elite) else r.rnd(u.moves.size())
		foes.append(u)
	for j in r.deck.size():
		draw_pile.append({"id": r.deck[j], "u": j})
	uid = r.deck.size()
	if r.tut:
		draw_pile.reverse()
		var e: Unit = foes[0]
		e.hp = 24
		e.max_hp = 24
		e.mi = 0
		e.moves = [{"nm": "Buzz", "atk": 7}, {"nm": "Buzz", "atk": 6}, {"nm": "Rev Up", "blk": 4}]
	else:
		r.shuffle(draw_pile)
	P.block = 0
	P.s = {}
	if r.has("pinecone"):
		P.s["fer"] = Data.cs(1)


func _wait(sec: float) -> void:
	if tree:
		await tree.create_timer(sec).timeout


# ---- helpers used by generated card code ----
func has(k: String) -> bool:
	return run.has(k)


func fx(u: Unit, text: String, kind := "") -> void:
	floated.emit(u, text, kind)


func rnd(n: int) -> int:
	return run.rnd(n)


func st(u: Unit, k: String) -> int:
	return u.st(k)


func alive() -> Array:
	return foes.filter(func(e): return e.hp > 0)


func big_foe() -> Unit:
	for e in foes:
		if e.boss or e.elite:
			return e
	return null


func pack_b() -> int:
	return P.st("howl") + (1 if has("tooth") else 0)


func smog_in_hand() -> int:
	return hand.filter(func(c): return c.id == "smog").size()


func foe_atk() -> float:
	return 1.0 if run.tut else float(Data.FOE_ATK[run.ch])


func calc(src: Unit, dst: Unit, base) -> int:
	var b := int(base)
	if src != P:
		b = roundi(b * foe_atk())
	var d := b + src.st("fer")
	if src == P and has("claw") and dst.st("exp"):
		d += Data.cs(3)
	if src == P and antler_now:
		d += Data.cs(6)
	if src.key == "baron":
		d += 3 * (smog_held if busy else smog_in_hand())
	if src.st("shk") or src.st("chill"):
		d = floori(d * .75)
	if dst.st("exp"):
		d = floori(d * 1.5)
	return maxi(0, d)


func damage(dst: Unit, d: int, pierce = 0, src: Unit = null) -> void:
	var b := 0 if pierce else mini(dst.block, d)
	dst.block -= b
	var h := d - b
	sfx.emit(("hurt" if dst == P else "hit") if h > 0 else "block")
	var was_alive := dst.hp > 0
	dst.hp = maxi(0, dst.hp - h)
	if was_alive and dst.hp <= 0 and dst != P:
		sfx.emit("ko")
	if dst == P and P.hp <= 0 and has("compass") and not run.compass_used:
		run.compass_used = true
		P.hp = 20
		floated.emit(P, "Compass! 20 HP", "h")
	floated.emit(dst, ("-%d" % h) if h > 0 else "Blocked", "" if h > 0 else "b")
	shake.emit(dst)
	if dst == P and src and P.st("thorns") and src.hp > 0:
		damage(src, P.st("thorns"))


func hit(e: Unit, base, times = 1, pierce = 0) -> void:
	base = roundi(int(base) * mul)
	for i in int(times):
		if e.hp <= 0:
			break
		damage(e, calc(P, e, base), pierce)


func gain_block(n) -> void:
	var v := roundi(int(n) * mul)
	sfx.emit("shield")
	P.block += v
	floated.emit(P, "+%d Block" % v, "b")
	if in_card and has("shell") and v >= Data.cs(10):
		for t in alive():
			damage(t, Data.cs(3))


func heal(n) -> void:
	sfx.emit("heal")
	var h := mini(int(n), P.max_hp - P.hp)
	P.hp += h
	floated.emit(P, "+%d HP" % h, "h")


func apply(u: Unit, k: String, n) -> void:
	if u == P and k in ["dam", "watch", "thorns", "sting", "fer"]:
		n = roundi(int(n) * mul)
	if k != "dam":
		sfx.emit("status")
	u.s[k] = u.st(k) + int(n)
	floated.emit(u, "+%d %s" % [int(n), Data.STAT[k][0]], "c" if k == "chill" else "s")


func draw(n) -> void:
	for i in int(n):
		if hand.size() >= 10:
			break
		if draw_pile.is_empty():
			if disc.is_empty():
				break
			draw_pile = run.shuffle(disc)
			disc = []
		hand.append(draw_pile.pop_back())


func tick(u: Unit) -> void:
	for k in ["shk", "exp", "chill"]:
		if u.s.has(k):
			u.s[k] -= 1
			if u.s[k] <= 0:
				u.s.erase(k)


# run-level helpers that card code may call
func gain_random(r: String) -> void:
	run.gain_random(r)


func up_random() -> void:
	run.up_random()


func random_charm() -> String:
	return run.random_charm()


func gain_charm(k: String) -> void:
	run.gain_charm(k)


# ---- intents ----
func intent_desc(e: Unit) -> String:
	var m: Dictionary = e.move()
	var p: Array = []
	if m.has("atk"):
		p.append("attack for %d%s" % [calc(e, P, m.atk), (" × %d" % int(m.x)) if m.has("x") else ""])
	if m.has("blk"):
		p.append("gain %d Block" % roundi(int(m.blk) * foe_atk()))
	if m.has("ally"):
		p.append("give an ally %d Block" % roundi(int(m.ally) * foe_atk()))
	if m.has("str"):
		p.append("gain %d Ferocity" % int(m.str))
	if m.has("shk"):
		p.append("make you Shaken for %d turn%s" % [int(m.shk), "s" if m.shk > 1 else ""])
	if m.has("exp"):
		p.append("make you Exposed for %d turns" % int(m.exp))
	if m.has("allyStr"):
		p.append("give every enemy %d Ferocity" % int(m.allyStr))
	if m.has("allBlk"):
		p.append("give every enemy %d Block" % roundi(int(m.allBlk) * foe_atk()))
	if m.has("smog"):
		p.append("add %d Smog cards to your deck" % int(m.smog))
	return "%s will use %s: %s." % [e.n, m.nm, ", ".join(p)]


## Incoming damage from all foes' next moves (for the UI and the test bot).
func incoming() -> int:
	var t := 0
	for e in alive():
		var m: Dictionary = e.move()
		if m.has("atk"):
			t += calc(e, P, m.atk) * int(m.get("x", 1))
	return t


# ---- flow ----
func start() -> void:
	await start_turn()


func start_turn() -> void:
	P.block = 0
	energy = 3
	played = 0
	packed = 0
	atks = 0
	turn += 1
	P.s.erase("thorns")
	if has("burr"):
		P.s["thorns"] = Data.cs(2)
	var t1 := turn == 1
	if P.st("dam"):
		gain_block(P.st("dam"))
		P.s.erase("dam")
	if P.st("stash"):
		energy += P.st("stash")
		P.s.erase("stash")
	if P.st("watch"):
		gain_block(P.st("watch"))
	if P.st("mist"):
		for t in alive():
			apply(t, "chill", P.st("mist"))
	if P.st("sting"):
		for t in alive():
			damage(t, P.st("sting"), 0)
		if alive().is_empty():
			busy = true
			changed.emit()
			await _wait(0.9)
			_finish(true)
			return
	if t1 and has("birch"):
		gain_block(Data.cs(8))
	if has("moss"):
		gain_block(Data.cs(2))
	if has("spring") and P.hp < P.max_hp:
		heal(1)
	if t1 and has("acorn"):
		energy += 1
	if t1 and has("feather"):
		for e in foes:
			apply(e, "exp", 1)
	draw(5 + P.st("mig") + (2 if t1 and has("snowshoe") else 0))
	busy = false
	banner.emit("Your Turn")
	sfx.emit("turn")
	changed.emit()
	said.emit("Tap a card to pick it up.")


func can_play(i: int) -> bool:
	if busy or over or i < 0 or i >= hand.size():
		return false
	var d: Dictionary = Data.CARDS[hand[i].id]
	return d.get("c") != null and int(d.c) <= energy


func play(i: int, tgt: Unit = null) -> void:
	if not can_play(i):
		return
	var c: Dictionary = hand[i]
	var d: Dictionary = Data.CARDS[c.id]
	if d.get("tg", 0) and (tgt == null or tgt.hp <= 0):
		var a := alive()
		if a.is_empty():
			return
		tgt = a[0]
	var x := {"first": played == 0, "pack": packed > 0}
	sfx.emit("swing" if d.t == "atk" else "card")
	energy -= int(d.c)
	hand.remove_at(i)
	if d.t == "atk" and has("antler") and not antler_used:
		antler_used = true
		antler_now = true
	mul = Data.card_mul(c.id)
	in_card = true
	GeneratedFx.card(c.id, self, tgt, x)
	mul = 1.0
	in_card = false
	antler_now = false
	if d.t == "atk":
		atks += 1
		if atks == 3 and has("alpha"):
			energy += 1
			floated.emit(P, "+1 Energy", "s")
	played += 1
	if d.get("pack", 0):
		packed += 1
	if d.t == "pwr" or d.get("ex", 0):
		exh.append(c)
	else:
		disc.append(c)
	said.emit("")
	changed.emit()
	if alive().is_empty():
		busy = true
		changed.emit()
		await _wait(0.9)
		_finish(true)
		return
	if P.hp <= 0:
		_finish(false)
		return
	if end_now:
		end_now = false
		await _wait(0.4)
		await end_turn()


func act(e: Unit) -> void:
	var m: Dictionary = e.move()
	if m.has("atk"):
		for i in int(m.get("x", 1)):
			lunge.emit(e)
			await _wait(0.18)
			damage(P, calc(e, P, m.atk), 0, e)
			changed.emit()
			await _wait(0.28)
			if P.hp <= 0 or e.hp <= 0:
				return
	var chill := e.st("chill") > 0
	var fa := foe_atk()
	var cb := func(v): return floori(roundi(int(v) * fa) * .75) if chill else roundi(int(v) * fa)
	if m.has("blk"):
		e.block += cb.call(m.blk)
		floated.emit(e, "+%d Block" % cb.call(m.blk), "b")
	if m.has("ally"):
		var others := alive().filter(func(o): return o != e)
		var a: Unit = others[0] if others.size() else e
		a.block += cb.call(m.ally)
		floated.emit(a, "+%d Block" % cb.call(m.ally), "b")
	if m.has("str"):
		apply(e, "fer", m.str)
	if m.has("shk"):
		apply(P, "shk", m.shk)
	if m.has("exp"):
		apply(P, "exp", m.exp)
	if m.has("allyStr"):
		for a in alive():
			apply(a, "fer", m.allyStr)
	if m.has("allBlk"):
		for a in alive():
			a.block += cb.call(m.allBlk)
			floated.emit(a, "+%d Block" % cb.call(m.allBlk), "b")
	if m.has("smog"):
		for i in int(m.smog):
			disc.append({"id": "smog", "u": uid})
			uid += 1
		floated.emit(P, "+%d Smog" % int(m.smog), "s")
	changed.emit()


func end_turn() -> void:
	if busy or over:
		return
	busy = true
	smog_held = smog_in_hand()
	disc.append_array(hand)
	hand = []
	tick(P)
	said.emit("")
	changed.emit()
	await _wait(0.35)
	for e in foes:
		if e.hp <= 0:
			continue
		e.block = 0
		await act(e)
		if P.hp <= 0:
			await _wait(0.6)
			_finish(false)
			return
		e.mi = (e.mi + 1) % e.moves.size()
		tick(e)
		changed.emit()
		await _wait(0.38)
	if alive().is_empty():
		await _wait(0.6)
		_finish(true)
		return
	await start_turn()


func _finish(won: bool) -> void:
	if over:
		return
	over = true
	busy = true
	finished.emit(won)
