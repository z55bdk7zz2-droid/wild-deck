## Wild Deck app: screens, battle view, map and menus. Rules live in Battle and RunState.
extends Control

const NODE_INFO := {"battle": ["Battle", "c9452f", "⚔"], "elite": ["Elite", "5a140e", "☠"], "encounter": ["Encounter", "6f9e4c", "🐾"],
	"rest": ["Rest", "e8a43a", "🔥"], "treasure": ["Treasure", "f2c14e", "🎁"], "boss": ["Boss", "2a100c", "👑"]}
const STORE_PATH := "user://settings.json"

var run: RunState
var battle: Battle
var settings := {"sfx": true, "music": true, "seen_intro": false, "seen_tut": false}

# layers
var bg: TextureRect
var safe: MarginContainer       # everything inside the phone's safe area
var screen: Control             # current screen (battle or map)
var overlay: Control            # menus over everything
var coach: PanelContainer       # tutorial bubble

# battle widgets
var hp_label: Label
var floor_label: Label
var deck_label: Label
var charms_row: HBoxContainer
var hero_view: UnitView
var foe_views := {}
var foes_box: HBoxContainer
var msg: Label
var energy_label: Label
var draw_label: Label
var disc_label: Label
var end_btn: Button
var hand_box: Control
var banner_l: Label
var fx_layer: Control
var sel := -1                   # index of the selected card in hand

var tut_i := 0
var tut_then := "title"
var paused := false
var tip: PanelContainer          # keyword help above the hand while a card is picked up
var tip_text: RichTextLabel
var hold_layer: Control          # press-and-hold card help, above every menu


func _ready() -> void:
	# default font for every control without its own font, with emoji/symbol fallbacks (iOS has no system fallback in Godot)
	var th := Theme.new()
	th.default_font = UI.font("bold")
	theme = th
	_load_settings()
	bg = UI.cover(null)
	UI.full(bg)
	add_child(bg)
	safe = MarginContainer.new()
	UI.full(safe)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	fx_layer = Control.new()
	UI.full(fx_layer)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.z_index = 50
	add_child(fx_layer)
	# menus live on their own canvas layer so nothing in the battle (hand cards use z_index) draws over them
	var top_layer := CanvasLayer.new()
	top_layer.layer = 10
	add_child(top_layer)
	overlay = Control.new()
	UI.full(overlay)
	overlay.visible = false
	top_layer.add_child(overlay)
	var hold_cl := CanvasLayer.new()
	hold_cl.layer = 20
	add_child(hold_cl)
	hold_layer = Control.new()
	UI.full(hold_layer)
	hold_layer.visible = false
	hold_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	hold_layer.gui_input.connect(func(e):
		if e is InputEventMouseButton and not e.pressed:
			hold_layer.visible = false)
	hold_cl.add_child(hold_layer)
	CardView.on_hold = card_help
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	_set_bg(0)
	title()


# ---------- platform ----------
func _apply_safe_area() -> void:
	var vp := get_viewport_rect().size
	var win := Vector2(DisplayServer.window_get_size())
	var sa := Rect2(DisplayServer.get_display_safe_area())
	var top := 0.0
	var bottom := 0.0
	if win.x > 0 and sa.size.y > 0 and OS.has_feature("mobile"):
		var k := vp.y / win.y
		top = sa.position.y * k
		bottom = (win.y - sa.end.y) * k
	safe.add_theme_constant_override("margin_top", int(top) + 10)
	safe.add_theme_constant_override("margin_bottom", int(bottom) + 6)
	safe.add_theme_constant_override("margin_left", 10)
	safe.add_theme_constant_override("margin_right", 10)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if run and not run.tut and battle == null:
			run.save()


func _load_settings() -> void:
	if FileAccess.file_exists(STORE_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(STORE_PATH))
		if typeof(d) == TYPE_DICTIONARY:
			settings.merge(d, true)
	Sound.enabled_sfx = settings.sfx
	Sound.set_music_on(settings.music)


func _save_settings() -> void:
	var f := FileAccess.open(STORE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(settings))


func _set_bg(ch: int) -> void:
	bg.texture = UI.tex("res://art/" + Data.BIOMES[ch].bg)


func sfx(k: String) -> void:
	Sound.play(k)


# ---------- overlay (menus) ----------
func ov(build: Callable, dim := true) -> void:
	for c in overlay.get_children():
		c.queue_free()
	overlay.visible = true
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.02, .72 if dim else 0)
	UI.full(shade)
	overlay.add_child(shade)
	var m := MarginContainer.new()
	UI.full(m)
	for s in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(s, 22)
	m.add_theme_constant_override("margin_top", safe.get_theme_constant("margin_top") + 20)
	m.add_theme_constant_override("margin_bottom", safe.get_theme_constant("margin_bottom") + 20)
	overlay.add_child(m)
	var center := CenterContainer.new()
	m.add_child(center)
	var panel := PanelContainer.new()
	var ps := UI.sb(UI.PARCH, UI.WOOD, 5, 22, 10)
	ps.content_margin_left = 26
	ps.content_margin_right = 26
	ps.content_margin_top = 24
	ps.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", ps)
	panel.custom_minimum_size.x = 640
	center.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	build.call(v)
	# keep tall menus scrollable inside the screen; size from the content's minimum size so the
	# panel is never measured before layout (that showed up as an empty box on slower phones)
	var max_h := get_viewport_rect().size.y - m.get_theme_constant("margin_top") - m.get_theme_constant("margin_bottom") - 48
	var fit := func():
		if is_instance_valid(scroll) and is_instance_valid(v):
			scroll.custom_minimum_size = Vector2(588, minf(v.get_combined_minimum_size().y, max_h))
	scroll.custom_minimum_size = Vector2(588, 200)
	v.minimum_size_changed.connect(fit)
	fit.call()
	await get_tree().process_frame
	fit.call()


