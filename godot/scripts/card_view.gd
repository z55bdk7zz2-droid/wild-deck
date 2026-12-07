## One card, drawn like the web prototype's cards. Base size 160 x 240.
class_name CardView
extends Control

signal tapped(view: CardView)

const W := 160.0
const H := 240.0

var id := ""
var index := -1
var playable := true
var selected := false
var _glow: Panel


func setup(card_id: String) -> CardView:
	id = card_id
	var d: Dictionary = Data.CARDS[id]
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	pivot_offset = Vector2(W / 2, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var t: String = d.t

	_glow = Panel.new()
	_glow.add_theme_stylebox_override("panel", UI.sb(Color.TRANSPARENT, Color("5fd0ff"), 5, 16))
	_glow.position = Vector2(-5, -5)
	_glow.size = Vector2(W + 10, H + 10)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.visible = false
	add_child(_glow)

	var body := Panel.new()
	var bg := Color("b8bcc4") if t == "cur" else UI.PARCH
	body.add_theme_stylebox_override("panel", UI.sb(bg, UI.TYPE_COL[t].darkened(.1), 4, 12, 5))
	body.size = Vector2(W, H)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)

	var long: bool = String(d.d).length() > 36
	var name_l := UI.label(d.n, 19 if String(d.n).length() < 14 else 16, Color("2a8a2a") if d.get("up", 0) else Color("3a2410"), "title")
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.position = Vector2(30, 4)
	name_l.size = Vector2(W - 36, 44)
	name_l.add_theme_constant_override("line_spacing", -6)
	body.add_child(name_l)

	var art_h := 92.0 if long else 108.0
	var frame := Panel.new()
	var rc: Color = {"uncommon": Color("2f7fb0"), "rare": Color("d9a628")}.get(d.r, Color("6b4a28"))
	frame.add_theme_stylebox_override("panel", UI.sb(Color("cfe0e8"), rc, 3, 8))
	frame.position = Vector2(8, 48)
	frame.size = Vector2(W - 16, art_h)
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(frame)
	var art := UI.card_art(Data.base_id(id))
	if art:
		var img := UI.cover(art)
		img.position = Vector2(3, 3)
		img.size = frame.size - Vector2(6, 6)
		frame.add_child(img)
	else:
		var em := UI.label(d.a, 54)
		UI.full(em)
		frame.add_child(em)

	var tx := UI.rich("[center]%s[/center]" % UI.kw(d.d), 15 if long else 17, Color("3a2410"))
	tx.position = Vector2(8, 48 + art_h + 4)
	tx.size = Vector2(W - 16, H - (48 + art_h + 4) - 26)
	tx.fit_content = false
	tx.add_theme_constant_override("line_separation", -2)
	body.add_child(tx)

	var ty := PanelContainer.new()
	var tys := UI.sb(UI.TYPE_COL[t], Color.TRANSPARENT, 0, 5)
	tys.content_margin_left = 8
	tys.content_margin_right = 8
	ty.add_theme_stylebox_override("panel", tys)
	ty.add_child(UI.label(UI.TYPE_NAME[t] + (" · Pack" if d.get("pack", 0) else ""), 13, Color.WHITE))
	ty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(ty)
	ty.position = Vector2(W / 2 - 40, H - 24)
	ty.resized.connect(func(): ty.position.x = (W - ty.size.x) / 2)

	if d.get("c") != null:
		var cost := Panel.new()
		cost.add_theme_stylebox_override("panel", UI.sb(UI.GOLD, Color("5a3510"), 3, 22, 2))
		cost.position = Vector2(-10, -10)
		cost.size = Vector2(42, 42)
		cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cl := UI.label(str(int(d.c)), 26, Color("3a2004"), "title")
		UI.full(cl)
		cost.add_child(cl)
		add_child(cost)
	return self


func set_state(can_play: bool, is_sel: bool) -> void:
	playable = can_play
	selected = is_sel
	_glow.visible = can_play
	_glow.add_theme_stylebox_override("panel", UI.sb(Color.TRANSPARENT, Color("ffd34d") if is_sel else Color("5fd0ff"), 5, 16))
	modulate = Color.WHITE if can_play else Color(.72, .7, .68)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tapped.emit(self)
