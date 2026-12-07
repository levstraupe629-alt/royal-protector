extends Control

const PROGRESS_FILE := "user://progress.cfg"

var crystals_label: Label
var crystals_icon: TextureRect
var crystal_texture: Texture2D
var scroll_container: ScrollContainer
var items_container: HBoxContainer
var btn_back: Button
var btn_left: Button
var btn_right: Button
var message_label: Label

var shop_characters: Array[Dictionary] = []


func _ready() -> void:
	get_tree().set_meta("crystals", _load_crystals())

	if ResourceLoader.exists("res://crystal_icon.png"):
		crystal_texture = load("res://crystal_icon.png") as Texture2D
	else:
		push_warning("Не найден res://crystal_icon.png")

	_init_shop_characters()
	_load_shop_progress()
	_build_ui()
	_refresh_ui()


func _init_shop_characters() -> void:
	shop_characters = [
		{
			"id": "char_mage",
			"title": "Маг",
			"description": "Наносит урон по площади. Эффективен против скоплений врагов.",
			"price": 120,
			"icon": "res://mage_profile.png",
			"owned": false
		},
		{
			"id": "char_knight",
			"title": "Рыцарь",
			"description": "Стандартный урон и скорость атаки. Надёжный универсальный боец.",
			"price": 90,
			"icon": "res://knight_profile.png",
			"owned": false
		},
		{
			"id": "char_crossbowman",
			"title": "Арбалетчик\n(Ван Хельсинг)",
			"description": "Небольшой урон за выстрел, но очень высокая скорость стрельбы.",
			"price": 110,
			"icon": "res://crossbowman_profile.png",
			"owned": false
		},
		{
			"id": "char_assassin",
			"title": "Ассасин",
			"description": "Хороший урон и быстрая атака. Удар сзади наносит x2 урон!",
			"price": 150,
			"icon": "res://assassin_profile.png",
			"owned": false
		}
	]


func _load_crystals() -> int:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)
	return maxi(0, int(config.get_value("progress", "crystals", 0)))


func _save_crystals(value: int) -> void:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)
	config.set_value("progress", "crystals", maxi(0, value))
	var save_error: int = config.save(PROGRESS_FILE)
	if save_error != OK:
		push_error("Не удалось сохранить кристаллы")


func _load_shop_progress() -> void:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	for char_data in shop_characters:
		var id: String = str(char_data.get("id", ""))
		char_data["owned"] = bool(config.get_value("shop", id, false))


func _save_shop_progress() -> void:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	for char_data in shop_characters:
		var id: String = str(char_data.get("id", ""))
		var owned: bool = bool(char_data.get("owned", false))
		config.set_value("shop", id, owned)

	config.save(PROGRESS_FILE)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.08, 0.13, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -460
	panel.offset_top = -290
	panel.offset_right = 460
	panel.offset_bottom = 290

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.14, 0.21, 0.96)
	style.border_color = Color(0.32, 0.45, 0.68, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	panel.add_child(root_vbox)

	# Шапка
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "Магазин персонажей"
	title.add_theme_font_size_override("font_size", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	crystals_icon = TextureRect.new()
	crystals_icon.custom_minimum_size = Vector2(28, 28)
	crystals_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crystals_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crystals_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if crystal_texture:
		crystals_icon.texture = crystal_texture
	header.add_child(crystals_icon)

	crystals_label = Label.new()
	crystals_label.add_theme_font_size_override("font_size", 20)
	crystals_label.add_theme_color_override("font_color", Color("#FFE9A8"))
	header.add_child(crystals_label)

	btn_back = Button.new()
	btn_back.text = "Назад"
	btn_back.custom_minimum_size = Vector2(110, 38)
	btn_back.pressed.connect(_on_back_pressed)
	header.add_child(btn_back)

	# Горизонтальная карусель с кнопками < и >
	var carousel_row := HBoxContainer.new()
	carousel_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	carousel_row.add_theme_constant_override("separation", 10)
	root_vbox.add_child(carousel_row)

	btn_left = Button.new()
	btn_left.text = "<"
	btn_left.custom_minimum_size = Vector2(44, 0)
	btn_left.add_theme_font_size_override("font_size", 26)
	btn_left.pressed.connect(_scroll_left)
	carousel_row.add_child(btn_left)

	scroll_container = ScrollContainer.new()
	scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	carousel_row.add_child(scroll_container)

	items_container = HBoxContainer.new()
	items_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items_container.add_theme_constant_override("separation", 18)
	scroll_container.add_child(items_container)

	btn_right = Button.new()
	btn_right.text = ">"
	btn_right.custom_minimum_size = Vector2(44, 0)
	btn_right.add_theme_font_size_override("font_size", 26)
	btn_right.pressed.connect(_scroll_right)
	carousel_row.add_child(btn_right)

	message_label = Label.new()
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 16)
	message_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	root_vbox.add_child(message_label)


func _scroll_left() -> void:
	if scroll_container:
		scroll_container.scroll_horizontal = maxi(0, scroll_container.scroll_horizontal - 360)


func _scroll_right() -> void:
	if scroll_container:
		scroll_container.scroll_horizontal += 360


func _refresh_ui() -> void:
	var crystals: int = _load_crystals()
	crystals_label.text = "Кристаллы: %d" % crystals

	for child in items_container.get_children():
		child.queue_free()

	for i in range(shop_characters.size()):
		var char_data: Dictionary = shop_characters[i]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(340, 0)
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.15, 0.19, 0.28, 0.95)
		card_style.border_color = Color(0.35, 0.48, 0.72, 0.85)
		card_style.set_border_width_all(2)
		card_style.set_corner_radius_all(12)
		card_style.content_margin_left = 14
		card_style.content_margin_right = 14
		card_style.content_margin_top = 14
		card_style.content_margin_bottom = 14
		card.add_theme_stylebox_override("panel", card_style)
		items_container.add_child(card)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 10)
		card.add_child(vbox)

		# Портрет персонажа
		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(300, 320)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait.clip_contents = true
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var icon_path: String = str(char_data.get("icon", ""))
		if ResourceLoader.exists(icon_path):
			portrait.texture = load(icon_path) as Texture2D
		vbox.add_child(portrait)

		var name_lbl := Label.new()
		name_lbl.text = str(char_data.get("title", ""))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 19)
		vbox.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(char_data.get("description", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", Color(0.78, 0.84, 0.94))
		vbox.add_child(desc_lbl)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(0, 42)
		var owned: bool = bool(char_data.get("owned", false))
		var price: int = int(char_data.get("price", 0))

		if owned:
			buy_btn.text = "Куплено"
			buy_btn.disabled = true
		else:
			buy_btn.text = "Купить (%d)" % price
			buy_btn.disabled = crystals < price
			buy_btn.pressed.connect(_buy_character.bind(i))

		vbox.add_child(buy_btn)


func _buy_character(index: int) -> void:
	if index < 0 or index >= shop_characters.size():
		return

	var char_data: Dictionary = shop_characters[index]
	if bool(char_data.get("owned", false)):
		return

	var price: int = int(char_data.get("price", 0))
	var crystals: int = _load_crystals()
	if crystals < price:
		message_label.text = "Недостаточно кристаллов!"
		return

	crystals -= price
	char_data["owned"] = true
	_save_crystals(crystals)
	_save_shop_progress()
	get_tree().set_meta("crystals", crystals)
	message_label.text = "Персонаж «%s» куплен!" % str(char_data.get("title", "")).replace("\n", " ")
	_refresh_ui()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://world_map.tscn")