func close_ov() -> void:
	overlay.visible = false
	for c in overlay.get_children():
		c.queue_free()


func h1(v: Control, t: String, size := 44) -> void:
	var l := UI.label(t, size, Color("7a2a14"), "title")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)


func p(v: Control, t: String, size := 24, color := UI.INK) -> void:
	var l := UI.para(t, size, color)
	v.add_child(l)


func btn(v: Control, t: String, f: Callable, primary := true) -> Button:
	var b := UI.button(t, primary)
	if t.length() > 22:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(func():
		sfx("click")
		f.call())
	v.add_child(b)
	return b


func row(v: Control) -> HFlowContainer:
	var r := HFlowContainer.new()
	r.alignment = FlowContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("h_separation", 14)
	r.add_theme_constant_override("v_separation", 14)
	v.add_child(r)
	return r


func picture(v: Control, path: String, h := 300.0) -> void:
	var t := UI.tex(path)
	if not t:
		return
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", UI.sb(UI.WOOD2, UI.WOOD, 4, 14))
	frame.custom_minimum_size = Vector2(588, h)
	frame.clip_contents = true
	var img := UI.cover(t)
	img.position = Vector2(4, 4)
	img.size = Vector2(580, h - 8)
	frame.add_child(img)
	v.add_child(frame)


func card_row(v: Control, ids: Array, on_pick := Callable(), scale_k := 1.0) -> void:
	var r := row(v)
	for id in ids:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(CardView.W, CardView.H) * scale_k
		var cv := CardView.new().setup(id)
		cv.scale = Vector2(scale_k, scale_k)
		cv.pivot_offset = Vector2.ZERO
		holder.add_child(cv)
		if on_pick.is_valid():
			cv.set_state(true, false)
			cv.tapped.connect(func(_c):
				sfx("click")
				on_pick.call(id))
		else:
			cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(holder)


