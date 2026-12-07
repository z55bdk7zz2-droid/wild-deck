## Placeholder main screen until the UI stage lands.
extends Control


func _ready() -> void:
	var l := Label.new()
	l.text = "Wild Deck\n%d cards loaded" % Data.CARDS.size()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_CENTER)
	add_child(l)
