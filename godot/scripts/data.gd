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