func charm_line(v: Control, k: String) -> void:
	var c: Dictionary = Data.CHARMS[k]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(UI.label(c.a, 44))
	var tag := ""
	if c.has("arch"):
		tag = " [i](%s build)[/i]" % Data.ARCH_NAME[c.arch]
	var t := UI.rich("[b]%s[/b]\n%s%s" % [c.n, Data.charm_desc(k), tag], 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	v.add_child(h)


## Press and hold any card: its text with grown numbers and every keyword explained.
func card_help(id: String) -> void:
	for c in hold_layer.get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, .55)
	UI.full(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_layer.add_child(dim)
	var cc := CenterContainer.new()
	UI.full(cc)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_layer.add_child(cc)
	var pnl := PanelContainer.new()
	var st := UI.sb(UI.PARCH, Color("6b4423"), 4, 16, 6)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	pnl.add_theme_stylebox_override("panel", st)
	pnl.custom_minimum_size.x = minf(640, get_viewport_rect().size.x - 40)
	pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(pnl)
	var d: Dictionary = Data.CARDS[id]
	var tips := Data.kw_tips(id)
	var t := UI.rich("[b]%s[/b]\n%s\n\n%s\n\n[i]Tap anywhere to close.[/i]" % [d.n, UI.kw(Data.card_text(id)), tips if tips != "" else "No special keywords."], 24)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pnl.add_child(t)
	hold_layer.visible = true


func _update_tip() -> void:
	if tip == null:
		return
	var sc := "" if battle == null or sel < 0 or sel >= battle.hand.size() else String(battle.hand[sel].id)
	var t := Data.kw_tips(sc) if sc != "" else ""
	tip.visible = t != ""
	if t == "":
		return
	tip_text.text = t
	var w := minf(660, get_viewport_rect().size.x - 30)
	tip.size = Vector2(w, 0)
	tip.reset_size()
	tip.size.x = w
	await get_tree().process_frame
	if tip == null or not is_instance_valid(tip):
		return
	tip.global_position = Vector2((get_viewport_rect().size.x - w) / 2, hand_box.global_position.y - tip.size.y - 6)


# ---------- title, story, help ----------
func title() -> void:
	battle = null
	run = null
	Data.cur_ch = 0
	_clear_screen()
	_set_bg(0)
	Sound.mood("calm")
	ov(func(v):
		var logo := UI.tex("res://art/logo.png")
		if logo:
			var l := UI.fit(logo)
			l.custom_minimum_size = Vector2(560, 260)
			v.add_child(l)
		p(v, "The Boreal Forest · The Savannah · The Rainforest · The Ocean", 20, UI.WOOD)
		card_row(v, ["wolf-bite", "grizzly-maul", "moose-charge"], Callable(), .8)
		p(v, "Machines are tearing up the wild. Lead Scout and a pack of animal friends across four lands, from the northern forest to the open ocean.")
		if RunState.has_save():
			btn(v, "Continue run", _continue_run)
			btn(v, "New run", _start_pressed, false)
		else:
			btn(v, "Start run", _start_pressed)
		var r := row(v)
		btn(r, "Tutorial", func(): start_tutorial("title"), false)
		btn(r, "How to play", func(): help(title), false)
		btn(r, "Story", func(): story(0, title), false)
		btn(r, "Settings", func(): settings_menu(title), false))


func _start_pressed() -> void:
	if not settings.seen_intro:
		settings.seen_intro = true
		_save_settings()
		story(0, _start_pressed)
		return
	if not settings.seen_tut:
		ov(func(v):
			h1(v, "First time playing?")
			p(v, "A short guided fight teaches Energy, attacks, Block and enemy intents. It takes about a minute.")
			btn(v, "Play the tutorial", func(): start_tutorial("start"))
			btn(v, "Skip, start the run", func():
				settings.seen_tut = true
				_save_settings()
				new_run(), false)
			p(v, "You can replay it any time from the main menu or the pause menu.", 20, UI.WOOD))
		return
	new_run()


func story(i: int, then: Callable) -> void:
	var s: Array = Data.STORY[i]
	ov(func(v):
		picture(v, "res://art/story/%s.jpg" % s[0], 330)
		h1(v, s[1], 38)
		p(v, s[2])
		var last := i == Data.STORY.size() - 1
		btn(v, "Begin" if last else "Next", func(): then.call() if last else story(i + 1, then))
		if not last:
			btn(v, "Skip", then, false))


func help(back: Callable) -> void:
	ov(func(v):
		h1(v, "How to play")
		for t in [
			"[b]Your turn.[/b] You get 3 Energy and draw 5 cards. A card's cost is in its gold coin. Tap a card to pick it up, then tap an enemy to attack, or tap the card again to play a skill. Tap End Turn when you're done.",
			"[b]Enemy turn.[/b] The bubble over each enemy shows its next move: ⚔ attack, 🛡 Block, ▲ power up, ▼ weaken you. Tap an enemy to read its move.",
			"[b]Block[/b] soaks up damage and disappears at the start of your next turn. Your HP carries over between fights.",
			"[b]The map.[/b] Pick a path one stop at a time: battles, elites, encounters, campfires and treasure, then the boss. At a campfire you heal, upgrade a card, or release (remove) a card.",
			"[b]One long run.[/b] Your deck, upgrades and charms travel with you through all four lands. Each new land heals Scout to full and adds Max HP, but the machines get tougher. Older animals grow stronger to keep up (grown numbers show in green).",
			"[b]Builds.[/b] Most animals lean [b]Fang[/b] (attack: damage, Pack, Ferocity) or [b]Hide[/b] (defense: Block, Thorns, Chill). Once you collect a few of one kind, rewards offer more of it. Skip rewards and release weak cards to keep your deck sharp.",
			"[b]Keywords.[/b] Pick up a card to see what its keywords mean. Press and hold any card to read it anywhere.",
			"[b]Charms[/b] are passive items shown under your HP. Elites and treasure give more."]:
			v.add_child(UI.rich(t, 23))
		btn(v, "Keywords", func(): keywords(back), false)
		btn(v, "Back", back))


func keywords(back: Callable) -> void:
	ov(func(v):
		h1(v, "Keywords")
		for k in Data.KWS:
			v.add_child(UI.rich("[b][color=%s]%s[/color][/b]: %s [i]%s[/i]" % [k[1], k[0], k[2], k[3]], 21))
		btn(v, "Back", back))


func settings_menu(back: Callable) -> void:
	ov(func(v):
		h1(v, "Settings")
		btn(v, "Sound: %s" % ("On" if settings.sfx else "Off"), func():
			settings.sfx = not settings.sfx
			Sound.enabled_sfx = settings.sfx
			_save_settings()
			settings_menu(back), false)
		btn(v, "Music: %s" % ("On" if settings.music else "Off"), func():
			settings.music = not settings.music
			Sound.set_music_on(settings.music)
			_save_settings()
			settings_menu(back), false)
		btn(v, "Replay tutorial", func(): start_tutorial("title"), false)
		btn(v, "Back", back))


# ---------- runs ----------
func new_run() -> void:
	RunState.clear_save()
	run = RunState.new_run()
	run.charm_gained.connect(func(_k): sfx("charm"))
	show_map()


func _continue_run() -> void:
	run = RunState.load_saved()
	if run == null:
		RunState.clear_save()
		title()
		return
	run.charm_gained.connect(func(_k): sfx("charm"))
	show_map()


func _clear_screen() -> void:
	if screen:
		screen.queue_free()
		screen = null
	for c in fx_layer.get_children():
		c.queue_free()
	_tut_close()


# ---------- map ----------
func show_map() -> void:
	battle = null
	close_ov()
	_clear_screen()
	_set_bg(run.ch)
	run.save()
	Sound.mood("calm")
	screen = VBoxContainer.new()
	screen.add_theme_constant_override("separation", 8)
	safe.add_child(screen)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	screen.add_child(top)
	top.add_child(_hp_pill())
	var t := UI.label("Chapter %d\n%s" % [run.ch + 1, run.biome().name], 26, Color.WHITE, "title", 6)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	top.add_child(_deck_button())
	top.add_child(_pause_button())
	screen.add_child(_charm_bar())
	var hint := UI.label("Choose where Scout goes next." if run.cur != "" else "Choose a starting path. Paths only go forward.", 22, Color.WHITE, "bold", 5)
	screen.add_child(hint)
	var mv := MapView.new()
	mv.run = run
	mv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.picked.connect(enter_node)
	screen.add_child(mv)
	var lp := UI.pill()
	screen.add_child(lp)
	var legend := HFlowContainer.new()
	legend.alignment = FlowContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("h_separation", 14)
	lp.add_child(legend)
	for k in NODE_INFO:
		legend.add_child(UI.label("%s %s" % [NODE_INFO[k][2], NODE_INFO[k][0]], 21, UI.INK, "bold"))


func _hp_pill() -> Control:
	var pl := UI.pill()
	var h := HBoxContainer.new()
	h.add_child(UI.label("♥", 26, UI.RED, "title"))
	hp_label = UI.label("%d / %d" % [run.P.hp, run.P.max_hp], 26, UI.INK, "title")
	h.add_child(hp_label)
	pl.add_child(h)
	return pl


func _deck_button() -> Button:
	var b := UI.button("🂠 %d" % run.deck.size(), false, 24)
	b.pressed.connect(func(): pile("Your deck", run.deck, close_ov))
	deck_label = null
	return b


func _pause_button() -> Button:
	var b := UI.button("II", false, 24)
	b.pressed.connect(pause_menu)
	return b


func _charm_bar() -> HBoxContainer:
	charms_row = HBoxContainer.new()
	charms_row.add_theme_constant_override("separation", 4)
	_render_charms()
	return charms_row


func _render_charms() -> void:
	if not charms_row:
		return
	for c in charms_row.get_children():
		c.queue_free()
	for k in run.charms:
		var b := Button.new()
		b.text = Data.CHARMS[k].a
		b.flat = true
		b.add_theme_font_size_override("font_size", 36)
		b.pressed.connect(func(): charm_list())
		charms_row.add_child(b)


func enter_node(id: String) -> void:
	sfx("step")
	var nd := run.enter(id)
	match nd.type:
		"battle", "elite", "boss":
			start_battle(nd.foes)
		"rest":
			rest_screen()
		"treasure":
			treasure()
		"encounter":
			encounter()


# ---------- battle screen ----------
func start_battle(keys: Array) -> void:
	close_ov()
	_clear_screen()
	_set_bg(run.ch)
	battle = Battle.new(run, keys, get_tree())
	var b := battle
	b.changed.connect(_refresh)
	b.floated.connect(_float)
	b.sfx.connect(sfx)
	b.shake.connect(func(u): _view(u).do_shake() if _view(u) else null)
	b.lunge.connect(func(u): _view(u).do_lunge() if _view(u) else null)
	b.banner.connect(_banner)
	b.said.connect(func(t): msg.text = t)
	b.finished.connect(_battle_over)
	_build_battle()
	var big := b.big_foe()
	Sound.mood("boss" if big and big.boss else "battle")
	if big:
		await boss_intro(big)
	await b.start()


func _build_battle() -> void:
	sel = -1
	screen = VBoxContainer.new()
	screen.add_theme_constant_override("separation", 4)
	safe.add_child(screen)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	screen.add_child(top)
	top.add_child(_hp_pill())
	var mid_box := CenterContainer.new()
	mid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(mid_box)
	var fp := UI.pill()
	floor_label = UI.label("%s · Floor %d / %d" % [run.biome().name.replace("The ", ""), run.floor_i + 1, Data.ROWS], 22, UI.INK, "title")
	fp.add_child(floor_label)
	mid_box.add_child(fp)
	top.add_child(_deck_button())
	top.add_child(_pause_button())
	screen.add_child(_charm_bar())

	var field := HBoxContainer.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.alignment = BoxContainer.ALIGNMENT_CENTER
	field.add_theme_constant_override("separation", 6)
	screen.add_child(field)
	var n := battle.foes.size()
	var hero_sz := 250.0 if n == 1 else (210.0 if n == 2 else 160.0)
	hero_view = UnitView.new().setup(run.P, hero_sz)
	hero_view.size_flags_vertical = Control.SIZE_SHRINK_END
	hero_view.tapped.connect(_unit_tapped)
	field.add_child(hero_view)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 10
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_child(spacer)
	foes_box = HBoxContainer.new()
	foes_box.add_theme_constant_override("separation", 0)
	foes_box.alignment = BoxContainer.ALIGNMENT_END
	field.add_child(foes_box)
	foe_views.clear()
	for e in battle.foes:
		var sz := 380.0 if (e.boss or e.elite) else (280.0 if n == 1 else (220.0 if n == 2 else 170.0))
		if n > 1 and (e.boss or e.elite):
			sz = 250.0
		var uv := UnitView.new().setup(e, sz)
		uv.size_flags_vertical = Control.SIZE_SHRINK_END
		uv.tapped.connect(_unit_tapped)
		foes_box.add_child(uv)
		foe_views[e.id] = uv

	msg = UI.label("", 22, Color.WHITE, "bold", 6)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size.y = 32
	screen.add_child(msg)

	var ctrl := HBoxContainer.new()
	ctrl.add_theme_constant_override("separation", 10)
	screen.add_child(ctrl)
	var orb := Panel.new()
	orb.add_theme_stylebox_override("panel", UI.sb(UI.GOLD, Color("5a3510"), 5, 44, 4))
	orb.custom_minimum_size = Vector2(88, 88)
	energy_label = UI.label("3/3", 32, Color("3a2004"), "title")
	UI.full(energy_label)
	orb.add_child(energy_label)
	ctrl.add_child(orb)
	var drawb := UI.button("Draw 0", false, 20)
	drawb.pressed.connect(func(): pile("Draw pile", battle.draw_pile.map(func(c): return c.id), close_ov))
	draw_label = null
	ctrl.add_child(drawb)
	var discb := UI.button("Discard 0", false, 20)
	discb.pressed.connect(func(): pile("Discard pile", battle.disc.map(func(c): return c.id), close_ov))
	ctrl.add_child(discb)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl.add_child(sp)
	end_btn = UI.button("End Turn", true, 30)
	end_btn.add_theme_stylebox_override("normal", _green_sb())
	end_btn.pressed.connect(_end_turn)
	ctrl.add_child(end_btn)
	set_meta("drawb", drawb)
	set_meta("discb", discb)

	hand_box = Control.new()
	hand_box.custom_minimum_size = Vector2(0, CardView.H + 42)
	screen.add_child(hand_box)
	if tip and is_instance_valid(tip):
		tip.queue_free()
	tip = PanelContainer.new()
	var tst := UI.sb(UI.PARCH, Color("6b4423"), 3, 12, 4)
	tst.content_margin_left = 12
	tst.content_margin_right = 12
	tst.content_margin_top = 6
	tst.content_margin_bottom = 6
	tip.add_theme_stylebox_override("panel", tst)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_text = UI.rich("", 20)
	tip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_child(tip_text)
	tip.visible = false
	fx_layer.add_child(tip)
	banner_l = UI.label("", 64, Color.WHITE, "title", 10)
	UI.full(banner_l)
	banner_l.modulate.a = 0
	banner_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(banner_l)
	_refresh()


func _green_sb() -> StyleBoxFlat:
	var s := UI.sb(Color("4f8a3a"), Color("24401a"), 4, 16, 4)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 12
	s.content_margin_bottom = 14
	return s


func _view(u: Unit) -> UnitView:
	if u == run.P:
		return hero_view
	return foe_views.get(u.id)


func _refresh() -> void:
	if battle == null or screen == null:
		return
	var b := battle
	hp_label.text = "%d / %d" % [run.P.hp, run.P.max_hp]
	hero_view.refresh(b)
	for e in b.foes:
		var uv: UnitView = foe_views[e.id]
		uv.refresh(b)
		var sc := _sel_card()
		uv.set_target(not sc.is_empty() and sc.get("tg", 0) and e.hp > 0)
	energy_label.text = "%d/3" % b.energy
	(get_meta("drawb") as Button).text = "Draw %d" % b.draw_pile.size()
	(get_meta("discb") as Button).text = "Discard %d" % b.disc.size()
	end_btn.disabled = b.busy
	_render_hand()
	_render_charms()
	_update_tip()


func _sel_card() -> Dictionary:
	if sel < 0 or battle == null or sel >= battle.hand.size():
		return {}
	return Data.CARDS[battle.hand[sel].id]


func _render_hand() -> void:
	var b := battle
	var old := {}
	for c in hand_box.get_children():
		old[c.get_meta("u")] = c
	var n := b.hand.size()
	var avail_w := hand_box.size.x if hand_box.size.x > 10 else get_viewport_rect().size.x - 20
	avail_w -= 12
	var hs := clampf(avail_w / (mini(maxi(n, 1), 5) * (CardView.W + 2)), 0.72, 1.0)
	var cw := CardView.W * hs
	var step := minf(cw + 3, (avail_w - cw) / maxf(1, n - 1)) if n > 1 else 0.0
	var total := step * (n - 1) + cw
	var x0 := (avail_w - total) / 2 + 6 - CardView.W * (1 - hs) / 2
	var mid := (n - 1) / 2.0
	var keep := {}
	for i in n:
		var c: Dictionary = b.hand[i]
		var cv: CardView = old.get(c.u)
		if cv == null:
			cv = CardView.new().setup(c.id)
			cv.set_meta("u", c.u)
			cv.tapped.connect(_card_tapped)
			hand_box.add_child(cv)
			cv.position = Vector2(-200, 120)
			cv.rotation = -0.4
		keep[c.u] = true
		cv.index = i
		cv.set_state(b.can_play(i), i == sel)
		var off := i - mid
		var base_y := hand_box.custom_minimum_size.y - CardView.H - 24
		var target := Vector2(x0 + i * step, base_y + absf(off) * absf(off) * 2.5 - (34.0 if i == sel else 0.0))
		var tw := cv.create_tween().set_parallel()
		tw.tween_property(cv, "position", target, .22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(cv, "rotation", deg_to_rad(off * (2.0 if n > 6 else 3.0)), .22)
		tw.tween_property(cv, "scale", Vector2.ONE * hs * (1.12 if i == sel else 1.0), .15)
		cv.z_index = 10 if i == sel else i
	for u in old:
		if not keep.has(u):
			var cv: CardView = old[u]
			var tw := cv.create_tween().set_parallel()
			tw.tween_property(cv, "position", cv.position + Vector2(0, -200), .25)
			tw.tween_property(cv, "modulate:a", 0.0, .25)
			tw.chain().tween_callback(cv.queue_free)


func _card_tapped(cv: CardView) -> void:
	var b := battle
	if b == null or b.busy or paused:
		return
	var i := cv.index
	var d: Dictionary = Data.CARDS[b.hand[i].id]
	if d.get("c") == null:
		msg.text = d.d
		return
	if int(d.c) > b.energy:
		msg.text = "Not enough Energy."
		return
	if sel == i:
		if d.get("tg", 0):
			var a := b.alive()
			if a.size() == 1:
				_play(i, a[0])
			else:
				msg.text = "Tap an enemy to target it."
			return
		_play(i, null)
		return
	sel = i
	sfx("click")
	msg.text = ("Tap an enemy to use %s." % d.n if b.alive().size() > 1 else "Tap the enemy, or the card again.") if d.get("tg", 0) else "Tap the card again to play it."
	_refresh()


func _unit_tapped(uv: UnitView) -> void:
	var b := battle
	if b == null or paused:
		return
	var u := uv.unit
	if u != run.P and sel >= 0 and not b.busy:
		var d := _sel_card()
		if u.hp > 0:
			_play(sel, u if d.get("tg", 0) else null)
		return
	if u == run.P:
		if sel >= 0 and not _sel_card().get("tg", 0):
			_play(sel, null)
			return
		var parts: Array = []
		for k in u.s:
			parts.append("%s %d: %s" % [Data.STAT[k][0], u.s[k], String(Data.STAT[k][1]).replace("X", str(u.s[k]))])
		msg.text = " ".join(parts) if parts.size() else "Scout has %d HP and %d Block." % [u.hp, u.block]
	elif u.hp > 0:
		var parts: Array = [b.intent_desc(u)]
		for k in u.s:
			parts.append("%s %d: %s" % [Data.STAT[k][0], u.s[k], String(Data.STAT[k][1]).replace("X", str(u.s[k]))])
		msg.text = " ".join(parts)


func _play(i: int, tgt: Unit) -> void:
	sel = -1
	await battle.play(i, tgt)


func _end_turn() -> void:
	if battle == null or battle.busy:
		return
	sel = -1
	sfx("click")
	await battle.end_turn()


func _float(u: Unit, text: String, kind: String) -> void:
	var uv := _view(u)
	if uv == null:
		return
	var col: Color = {"": Color("ff5a4a"), "b": Color("8fd8ff"), "h": Color("7dff8a"), "s": Color("ffd34d"), "c": Color("9fe0ff")}.get(kind, Color.WHITE)
	var l := UI.label(text, 34, col, "title", 8)
	fx_layer.add_child(l)
	var r := uv.get_global_rect()
	l.position = Vector2(r.position.x + r.size.x / 2 - 60 + randf_range(-20, 20), r.position.y + r.size.y * .35)
	l.size = Vector2(120, 40)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 90, .9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, .9).set_delay(.35)
	tw.chain().tween_callback(l.queue_free)


func _banner(t: String) -> void:
	if banner_l == null:
		return
	banner_l.text = t
	var tw := banner_l.create_tween()
	tw.tween_property(banner_l, "modulate:a", 1.0, .15)
	tw.tween_interval(.6)
	tw.tween_property(banner_l, "modulate:a", 0.0, .3)


func boss_intro(e: Unit) -> void:
	var layer := Control.new()
	UI.full(layer)
	fx_layer.add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, .6)
	UI.full(shade)
	layer.add_child(shade)
	var t := UI.sprite(e.key)
	if t:
		var img := UI.fit(t)
		img.size = Vector2(560, 560)
		img.position = Vector2((get_viewport_rect().size.x - 560) / 2, get_viewport_rect().size.y * .18)
		layer.add_child(img)
	var band := VBoxContainer.new()
	band.position = Vector2(0, get_viewport_rect().size.y * .58)
	band.size = Vector2(get_viewport_rect().size.x, 200)
	band.add_child(UI.label("Boss" if e.boss else "Elite", 26, Color("ffb08a"), "title", 6))
	band.add_child(UI.label(e.n, 56, Color.WHITE, "title", 10))
	var q := UI.label("“%s”" % Data.QUIPS.get(e.key, "You picked the wrong forest."), 26, Color("fff2d0"), "bold", 6)
	band.add_child(q)
	layer.add_child(band)
	sfx("bossin" if e.boss else "elitein")
	layer.modulate.a = 0
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 1.0, .25)
	await get_tree().create_timer(2.3 if e.boss else 1.5).timeout
	tw = layer.create_tween()
	tw.tween_property(layer, "modulate:a", 0.0, .3)
	await tw.finished
	layer.queue_free()


