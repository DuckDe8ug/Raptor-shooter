extends Control
## The hangar: spend banked credits on permanent upgrades (tiers) and consumables.
## Buttons refresh after every purchase; the save is written by ShopDB on each buy.

const MAP_SCENE := "res://scenes/level_map.tscn"

var _credits_label: Label
var _buttons := {}        # id -> Button (permanent items and consumables)

func _ready() -> void:
	Music.play_loop("menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ScrollingBackground.new()
	bg.speed = 15.0
	bg.set_biome(2)
	add_child(bg)
	var box := UiKit.menu_root(self, 0.78)
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiKit.label("HANGAR", 36, Config.C_RADAR))
	_credits_label = UiKit.label("", 22, Config.C_CREDIT)
	box.add_child(_credits_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 660)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	list.custom_minimum_size.x = 480
	scroll.add_child(list)
	var last_cat := ""
	var first_button: Button = null
	for it in ShopDB.ITEMS + ShopDB.CONSUMABLES:
		if it["cat"] != last_cat:
			last_cat = it["cat"]
			list.add_child(UiKit.label("— %s —" % last_cat, 16, Config.C_RADAR.darkened(0.1)))
		var b := UiKit.button("", 480)
		b.custom_minimum_size.y = 62
		b.add_theme_font_size_override("font_size", 16)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_buy.bind(it["id"]))
		list.add_child(b)
		_buttons[it["id"]] = b
		if first_button == null:
			first_button = b
	var back := UiKit.button("BACK TO LEVEL MAP")
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file(MAP_SCENE))
	box.add_child(back)
	_refresh()
	first_button.grab_focus.call_deferred()

func _tier_bar(id: String) -> String:
	return "■".repeat(ShopDB.tier(id)) + "□".repeat(ShopDB.max_tier(id) - ShopDB.tier(id))

func _refresh() -> void:
	_credits_label.text = "Bank: %d cr" % GameState.bank
	for id in _buttons:
		var b: Button = _buttons[id]
		var it := ShopDB.item(id)
		if it.has("prices"):
			var price_text := "MAX" if ShopDB.is_maxed(id) else "%d cr" % ShopDB.next_price(id)
			b.text = "%s  %s    [%s]\n%s" % [it["name"], _tier_bar(id), price_text, it["desc"]]
			b.disabled = not ShopDB.can_buy(id)
		else:
			var avail := ShopDB.consumable_available(id)
			b.text = "%s  x%d / %d    [%d cr]\n%s" % [it["name"], ShopDB.stock(id), it["max"], it["price"], it["desc"]]
			b.disabled = not ShopDB.can_buy_consumable(id)
			if id == "bomb" and not avail and GameState.mod("megabomb") == 0:
				b.text = "%s    [needs Mega Bomb Bay]\n%s" % [it["name"], it["desc"]]

func _on_buy(id: String) -> void:
	var ok := ShopDB.buy(id) if ShopDB.item(id).has("prices") else ShopDB.buy_consumable(id)
	if ok:
		Sfx.play("ui_buy", 0)
	_refresh()
