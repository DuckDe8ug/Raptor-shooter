class_name UiKit
extends RefCounted
## Tiny helpers for building menus in code (keeps overlay scripts short).

static func label(text: String, size: int = 24, color: Color = Config.C_UI) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, width: float = 380.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 54)
	b.add_theme_font_size_override("font_size", 22)
	return b

## Adds a dimmed full-screen backdrop plus a centered VBox to `parent`; returns the VBox.
static func menu_root(parent: Node, dim: float = 0.7) -> VBoxContainer:
	var rect := ColorRect.new()
	rect.color = Color(0, 0.02, 0.04, dim)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(rect)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	return box