func _battle_over(won: bool) -> void:
	if run.tut:
		if won:
			sfx("fanfare")
			await get_tree().create_timer(.5).timeout
			tut_end(true)
		else:
			_tut_close()
			ov(func(v):
				h1(v, "Close one!")
				p(v, "The bot got lucky. Want to try the tutorial again?")
				btn(v, "Try again", func(): start_tutorial(tut_then))
				btn(v, "Main menu", title, false))
		return
	if won:
		win_battle()
	else:
		lose()


func win_battle() -> void:
	var nd: Dictionary = run.map[run.cur]
	Sound.mood("calm")
	if nd.type == "boss" and not run.is_last_chapter():
		sfx("fanfare")
		chapter_clear()
		return
	if nd.type == "boss":
		sfx("fanfare")
		RunState.clear_save()
		var ends := {"baron": "The Smokestack Baron's chimneys go cold.", "tycoon": "The Timber Tycoon's sawmill grinds to a halt.",
			"titan": "The Thirst Titan's pumps sputter out.", "chairman": "The Blaze Chairman's fires hiss out in the rain.",
			"kraken": "The Petro Kraken sinks with its last barrel of oil. From the north woods to the savannah, the Amazon and the open ocean, the wild is breathing again."}
		ov(func(v):
			h1(v, "The wild is saved!", 50)
			picture(v, "res://art/story/victory-final.jpg", 330)
			p(v, "%s Scout finished with %d HP and a deck of %d cards." % [ends.get(nd.foes[0], ""), run.P.hp, run.deck.size()])
			btn(v, "Play again", new_run)
			btn(v, "Main menu", title, false))
		return
	sfx("win")
	var el: bool = nd.type == "elite"
	var healed := 0
	if run.has("bandana") and run.P.hp < run.P.max_hp:
		healed = mini(Data.cs(5), run.P.max_hp - run.P.hp)
		run.P.hp += healed
	var trained := ""
	if run.has("trail"):
		run.last_up = ""
		run.up_random()
		trained = run.last_up
	var charm := ""
	if el:
		charm = run.random_charm()
		if charm:
			run.gain_charm(charm)
	var opts := run.reward_opts(el)
	ov(func(v):
		h1(v, "Elite defeated!" if el else "Victory!")
		if healed:
			p(v, "🧣 Scout's Bandana: healed %d HP." % healed, 21, UI.WOOD)
		if trained != "":
			p(v, "👃 Scent Trail: %s is upgraded." % Data.CARDS[trained].n, 21, UI.WOOD)
		if charm:
			p(v, "The machine dropped a charm!")
			charm_line(v, charm)
		p(v, "Choose an animal to join your deck, or skip to keep it lean." + (" Elite fights offer rarer animals." if el else ""))
		_build_hint(v, opts)
		card_row(v, opts, func(id):
			run.deck.append(id)
			show_map(), .95)
		btn(v, "Skip", show_map, false))


