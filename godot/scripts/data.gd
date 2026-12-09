## Autoload "Data": all game content, exported from the web prototype.
extends Node

var raw := {}
var CARDS := {}
var FOES := {}
var CHARMS := {}
var STAT := {}
var BIOMES: Array = []
var EVENTS: Array = []
var STORY: Array = []
var KWS: Array = []
var QUIPS := {}
var TUT: Array = []
var TUTDECK: Array = []
var ART := {}
var SPRITES := {}
var POOLS := {}
var ROWS := 8
var COLS := 4
## One run across all chapters: card numbers grow with the chapter, enemies get tougher.
var SCALE: Array = [1.0, 1.5, 2.0, 2.5]
var FOE_HP: Array = [1.0, 1.0, 1.0, 1.0]
var FOE_ATK: Array = [1.0, 1.0, 1.0, 1.0]
var CH_HP := 20
## The chapter the player is in now (cards show grown numbers for it). Set by RunState.
var cur_ch := 0
const ARCH_NAME := {"fang": "Fang", "hide": "Hide"}
const ARCH_COL := {"fang": "c4452f", "hide": "2f7090"}
const CH_SCALED_CHARMS := ["bandana", "birch", "pinecone", "moss", "antler", "claw", "shell", "burr"]


func _init() -> void:
	var f := FileAccess.open("res://data/game_data.json", FileAccess.READ)
	raw = JSON.parse_string(f.get_as_text())
	CARDS = raw.CARDS
	for k in raw.UP:
		var c: Dictionary = CARDS[k].duplicate()
		c.merge(raw.UP[k], true)
		c.n = CARDS[k].n + "+"
		c.up = 1
		c.base = k
		CARDS[k + "+"] = c
	FOES = raw.FOES
	CHARMS = raw.CHARMS
	STAT = raw.STAT
	BIOMES = raw.BIOMES
	EVENTS = raw.EVENTS
	STORY = raw.STORY
	KWS = raw.KWS
	QUIPS = raw.QUIPS
	TUT = raw.TUT
	TUTDECK = raw.TUTDECK
	ROWS = int(raw.ROWS)
	SCALE = raw.get("SCALE", SCALE)
	FOE_HP = raw.get("FOE_HP", FOE_HP)
	FOE_ATK = raw.get("FOE_ATK", FOE_ATK)
	CH_HP = int(raw.get("CH_HP", CH_HP))
	COLS = int(raw.COLS)
	for id in raw.ART:
		ART[id] = true
	for id in raw.SPRITES:
		SPRITES[id] = true
	for b in BIOMES:
		POOLS[b.key] = {"common": [], "uncommon": [], "rare": []}
	for id in CARDS:
		var c: Dictionary = CARDS[id]
		if c.get("up", 0):
			continue
		var pool: Dictionary = POOLS.get(c.get("b", "boreal"), {})
		if pool.has(c.r):
			pool[c.r].append(id)


func card(id: String) -> Dictionary:
	return CARDS[id]


func base_id(id: String) -> String:
	return CARDS[id].get("base", id)


func can_up(id: String) -> bool:
	return not CARDS[id].get("up", 0) and CARDS.has(id + "+")


func biome_index(id: String) -> int:
	var b: String = CARDS[id].get("b", "boreal")
	for i in BIOMES.size():
		if BIOMES[i].key == b:
			return i
	return 0


func ch_scale() -> float:
	return float(SCALE[cur_ch])


## Cards from earlier lands grow to keep up with the current chapter.
func card_mul(id: String) -> float:
	if CARDS[id].t == "cur":
		return 1.0
	return float(SCALE[cur_ch]) / float(SCALE[biome_index(id)])


## Charm and chapter numbers: round(n * chapter scale).
func cs(n: float) -> int:
	return roundi(n * ch_scale())


var _num_re: RegEx


## Card text with grown numbers shown in green (bbcode).
func scale_desc(d: String, m: float) -> String:
	if is_equal_approx(m, 1.0):
		return d
	if _num_re == null:
		_num_re = RegEx.create_from_string("\\b(Deal|deal|Gain|gain|Thorns|Ferocity) (\\d+)\\b(?! Energy)")
	var out := ""
	var last := 0
	for mt in _num_re.search_all(d):
		out += d.substr(last, mt.get_start() - last)
		out += "%s [color=#1f6e2a][b]%d[/b][/color]" % [mt.get_string(1), roundi(float(mt.get_string(2)) * m)]
		last = mt.get_end()
	return out + d.substr(last)


func card_text(id: String) -> String:
	return scale_desc(CARDS[id].d, card_mul(id))


## Build direction of a card: "fang" (attack), "hide" (defense) or "".
func arch(id: String) -> String:
	var d: Dictionary = CARDS[base_id(id)]
	if d.r in ["starter", "signature", "status"] or d.t == "cur":
		return ""
	var t: String = d.d
	if d.t == "atk" or t.contains("Ferocity") or t.contains("Pack cards"):
		return "fang"
	for k in ["Block", "Chill", "Shaken", "Thorns"]:
		if t.contains(k):
			return "hide"
	return ""


func charm_desc(k: String) -> String:
	var d: String = CHARMS[k].d
	if not CH_SCALED_CHARMS.has(k) or is_equal_approx(ch_scale(), 1.0):
		return d
	var re := RegEx.create_from_string("\\d+")
	var mt := re.search(d)
	if mt == null:
		return d
	return d.substr(0, mt.get_start()) + str(cs(float(mt.get_string()))) + d.substr(mt.get_end())


## Keyword help for one card (bbcode lines), shown when a card is picked up or held.
func kw_tips(id: String) -> String:
	var d: Dictionary = CARDS[id]
	var t: String = d.d
	var out: Array = []
	for k in KWS:
		var n: String = k[0]
		var hit := false
		match n:
			"Pack":
				hit = bool(d.get("pack", 0))
			"Release":
				hit = bool(d.get("ex", 0))
			"Power":
				hit = d.t == "pwr"
			"Smog":
				hit = base_id(id) == "smog"
			_:
				hit = RegEx.create_from_string("\\b" + n + "\\b").search(t) != null
		if hit:
			out.append("[b][color=#%s]%s[/color][/b]: %s" % [String(k[1]).trim_prefix("#"), n, String(k[2]).replace("X", "N")])
	var m := card_mul(id)
	if m > 1.0:
		out.append("[b][color=#1f6e2a]Grown[/color][/b]: this animal is from an earlier chapter. Its numbers grew ×%s to keep up." % String.num(m, 2))
	var a := arch(id)
	if a != "":
		out.append("[b][color=#%s]%s[/color][/b]: %s" % [ARCH_COL[a], ARCH_NAME[a], "Attack build: damage, Pack, Ferocity." if a == "fang" else "Defense build: Block, Thorns, Chill, Shaken."])
	return "\n".join(out)
