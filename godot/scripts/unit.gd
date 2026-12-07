## A fighter on the battlefield: Scout or one of the machines.
class_name Unit
extends RefCounted

var id := ""
var key := ""        # foe key (sprite name); "scout" for the hero
var n := ""          # display name
var a := ""          # emoji fallback
var hp := 0
var max_hp := 0
var block := 0
var s := {}          # statuses, e.g. {"fer": 2, "chill": 1}
var moves: Array = []
var mi := 0          # index of the next move
var boss := false
var elite := false


static func hero() -> Unit:
	var u := Unit.new()
	u.id = "up"
	u.key = "scout"
	u.n = "Scout"
	u.a = "🐕"
	u.hp = 60
	u.max_hp = 60
	return u


static func foe(k: String, idx: int, f: Dictionary) -> Unit:
	var u := Unit.new()
	u.id = "u%d" % idx
	u.key = k
	u.n = f.n
	u.a = f.get("a", "🤖")
	u.hp = int(f.hp)
	u.max_hp = int(f.hp)
	u.moves = f.moves.duplicate(true)
	u.boss = f.get("boss", 0) == 1
	u.elite = f.get("elite", 0) == 1
	return u


func st(k: String) -> int:
	return int(s.get(k, 0))


func move() -> Dictionary:
	return moves[mi] if moves.size() else {}