func lose() -> void:
	RunState.clear_save()
	sfx("lose")
	Sound.mood("calm")
	var names: Array = []
	for e in battle.foes:
		if not names.has(e.n):
			names.append(e.n)
	ov(func(v):
		picture(v, "res://art/scout-overrun.jpg", 330)
		h1(v, "Scout was overrun")
		p(v, "%s got the better of Scout this time. You reached floor %d of %d with %d animals." % [" and ".join(names), run.floor_i + 1, Data.ROWS, run.deck.size()])
		p(v, "The forest still needs you. Try again!", 22, UI.WOOD)
		btn(v, "Try again", new_run)
		btn(v, "Main menu", title, false))


func chapter_clear() -> void:
	var k := run.random_charm()
	if k:
		run.gain_charm(k)
	var b := run.biome()
	var nb: Dictionary = Data.BIOMES[run.ch + 1]
	ov(func(v):
		h1(v, "%s breathes again!" % b.name)
		picture(v, "res://art/story/victory-chapter.jpg", 330)
		p(v, b.get("next", ""))
		p(v, "Scout's whole pack travels on together. In %s your animals grow stronger to match the tougher machines, and local animals will start joining you." % String(nb.name).replace("The ", "the "))
		p(v, "Scout heals to full and gains %d Max HP. You keep your deck, upgrades and charms." % Data.CH_HP, 21, UI.WOOD)
		if k:
			charm_line(v, k)
		h1(v, "Before you travel, pick one", 32)
		btn(v, "Train: upgrade 2 random cards", func():
			sfx("up")
			var ups := run.camp_train()
			ov(func(v2):
				h1(v2, "Training done")
				if ups.is_empty():
					p(v2, "Every card is already upgraded.")
				else:
					card_row(v2, ups, Callable(), .9)
				btn(v2, "Travel to %s" % nb.name, _travel)))
		var rel := btn(v, "Release: remove 2 cards", func(): remove_screen(_travel, 2), false)
		rel.disabled = run.deck.size() <= 5
		btn(v, "Recruit: a rare %s animal" % String(nb.name).replace("The ", ""), func():
			var opts := run.camp_recruit_opts()
			ov(func(v2):
				h1(v2, "A local animal wants to join")
				p(v2, "Pick one. It joins at full strength.")
				card_row(v2, opts, func(id):
					run.deck.append(id)
					_travel(), .95)), false))


