## One run across the chapters: Scout's HP, deck, charms and the current map.
class_name RunState
extends RefCounted

signal charm_gained(k: String)

var P: Unit
var R: RunState      # so generated event code can say g.R
var deck: Array = []
var ch := 0:
	set(v):
		ch = v
		Data.cur_ch = v
var map := {}
var cur := ""
var floor_i := 0
var visited: Array = []
var ev_seen: Array = []
var charms: Array = ["bandana"]
var compass_used := false
var tut := false
var ev := -1
var last_gain := ""
var last_charm := ""
var last_up := ""
var rng := RandomNumberGenerator.new()


func _init() -> void:
	R = self
	Data.cur_ch = 0
	P = Unit.hero()
	rng.randomize()


static func new_run() -> RunState:
	var r := RunState.new()
	r.deck = Data.BIOMES[0].starter.duplicate()
	r.map = r.gen_map(0)
	return r


func biome() -> Dictionary:
	return Data.BIOMES[ch]


func has(k: String) -> bool:
	return charms.has(k)


func rnd(n: int) -> int:
	return rng.randi_range(0, n - 1) if n > 0 else 0


func shuffle(a: Array) -> Array:
	for i in range(a.size() - 1, 0, -1):
		var j := rnd(i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a


# ---- charms and deck changes (also used by generated event code) ----
func random_charm() -> String:
	var left: Array = []
	for k in Data.CHARMS:
		if not Data.CHARMS[k].get("start", 0) and not charms.has(k):
			left.append(k)
	return left[rnd(left.size())] if left.size() else ""


func gain_charm(k: String) -> void:
	charms.append(k)
	if k == "honey":
		P.max_hp += 10
		P.hp += 10
	charm_gained.emit(k)


func pool(r: String) -> Array:
	return Data.POOLS[biome().key][r]


## 70% of offers come from the current land, the rest from lands already visited.
func pool_for(r: String) -> Array:
	var b := ch
	if ch > 0 and rng.randf() < .3:
		b = rnd(ch)
	return Data.POOLS[Data.BIOMES[b].key][r]


## The build the deck leans toward ("fang", "hide" or "") once it has 2+ of one kind.
func lean() -> String:
	var f := 0
	var h := 0
	for id in deck:
		var a := Data.arch(id)
		if a == "fang":
			f += 1
		elif a == "hide":
			h += 1
	if f >= 2 and f > h:
		return "fang"
	if h >= 2 and h > f:
		return "hide"
	return ""


func gain_random(r: String) -> void:
	var p := pool(r)
	var id: String = p[rnd(p.size())]
	deck.append(id)
	last_gain = id


func up_random() -> void:
	var ix: Array = []
	for i in deck.size():
		if Data.can_up(deck[i]):
			ix.append(i)
	if ix.is_empty():
		return
	var i: int = ix[rnd(ix.size())]
	deck[i] = deck[i] + "+"
	last_up = deck[i]


func pick_rarity(elite: bool) -> String:
	var x := rng.randf()
	if elite:
		return "common" if x < .3 else ("uncommon" if x < .8 else "rare")
	return "common" if x < .6 else ("uncommon" if x < .9 else "rare")


func reward_opts(elite: bool) -> Array:
	var out: Array = []
	var n := 4 if has("amber") else 3
	var guard := 0
	while out.size() < n and guard < 60:
		guard += 1
		var p := pool_for(pick_rarity(elite))
		var id: String = p[rnd(p.size())]
		if not out.has(id):
			out.append(id)
	var l := lean()
	if l != "" and not out.any(func(i): return Data.arch(i) == l):
		var cand: Array = (pool("common") + pool("uncommon")).filter(func(i): return Data.arch(i) == l and not out.has(i))
		if cand.size():
			out[out.size() - 1] = cand[rnd(cand.size())]
	return out


func treasure_opts() -> Array:
	var out: Array = []
	var guard := 0
	while out.size() < 3 and guard < 60:
		guard += 1
		var p := pool_for("uncommon" if rng.randf() < .65 else "rare")
		var id: String = p[rnd(p.size())]
		if not out.has(id):
			out.append(id)
	return out


func rest_heal() -> int:
	return roundi(P.max_hp * .3) + (10 if has("salmon") else 0)


func cloud() -> void:
	if has("cloudberry"):
		P.max_hp += 3
		P.hp += 3


# ---- chapters ----
## Before travelling: upgrade 2 random cards. Returns the upgraded ids.
func camp_train() -> Array:
	var ups: Array = []
	for _i in 2:
		last_up = ""
		up_random()
		if last_up != "":
			ups.append(last_up)
	return ups


## Before travelling: 3 uncommon/rare animals from the next land.
func camp_recruit_opts() -> Array:
	var nb: String = Data.BIOMES[ch + 1].key
	var out: Array = []
	var guard := 0
	while out.size() < 3 and guard < 60:
		guard += 1
		var p: Array = Data.POOLS[nb]["uncommon" if rng.randf() < .5 else "rare"]
		var id: String = p[rnd(p.size())]
		if not out.has(id):
			out.append(id)
	return out


## The deck, upgrades and charms carry on; Scout heals to full and gains a little Max HP.
func next_chapter() -> void:
	ch += 1
	P.max_hp += Data.CH_HP
	P.hp = P.max_hp
	map = gen_map(ch)
	cur = ""
	floor_i = 0
	visited = []


func is_last_chapter() -> bool:
	return ch >= Data.BIOMES.size() - 1


# ---- map ----
func fight_for(r: int, c: int) -> Array:
	var tiers: Array = Data.BIOMES[c].fights
	var p: Array = tiers[0 if r < 1 else (1 if r < 4 else 2)]
	return p[rnd(p.size())].duplicate()


func pick_type(r: int) -> String:
	var x := rng.randf()
	var rows := Data.ROWS
	if r == 0:
		return "battle"
	if r == rows - 2:
		return "rest"
	if r == 1:
		return "battle" if x < .6 else "encounter"
	if r == 2:
		return "battle" if x < .4 else ("encounter" if x < .8 else "treasure")
	if r == 3:
		return "battle" if x < .45 else ("rest" if x < .75 else "encounter")
	if r == 4:
		return "treasure" if x < .35 else ("encounter" if x < .65 else "battle")
	return "elite" if x < .5 else "battle"


func gen_map(c: int) -> Dictionary:
	var nodes := {}
	var rows := Data.ROWS
	var cols := Data.COLS
	var bm: Dictionary = Data.BIOMES[c]
	var starts := shuffle([0, 1, 2, 3])
	for p in 4:
		var col: int = starts[p] if p < 3 else rnd(cols)
		for r in rows - 1:
			var k := "%d-%d" % [r, col]
			if not nodes.has(k):
				nodes[k] = {"id": k, "r": r, "c": col, "next": [], "jx": rng.randf() - .5, "jy": rng.randf() - .5}
			var nd: Dictionary = nodes[k]
			if r == rows - 2:
				if not nd.next.has("boss"):
					nd.next.append("boss")
				break
			var nc := clampi(col + rnd(3) - 1, 0, cols - 1)
			var side := "%d-%d" % [r, nc]
			if nc != col and nodes.has(side) and nodes[side].next.has("%d-%d" % [r + 1, col]):
				nc = col  # no crossing paths
			var nk := "%d-%d" % [r + 1, nc]
			if not nd.next.has(nk):
				nd.next.append(nk)
			col = nc
	for nd in nodes.values():
		nd.type = pick_type(nd.r)
		if nd.type == "battle":
			nd.foes = fight_for(nd.r, c)
		if nd.type == "elite":
			nd.foes = (bm.elites[rnd(bm.elites.size())] as Array).duplicate()
	nodes["boss"] = {"id": "boss", "r": rows - 1, "c": (cols - 1) / 2.0, "next": [], "type": "boss",
		"foes": [bm.bosses[rnd(bm.bosses.size())]], "jx": 0.0, "jy": 0.0}
	return nodes


func avail() -> Array:
	if cur != "":
		return map[cur].next
	var out: Array = []
	for nd in map.values():
		if nd.r == 0:
			out.append(nd.id)
	return out


func enter(id: String) -> Dictionary:
	cur = id
	visited.append(id)
	floor_i = int(map[id].r)
	return map[id]


func pick_event() -> int:
	var bk: String = biome().key
	var pool_i: Array = []
	for i in Data.EVENTS.size():
		if Data.EVENTS[i].get("b", "boreal") == bk and not ev_seen.has(i):
			pool_i.append(i)
	if pool_i.is_empty():
		for i in Data.EVENTS.size():
			if Data.EVENTS[i].get("b", "boreal") == bk:
				pool_i.append(i)
	ev = pool_i[rnd(pool_i.size())]
	ev_seen.append(ev)
	return ev


## Runs option k of the current event. Returns "remove" if a card must be removed.
func choose_event(k: int) -> String:
	last_gain = ""
	last_charm = ""
	last_up = ""
	return GeneratedFx.event("%d:%d" % [ev, k], self)


# ---- save ----
const SAVE_PATH := "user://run.json"


func to_dict() -> Dictionary:
	return {"v": 1, "deck": deck, "ch": ch, "map": map, "cur": cur, "floor": floor_i, "visited": visited,
		"ev_seen": ev_seen, "charms": charms, "compass_used": compass_used, "hp": P.hp, "max": P.max_hp}


func save() -> void:
	if tut:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(to_dict()))


static func load_saved() -> RunState:
	if not FileAccess.file_exists(SAVE_PATH):
		return null
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY or int(d.get("v", 0)) != 1:
		return null
	var r := RunState.new()
	r.deck = d.deck
	r.ch = int(d.ch)
	r.map = d.map
	r.cur = d.cur
	r.floor_i = int(d.floor)
	r.visited = d.visited
	r.ev_seen = d.ev_seen.map(func(v): return int(v))
	r.charms = d.charms
	r.compass_used = d.compass_used
	r.P.hp = int(d.hp)
	r.P.max_hp = int(d.max)
	return r


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
