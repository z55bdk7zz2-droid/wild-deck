## The chapter map: paths from the bottom row up to the boss. Tap a glowing stop to go there.
class_name MapView
extends Control

signal picked(id: String)

const COL := {"battle": Color("c9452f"), "elite": Color("5a140e"), "encounter": Color("6f9e4c"), "rest": Color("e8a43a"),
	"treasure": Color("f2c14e"), "boss": Color("2a100c")}
const ICON := {"battle": "⚔", "elite": "☠", "encounter": "🐾", "rest": "🔥", "treasure": "🎁", "boss": "👑"}

var run: RunState
var _buttons := {}
var _t := 0.0


func _ready() -> void:
	resized.connect(_layout)
	call_deferred("_layout")


func _process(delta: float) -> void:
	_t += delta
	for id in run.avail():
		var b: Control = _buttons.get(id)
		if b:
			var k := 1.0 + sin(_t * 5.0) * .07
			b.scale = Vector2(k, k)


func pos(nd: Dictionary) -> Vector2:
	var rows := Data.ROWS
	var cols := Data.COLS
	var pad := 60.0
	var w := size.x - 2 * pad
	var h := size.y - 2 * pad
	var a := float(nd.r) / (rows - 1)
	var b := (float(nd.c) + .5) / cols
	return Vector2(pad + b * w + float(nd.jx) * .5 * w / cols, size.y - pad - a * h + float(nd.jy) * .3 * h / (rows - 1))


func _layout() -> void:
	if run == null or size.x < 10:
		return
	for c in get_children():
		c.queue_free()
	_buttons.clear()
	var av := run.avail()
	for nd in run.map.values():
		var r := 50.0 if nd.type == "boss" else 36.0
		var b := Button.new()
		b.text = ICON[nd.type]
		b.add_theme_font_size_override("font_size", int(r * 1.1))
		var state := "done" if run.visited.has(nd.id) else ("avail" if av.has(nd.id) else "locked")
		var col: Color = COL[nd.type]
		if state == "locked":
			col = col.lerp(Color(.45, .42, .4), .55)
		var s := UI.sb(col, Color("ffd34d") if state == "avail" else Color("f6e6c2"), 5 if state == "avail" else 3, int(r), 3)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, s)
		b.size = Vector2(r * 2, r * 2)
		b.pivot_offset = Vector2(r, r)
		b.position = pos(nd) - Vector2(r, r)
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = state != "avail"
		b.modulate = Color(1, 1, 1, .55) if state == "done" else Color.WHITE
		var id: String = nd.id
		b.pressed.connect(func(): picked.emit(id))
		add_child(b)
		_buttons[id] = b
	if run.cur != "":
		var face := UI.tex("res://art/scout-face.jpg")
		if face:
			var holder := Panel.new()
			holder.add_theme_stylebox_override("panel", UI.sb(Color("ffd34d"), UI.WOOD, 3, 26))
			holder.size = Vector2(52, 52)
			holder.clip_contents = true
			holder.position = pos(run.map[run.cur]) - Vector2(26, 96)
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var img := UI.cover(face)
			img.position = Vector2(4, 4)
			img.size = Vector2(44, 44)
			holder.add_child(img)
			add_child(holder)
	queue_redraw()


func _draw() -> void:
	if run == null:
		return
	var av := run.avail()
	for nd in run.map.values():
		for id in nd.next:
			var a := pos(nd)
			var b := pos(run.map[id])
			var walked: bool = run.visited.has(nd.id) and run.visited.has(id)
			var nxt: bool = nd.id == run.cur and av.has(id)
			var col := Color("ffd34d") if nxt else (Color("f6e6c2") if walked else Color(1, 1, 1, .45))
			_dashed(a, b, col, 7.0 if (walked or nxt) else 5.0)


func _dashed(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var d := b - a
	var n := int(d.length() / 18.0)
	for i in n:
		if i % 2 == 0:
			draw_line(a + d * (float(i) / n), a + d * (float(i + 1) / n), col, w, true)