func _travel() -> void:
	run.next_chapter()
	sfx("step")
	show_map()


## Reward screens say which offer fits the build you are collecting.
func _build_hint(v: Control, opts: Array) -> void:
	var l := run.lean()
	if l == "":
		return
	var fits: Array = opts.filter(func(i): return Data.arch(i) == l).map(func(i): return Data.CARDS[i].n)
	if fits.size():
		p(v, "Fits your %s build: %s" % [Data.ARCH_NAME[l], ", ".join(fits)], 20, Color(Data.ARCH_COL[l]))


# ---------- map stops ----------
func rest_screen() -> void:
	ov(func(v):
		h1(v, "Campfire")
		v.add_child(UI.label("🔥", 80))
		p(v, "Scout warms up by the fire. Pick one.")
		btn(v, "Heal %d HP" % run.rest_heal(), func():
			sfx("heal")
			run.P.hp = mini(run.P.max_hp, run.P.hp + run.rest_heal())
			run.cloud()
			show_map())
		var up := btn(v, "Upgrade a card", upgrade_screen, false)
		up.disabled = not run.deck.any(func(id): return Data.can_up(id))
		var rel := btn(v, "Release an animal (remove a card)", _rest_release, false)
		rel.disabled = run.deck.size() <= 5)


func _rest_release() -> void:
	remove_screen(_rest_released, 1, rest_screen)


