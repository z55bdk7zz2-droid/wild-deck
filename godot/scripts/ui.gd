## Shared look: colors, fonts and widget builders (matches the web prototype).
class_name UI
extends RefCounted

const INK := Color("2a1d12")
const PARCH := Color("f8ecd0")
const PARCH2 := Color("ead6a8")
const WOOD := Color("6b4423")
const WOOD2 := Color("3b2412")
const RED := Color("c9452f")
const GREEN := Color("6f9e4c")
const GOLD := Color("f5a623")
const TYPE_COL := {"atk": Color("b8402c"), "skl": Color("2f7f9e"), "pwr": Color("8c5bb8"), "cur": Color("5b5e66")}
const TYPE_NAME := {"atk": "Attack", "skl": "Skill", "pwr": "Power", "cur": "Status"}
const STAT_COL := {"fer": "c4452f", "shk": "7a7d3a", "exp": "a0527a", "chill": "3a8fc4", "thorns": "6b5a2e",
	"dam": "8a6a3e", "howl": "5a4a8a", "mig": "3e7a5a", "stash": "a0782e", "watch": "a07a2e", "mist": "3a6fc4", "sting": "8a4fc4"}
const KEYWORDS := ["Block", "Exposed", "Shaken", "Chill", "Ferocity", "Thorns", "Release", "Pack", "Pounce", "Unplayable"]

static var _fonts := {}


static func font(kind: String) -> Font:
	if not _fonts.has(kind):
		var path: String = {"title": "res://fonts/lilita-one-latin-400-normal.woff2",
			"bold": "res://fonts/nunito-latin-900-normal.woff2", "body": "res://fonts/nunito-latin-700-normal.woff2"}[kind]
		var f: FontFile = load(path)
		f.fallbacks = [load("res://fonts/symbols.ttf"), load("res://fonts/NotoColorEmoji.ttf")]
		_fonts[kind] = f
	return _fonts[kind]


static func sb(bg: Color, border := Color.TRANSPARENT, bw := 0, radius := 12, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	if shadow:
		s.shadow_color = Color(0, 0, 0, .45)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * .5)
	s.anti_aliasing = true
	return s


static func label(text: String, size := 26, color := INK, kind := "bold", outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .85))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func para(text: String, size := 26, color := INK) -> Label:
	var l := label(text, size, color, "body")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 100
	return l


static func rich(bbcode: String, size := 24, color := INK) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_theme_font_override("normal_font", font("body"))
	r.add_theme_font_override("bold_font", font("bold"))
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", color)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.text = bbcode
	return r


static func kw(text: String, color := "8a3a12") -> String:
	var t := text
	for k in KEYWORDS:
		t = t.replace(k, "[b][color=#%s]%s[/color][/b]" % [color, k])
	return t


static func button(text: String, primary := true, size := 30) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font("title"))
	b.add_theme_font_size_override("font_size", size)
	var bg := RED if primary else PARCH
	var fg := Color.WHITE if primary else INK
	var bd := Color("7a1f12") if primary else WOOD
	for st in ["normal", "hover", "focus"]:
		var s := sb(bg, bd, 4, 16, 4)
		s.content_margin_left = 26
		s.content_margin_right = 26
		s.content_margin_top = 12
		s.content_margin_bottom = 14
		b.add_theme_stylebox_override(st, s)
	var p := sb(bg.darkened(.15), bd, 4, 16, 1)
	p.content_margin_left = 26
	p.content_margin_right = 26
	p.content_margin_top = 14
	p.content_margin_bottom = 12
	b.add_theme_stylebox_override("pressed", p)
	var d := sb(Color(.55, .5, .45), Color(.35, .3, .25), 4, 16)
	d.content_margin_left = 26
	d.content_margin_right = 26
	d.content_margin_top = 12
	d.content_margin_bottom = 14
	b.add_theme_stylebox_override("disabled", d)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	b.focus_mode = Control.FOCUS_NONE
	return b


static func pill(text := "") -> PanelContainer:
	var p := PanelContainer.new()
	var s := sb(Color("f3e0b4"), WOOD, 4, 40, 3)
	s.content_margin_left = 14
	s.content_margin_right = 16
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	if text != "":
		p.add_child(label(text, 26, INK, "title"))
	return p


static func tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


static func card_art(id: String) -> Texture2D:
	return tex("res://art/%s.jpg" % id) if Data.ART.has(id) else null


static func sprite(key: String) -> Texture2D:
	return tex("res://art/sprites/%s.png" % key) if Data.SPRITES.has(key) else null


## Image that fills its box, cropping the overflow (CSS object-fit: cover).
static func cover(t: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func fit(t: Texture2D) -> TextureRect:
	var r := cover(t)
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return r


static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c
