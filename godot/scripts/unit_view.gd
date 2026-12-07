## Scout or a machine on the field: sprite, HP bar, Block, statuses and (for foes) the intent.
class_name UnitView
extends Control

signal tapped(view: UnitView)

const ICON := {"atk": "⚔", "blk": "🛡", "up": "▲", "debuff": "▼", "smog": "☁"}

var unit: Unit
var sprite_size := 200.0
var _sprite: Control
var _bar_fill: Panel
var _bar_text: Label
var _block: PanelContainer
var _block_l: Label
var _stats: HFlowContainer
var _intent: PanelContainer
var _intent_l: Label
var _ring: Panel
var _base_pos := Vector2.ZERO


func setup(u: Unit, sz: float) -> UnitView:
	unit = u
	sprite_size = sz
	var w := maxf(sz, 150.0)
	custom_minimum_size = Vector2(w, sz + 130)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", 4)
	UI.full(v)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)

	_intent = PanelContainer.new()
	var isb := UI.sb(Color("f3e0b4"), UI.WOOD, 3, 12, 2)
	isb.content_margin_left = 10
	isb.content_margin_right = 10
	_intent.add_theme_stylebox_override("panel", isb)
	_intent_l = UI.label("", 26, UI.INK, "title")
	_intent.add_child(_intent_l)
	_intent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_intent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intent.modulate.a = 0 if u.key == "scout" else 1
	v.add_child(_intent)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(w, sz)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(holder)
	_ring = Panel.new()
	_ring.add_theme_stylebox_override("panel", UI.sb(Color(1, .83, .3, .18), Color("ffd34d"), 4, int(sz / 2)))
	_ring.position = Vector2((w - sz) / 2, 0)
	_ring.size = Vector2(sz, sz)
	_ring.visible = false
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_ring)
	var t := UI.sprite(u.key)
	if t:
		var r := UI.fit(t)
		_sprite = r
	else:
		_sprite = UI.label(u.a, int(sz * .55))
	_sprite.position = Vector2((w - sz) / 2, 0)
	_sprite.size = Vector2(sz, sz)
	_sprite.pivot_offset = Vector2(sz / 2, sz)
	holder.add_child(_sprite)

	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", UI.sb(Color("3a1410"), Color("1a0a06"), 3, 10))
	bar.custom_minimum_size = Vector2(minf(w, 190), 26)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	_bar_fill = Panel.new()
	_bar_fill.add_theme_stylebox_override("panel", UI.sb(Color("d23b2a"), Color.TRANSPARENT, 0, 8))
	_bar_fill.position = Vector2(3, 3)
	_bar_fill.size = Vector2(bar.custom_minimum_size.x - 6, 20)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_bar_fill)
	_bar_text = UI.label("", 18, Color.WHITE, "title", 4)
	UI.full(_bar_text)
	bar.add_child(_bar_text)
	_block = PanelContainer.new()
	var bsb := UI.sb(Color("2f7f9e"), Color.WHITE, 3, 16)
	bsb.content_margin_left = 6
	bsb.content_margin_right = 6
	_block.add_theme_stylebox_override("panel", bsb)
	_block_l = UI.label("0", 18, Color.WHITE, "title")
	_block.add_child(_block_l)
	_block.position = Vector2(-14, -4)
	_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_block)

	_stats = HFlowContainer.new()
	_stats.alignment = FlowContainer.ALIGNMENT_CENTER
	_stats.custom_minimum_size = Vector2(w, 0)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_stats)
	var nm := UI.label(u.n, 18, Color.WHITE, "bold", 5)
	v.add_child(nm)
	return self


func refresh(b: Battle) -> void:
	var u := unit
	var bw: float = (_bar_fill.get_parent() as Control).custom_minimum_size.x - 6
	_bar_fill.size.x = maxf(0, bw * u.hp / float(maxi(1, u.max_hp)))
	_bar_text.text = "%d / %d" % [u.hp, u.max_hp]
	_block.visible = u.block > 0
	_block_l.text = str(u.block)
	for c in _stats.get_children():
		c.queue_free()
	for k in u.s:
		var p := PanelContainer.new()
		var s := UI.sb(Color(UI.STAT_COL.get(k, "555555")), Color.TRANSPARENT, 0, 6)
		s.content_margin_left = 6
		s.content_margin_right = 6
		p.add_theme_stylebox_override("panel", s)
		p.add_child(UI.label("%s %d" % [Data.STAT[k][0], u.s[k]], 15, Color.WHITE))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stats.add_child(p)
	if u.key != "scout" and b:
		_intent.visible = u.hp > 0
		_intent_l.text = intent_text(b, u)
		if u.hp <= 0 and modulate.a > .5:
			create_tween().tween_property(self, "modulate:a", 0.0, .5)


static func intent_text(b: Battle, e: Unit) -> String:
	var m: Dictionary = e.move()
	var parts: Array = []
	if m.has("atk"):
		parts.append("%s%d%s" % [ICON.atk, b.calc(e, b.P, m.atk), ("×%d" % int(m.x)) if m.has("x") else ""])
	if m.has("blk") or m.has("ally") or m.has("allBlk"):
		parts.append(ICON.blk)
	if m.has("str") or m.has("allyStr"):
		parts.append(ICON.up)
	if m.has("shk") or m.has("exp"):
		parts.append(ICON.debuff)
	if m.has("smog"):
		parts.append(ICON.smog)
	return " ".join(parts)


func set_target(on: bool) -> void:
	_ring.visible = on


func do_shake() -> void:
	var tw := create_tween()
	var p := _sprite.position
	for dx in [-10, 9, -6, 4, 0]:
		tw.tween_property(_sprite, "position", p + Vector2(dx, 0), .04)
	var f := create_tween()
	_sprite.modulate = Color(1.6, .7, .7)
	f.tween_property(_sprite, "modulate", Color.WHITE, .25)


func do_lunge() -> void:
	var tw := create_tween()
	var p := _sprite.position
	var dir := 1.0 if unit.key == "scout" else -1.0
	tw.tween_property(_sprite, "position", p + Vector2(40 * dir, 0), .1)
	tw.tween_property(_sprite, "position", p, .15)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tapped.emit(self)