func _rest_released() -> void:
	run.cloud()
	show_map()


func upgrade_screen() -> void:
	ov(func(v):
		h1(v, "Upgrade a card")
		p(v, "Tap an animal to train it. Upgraded cards get a + and a green name.")
		var r := row(v)
		for i in run.deck.size():
			var id: String = run.deck[i]
			if not Data.can_up(id):
				continue
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(CardView.W, CardView.H) * .85
			var cv := CardView.new().setup(id)
			cv.scale = Vector2(.85, .85)
			cv.pivot_offset = Vector2.ZERO
			cv.set_state(true, false)
			var idx := i
			cv.tapped.connect(func(_c): upgrade_preview(idx))
			holder.add_child(cv)
			r.add_child(holder)
		btn(v, "Back", rest_screen, false))


func upgrade_preview(i: int) -> void:
	var id: String = run.deck[i]
	ov(func(v):
		h1(v, "Upgrade %s?" % Data.CARDS[id].n)
		card_row(v, [id, id + "+"], Callable(), .95)
		btn(v, "Upgrade", func():
			sfx("up")
			run.deck[i] = id + "+"
			run.cloud()
			show_map())
		btn(v, "Pick another", upgrade_screen, false))


func treasure() -> void:
	var k := run.random_charm()
	if k:
		run.gain_charm(k)
	var opts := run.treasure_opts()
	ov(func(v):
		h1(v, "Hidden cache!")
		if k:
			p(v, "You found a charm!")
			charm_line(v, k)
		p(v, "Something else is stashed here, too. Choose an animal to join your deck.")
		_build_hint(v, opts)
		card_row(v, opts, func(id):
			run.deck.append(id)
			show_map(), .95)
		btn(v, "Leave it", show_map, false))


func encounter() -> void:
	var i := run.pick_event()
	var ev: Dictionary = Data.EVENTS[i]
	ov(func(v):
		h1(v, ev.t)
		v.add_child(UI.label(ev.a, 80))
		p(v, ev.d)
		for k in ev.o.size():
			var kk: int = k
			btn(v, ev.o[k][0], func(): choose_event(kk), k == 0))


func choose_event(k: int) -> void:
	var ev: Dictionary = Data.EVENTS[run.ev]
	if run.choose_event(k) == "remove":
		remove_screen(show_map)
		return
	ov(func(v):
		h1(v, ev.t)
		p(v, ev.o[k][0] + ".")
		if run.last_gain != "":
			card_row(v, [run.last_gain], Callable(), .9)
			p(v, "%s joined your deck." % Data.CARDS[run.last_gain].n, 21, UI.WOOD)
		if run.last_charm != "":
			charm_line(v, run.last_charm)
		if run.last_up != "":
			card_row(v, [run.last_up], Callable(), .9)
			p(v, "%s is now upgraded." % Data.CARDS[run.last_up].n, 21, UI.WOOD)
		btn(v, "Continue", show_map))


## Remove n cards one at a time, then call done. back (if valid) is a Back button; otherwise "Keep the rest" calls done.
func remove_screen(done: Callable, n := 1, back := Callable()) -> void:
	ov(func(v):
		h1(v, "Free an animal" + (" (%d left)" % n if n > 1 else ""))
		p(v, "Tap a card to set that animal free. It leaves your deck for the rest of the run. A smaller deck draws your best cards more often.")
		var r := row(v)
		for i in run.deck.size():
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(CardView.W, CardView.H) * .85
			var cv := CardView.new().setup(run.deck[i])
			cv.scale = Vector2(.85, .85)
			cv.pivot_offset = Vector2.ZERO
			cv.set_state(true, false)
			var idx := i
			cv.tapped.connect(func(_c):
				run.deck.remove_at(idx)
				if n > 1 and run.deck.size() > 5:
					remove_screen(done, n - 1, back)
				else:
					done.call())
			holder.add_child(cv)
			r.add_child(holder)
		if back.is_valid():
			btn(v, "Back", back, false)
		else:
			btn(v, "Keep the rest", done, false))


# ---------- menus during play ----------
func pile(t: String, ids: Array, back: Callable) -> void:
	var sorted := ids.duplicate()
	sorted.sort_custom(func(a, b): return String(Data.CARDS[a].n) < String(Data.CARDS[b].n))
	ov(func(v):
		h1(v, "%s (%d)" % [t, sorted.size()])
		if sorted.is_empty():
			p(v, "Empty.")
		else:
			card_row(v, sorted, Callable(), .85)
		btn(v, "Close", back))


func charm_list() -> void:
	ov(func(v):
		h1(v, "Your charms")
		for k in run.charms:
			charm_line(v, k)
		p(v, "Elites and treasure caches give new charms.", 21, UI.WOOD)
		btn(v, "Close", close_ov))


func pause_menu() -> void:
	paused = true
	get_tree().paused = false
	ov(func(v):
		h1(v, "Paused")
		btn(v, "Resume", func():
			paused = false
			close_ov())
		btn(v, "How to play", func(): help(pause_menu), false)
		btn(v, "Keywords", func(): keywords(pause_menu), false)
		btn(v, "Tutorial", func():
			paused = false
			if run and not run.tut and battle == null:
				run.save()
			start_tutorial("title"), false)
		btn(v, "Your charms", charm_list, false)
		btn(v, "Settings", func(): settings_menu(pause_menu), false)
		btn(v, "Save and quit", func():
			paused = false
			if run and battle == null:
				run.save()
			title(), false))


# ---------- tutorial ----------
const TUT_HL := {"#foes .unit": "foes", "#en": "energy", "#hand": "hand", "#foes .intent": "foes", "#end": "end", "#helpBtn": "pause"}


func start_tutorial(then: String) -> void:
	paused = false
	tut_then = then
	run = RunState.new()
	run.tut = true
	run.charms = []
	run.deck = Data.TUTDECK.duplicate()
	run.map = run.gen_map(0)
	run.cur = run.map.keys()[0]
	tut_i = 0
	await start_battle(["saw"])
	_tut_show()


func _tut_show() -> void:
	_tut_close()
	if tut_i >= Data.TUT.size() or run == null or not run.tut:
		return
	var s: Dictionary = Data.TUT[tut_i]
	coach = PanelContainer.new()
	var cs := UI.sb(Color("fff6de"), UI.RED, 4, 16, 8)
	cs.content_margin_left = 18
	cs.content_margin_right = 18
	cs.content_margin_top = 12
	cs.content_margin_bottom = 12
	coach.add_theme_stylebox_override("panel", cs)
	coach.position = Vector2(30, safe.get_theme_constant("margin_top") + 150)
	coach.custom_minimum_size = Vector2(get_viewport_rect().size.x - 60, 0)
	var v := VBoxContainer.new()
	coach.add_child(v)
	var hd := UI.label("TUTORIAL %d / %d" % [tut_i + 1, Data.TUT.size()], 18, UI.RED, "bold")
	hd.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(hd)
	var t := UI.para(String(s.t).replace("pause menu", "pause menu (II)"), 23)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(t)
	var r := HBoxContainer.new()
	var skip := UI.button("Skip tutorial", false, 20)
	skip.pressed.connect(func(): tut_end(false))
	r.add_child(skip)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(sp)
	if s.has("wait"):
		r.add_child(UI.label("Your move…", 20, UI.GREEN, "bold"))
	else:
		var nx := UI.button("Next", true, 22)
		nx.pressed.connect(func():
			tut_i += 1
			_tut_show())
		r.add_child(nx)
	v.add_child(r)
	fx_layer.add_child(coach)
	coach.mouse_filter = Control.MOUSE_FILTER_STOP
	if s.has("wait"):
		_tut_wait(tut_i)


## The web tutorial's wait conditions, by step.
func _tut_done(i: int) -> bool:
	var b := battle
	if b == null:
		return false
	match i:
		2:
			return b.played >= 1
		4:
			return run.P.block > 0
		5:
			return b.turn >= 2
		8:
			return b.alive().is_empty()
	return true


func _tut_wait(i: int) -> void:
	while run and run.tut and tut_i == i:
		if _tut_done(i):
			tut_i += 1
			_tut_show()
			return
		await get_tree().create_timer(.25).timeout


func _tut_close() -> void:
	if coach:
		coach.queue_free()
		coach = null


func tut_end(done: bool) -> void:
	_tut_close()
	settings.seen_tut = true
	_save_settings()
	var then := tut_then
	run = null
	battle = null
	_clear_screen()
	if not done:
		if then == "start":
			new_run()
		else:
			title()
		return
	ov(func(v):
		h1(v, "Tutorial complete!")
		p(v, "That's the whole battle loop: spend Energy on animal cards, read the machines' intents, and Block before big hits.")
		p(v, "After each win you'll pick a new animal for your deck, then choose your path across the map.")
		btn(v, "Start a run", new_run)
		btn(v, "Main menu", title, false))
