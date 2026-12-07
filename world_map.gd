extends Control

const TOTAL_LEVELS := 89
const PROGRESS_FILE := "user://progress.cfg"

const MAP_SOURCE_SIZE := Vector2(1672.0, 941.0)
const MARKER_SIZE := Vector2(32, 32)
const MARKER_FONT_SIZE := 16

const BIOME_NAMES := [
	"Лес",
	"Горы",
	"Город",
	"Болото",
	"Вулкан"
]

const BIOME_ENEMIES := [
	"Гоблины и волки",
	"Орки и тролли",
	"Стража и разбойники",
	"Скелеты и болотные твари",
	"Демоны и огненные элементали"
]

const BIOME_MARKER_PIXELS := [
	# Лес: уровни 1–21
	[
		Vector2i(202, 196),
		Vector2i(244, 209),
		Vector2i(277, 233),
		Vector2i(295, 268),
		Vector2i(285, 305),
		Vector2i(210, 357),
		Vector2i(185, 391),
		Vector2i(177, 429),
		Vector2i(200, 463),
		Vector2i(231, 489),
		Vector2i(268, 514),
		Vector2i(335, 555),
		Vector2i(370, 578),
		Vector2i(370, 619),
		Vector2i(348, 655),
		Vector2i(301, 675),
		Vector2i(233, 702),
		Vector2i(195, 718),
		Vector2i(151, 739),
		Vector2i(122, 770),
		Vector2i(117, 815)
	],

	# Горы: уровни 22–28
	[
		Vector2i(583, 208),
		Vector2i(542, 217),
		Vector2i(504, 237),
		Vector2i(483, 271),
		Vector2i(488, 306),
		Vector2i(472, 341),
		Vector2i(450, 373)
	],

	# Город: уровни 29–40
	[
		Vector2i(737, 393),
		Vector2i(743, 432),
		Vector2i(731, 471),
		Vector2i(692, 489),
		Vector2i(663, 520),
		Vector2i(663, 559),
		Vector2i(682, 593),
		Vector2i(680, 707),
		Vector2i(656, 736),
		Vector2i(627, 762),
		Vector2i(597, 795),
		Vector2i(562, 826)
	],

	# Болото: уровни 41–62, снизу вверх
	[
		Vector2i(897, 855),
		Vector2i(853, 810),
		Vector2i(896, 789),
		Vector2i(934, 753),
		Vector2i(961, 719),
		Vector2i(1005, 707),
		Vector2i(1042, 681),
		Vector2i(1047, 641),
		Vector2i(1008, 614),
		Vector2i(981, 578),
		Vector2i(997, 537),
		Vector2i(1034, 507),
		Vector2i(1083, 490),
		Vector2i(1121, 456),
		Vector2i(1106, 420),
		Vector2i(1073, 389),
		Vector2i(1076, 347),
		Vector2i(1116, 325),
		Vector2i(1148, 300),
		Vector2i(1159, 261),
		Vector2i(1131, 228),
		Vector2i(1105, 194)
	],

	# Вулкан: уровни 63–89
	[
		Vector2i(1140, 166),
		Vector2i(1178, 181),
		Vector2i(1222, 216),
		Vector2i(1259, 235),
		Vector2i(1299, 251),
		Vector2i(1339, 269),
		Vector2i(1376, 268),
		Vector2i(1453, 249),
		Vector2i(1491, 223),
		Vector2i(1353, 328),
		Vector2i(1379, 370),
		Vector2i(1424, 391),
		Vector2i(1472, 410),
		Vector2i(1520, 417),
		Vector2i(1565, 445),
		Vector2i(1561, 486),
		Vector2i(1522, 515),
		Vector2i(1477, 543),
		Vector2i(1432, 566),
		Vector2i(1405, 600),
		Vector2i(1419, 641),
		Vector2i(1452, 676),
		Vector2i(1438, 724),
		Vector2i(1395, 753),
		Vector2i(1350, 773),
		Vector2i(1312, 802),
		Vector2i(1349, 843)
	]
]

var selected_level: Dictionary = {}
var _marker_layer: Control

var _info_panel: PanelContainer
var _info_title: Label
var _info_difficulty: Label
var _info_description: Label
var _info_enemies: Label
var _info_reward: Label
var _info_crystals: Label
var _btn_start: Button
var _btn_close: Button

var crystals_label: Label
var crystals_icon: TextureRect
var btn_shop: Button
var btn_skill_tree: Button
var crystal_hud: PanelContainer
var crystal_hud_layout: VBoxContainer
var crystal_hud_row: HBoxContainer
var crystal_hud_buttons_row: HBoxContainer


func _ready() -> void:
	get_tree().set_meta(
		"unlocked_level",
		_load_max_unlocked_level()
	)
	get_tree().set_meta("crystals", _load_crystals())

	_prepare_background()
	_ensure_marker_layer()
	_remove_old_buttons()
	_clear_marker_layer()

	await get_tree().process_frame

	_create_level_markers()
	_create_info_panel()
	_ensure_shop_ui()
	_bring_shop_ui_to_front()
	_refresh_crystals_label()


func _load_max_unlocked_level() -> int:
	var config := ConfigFile.new()
	var error := config.load(PROGRESS_FILE)

	if error != OK:
		return 1

	var max_from_old_key: int = int(
		config.get_value("progress", "max_unlocked_level", 1)
	)
	var max_from_new_key: int = int(
		config.get_value("progress", "unlocked_level", 1)
	)

	return clampi(
		maxi(max_from_old_key, max_from_new_key),
		1,
		TOTAL_LEVELS
	)


func _load_crystals() -> int:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)
	return maxi(0, int(config.get_value("progress", "crystals", 0)))


func _add_crystals(amount: int) -> int:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	var crystals: int = int(config.get_value("progress", "crystals", 0))
	crystals += maxi(0, amount)
	config.set_value("progress", "crystals", crystals)

	var save_error: int = config.save(PROGRESS_FILE)
	if save_error != OK:
		push_error("Не удалось сохранить кристаллы")

	return crystals


func _refresh_crystals_label() -> void:
	var total: int = _load_crystals()
	get_tree().set_meta("crystals", total)
	if crystals_label:
		crystals_label.text = "Кристаллы: %d" % total


func _ensure_shop_ui() -> void:
	# Единый аккуратный блок: иконка + счётчик + кнопка магазина.
	crystal_hud = get_node_or_null("CrystalHUD") as PanelContainer
	if crystal_hud == null:
		crystal_hud = find_child("CrystalHUD", true, false) as PanelContainer

	if crystal_hud == null:
		crystal_hud = PanelContainer.new()
		crystal_hud.name = "CrystalHUD"
		add_child(crystal_hud)

	crystal_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	crystal_hud.offset_left = -262.0
	crystal_hud.offset_top = 26.0
	crystal_hud.offset_right = -26.0
	crystal_hud.offset_bottom = 136.0
	crystal_hud.mouse_filter = Control.MOUSE_FILTER_STOP
	crystal_hud.z_index = 300
	crystal_hud.visible = true

	var hud_style := StyleBoxFlat.new()
	hud_style.bg_color = Color(0.06, 0.04, 0.03, 0.88)
	hud_style.border_color = Color(0.78, 0.62, 0.25, 1.0)
	hud_style.set_border_width_all(2)
	hud_style.set_corner_radius_all(10)
	hud_style.content_margin_left = 12
	hud_style.content_margin_right = 12
	hud_style.content_margin_top = 8
	hud_style.content_margin_bottom = 8
	crystal_hud.add_theme_stylebox_override("panel", hud_style)

	crystal_hud_layout = crystal_hud.get_node_or_null("Layout") as VBoxContainer
	if crystal_hud_layout == null:
		crystal_hud_layout = VBoxContainer.new()
		crystal_hud_layout.name = "Layout"
		crystal_hud_layout.add_theme_constant_override("separation", 6)
		crystal_hud.add_child(crystal_hud_layout)

	crystal_hud_row = crystal_hud_layout.get_node_or_null("CrystalRow") as HBoxContainer
	if crystal_hud_row == null:
		crystal_hud_row = HBoxContainer.new()
		crystal_hud_row.name = "CrystalRow"
		crystal_hud_row.alignment = BoxContainer.ALIGNMENT_CENTER
		crystal_hud_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		crystal_hud_row.add_theme_constant_override("separation", 8)
		crystal_hud_layout.add_child(crystal_hud_row)

	# --- Иконка кристалла ---
	crystals_icon = crystal_hud_row.get_node_or_null("CrystalsIcon") as TextureRect
	if crystals_icon == null:
		crystals_icon = find_child("CrystalsIcon", true, false) as TextureRect
	if crystals_icon == null:
		crystals_icon = TextureRect.new()
	crystals_icon.name = "CrystalsIcon"
	_ensure_parent(crystals_icon, crystal_hud_row)
	_reset_control_rect(crystals_icon)

	if crystals_icon.texture == null:
		if ResourceLoader.exists("res://crystal_icon.png"):
			crystals_icon.texture = load("res://crystal_icon.png") as Texture2D
		else:
			push_warning("Не найден res://crystal_icon.png")
	crystals_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crystals_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crystals_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	crystals_icon.custom_minimum_size = Vector2(28, 28)
	crystals_icon.size = Vector2(28, 28)
	crystals_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crystals_icon.visible = true

	# --- Текст баланса ---
	crystals_label = crystal_hud_row.get_node_or_null("CrystalsLabel") as Label
	if crystals_label == null:
		crystals_label = find_child("CrystalsLabel", true, false) as Label
	if crystals_label == null:
		crystals_label = Label.new()
	crystals_label.name = "CrystalsLabel"
	_ensure_parent(crystals_label, crystal_hud_row)
	_reset_control_rect(crystals_label)
	crystals_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crystals_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crystals_label.add_theme_font_size_override("font_size", 18)
	crystals_label.add_theme_color_override("font_color", Color("#FFE9A8"))
	crystals_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crystals_label.visible = true

	# --- Контейнер кнопок (Магазин + Навыки) ---
	crystal_hud_buttons_row = crystal_hud_layout.get_node_or_null("ButtonsRow") as HBoxContainer
	if crystal_hud_buttons_row == null:
		crystal_hud_buttons_row = HBoxContainer.new()
		crystal_hud_buttons_row.name = "ButtonsRow"
		crystal_hud_buttons_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		crystal_hud_buttons_row.add_theme_constant_override("separation", 6)
		crystal_hud_layout.add_child(crystal_hud_buttons_row)

	# --- Кнопка магазина: забираем даже если она уже была в сцене ---
	btn_shop = crystal_hud_buttons_row.get_node_or_null("BtnShop") as Button
	if btn_shop == null:
		btn_shop = find_child("BtnShop", true, false) as Button
	if btn_shop == null:
		btn_shop = Button.new()
	btn_shop.name = "BtnShop"
	_ensure_parent(btn_shop, crystal_hud_buttons_row)
	_reset_control_rect(btn_shop)
	btn_shop.text = "Магазин"
	btn_shop.custom_minimum_size = Vector2(0, 40)
	btn_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_shop.add_theme_font_size_override("font_size", 16)
	btn_shop.visible = true
	btn_shop.disabled = false
	btn_shop.mouse_filter = Control.MOUSE_FILTER_STOP

	if not btn_shop.pressed.is_connected(_on_shop_pressed):
		btn_shop.pressed.connect(_on_shop_pressed)

	# --- Кнопка древа навыков ---
	btn_skill_tree = crystal_hud_buttons_row.get_node_or_null("BtnSkillTree") as Button
	if btn_skill_tree == null:
		btn_skill_tree = Button.new()
	btn_skill_tree.name = "BtnSkillTree"
	_ensure_parent(btn_skill_tree, crystal_hud_buttons_row)
	_reset_control_rect(btn_skill_tree)
	btn_skill_tree.text = "Навыки"
	btn_skill_tree.custom_minimum_size = Vector2(0, 40)
	btn_skill_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_skill_tree.add_theme_font_size_override("font_size", 16)
	btn_skill_tree.visible = true
	btn_skill_tree.disabled = false
	btn_skill_tree.mouse_filter = Control.MOUSE_FILTER_STOP

	if not btn_skill_tree.pressed.is_connected(_on_skill_tree_pressed):
		btn_skill_tree.pressed.connect(_on_skill_tree_pressed)


func _ensure_parent(node: Node, new_parent: Node) -> void:
	if node.get_parent() == null:
		new_parent.add_child(node)
	elif node.get_parent() != new_parent:
		node.reparent(new_parent, false)


func _reset_control_rect(control: Control) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0


func _bring_shop_ui_to_front() -> void:
	if crystal_hud and crystal_hud.get_parent() == self:
		move_child(crystal_hud, -1)


func _on_shop_pressed() -> void:
	const SHOP_SCENE := "res://shop.tscn"

	if not ResourceLoader.exists(SHOP_SCENE):
		push_error(
			"Сцена магазина не найдена: " + SHOP_SCENE
			+ ". Проверь, что файл лежит в корне res:// и называется shop.tscn"
		)
		return

	var err: int = get_tree().change_scene_to_file(SHOP_SCENE)
	if err != OK:
		push_error("Не удалось открыть " + SHOP_SCENE + ", код: " + str(err))
	else:
		print("Открываем магазин: ", SHOP_SCENE)


func _on_skill_tree_pressed() -> void:
	const SKILL_TREE_SCENE := "res://skill_tree.tscn"

	if not ResourceLoader.exists(SKILL_TREE_SCENE):
		push_error(
			"Сцена древа навыков не найдена: " + SKILL_TREE_SCENE
			+ ". Проверь, что файл лежит в корне res:// и называется skill_tree.tscn"
		)
		return

	var err: int = get_tree().change_scene_to_file(SKILL_TREE_SCENE)
	if err != OK:
		push_error("Не удалось открыть " + SKILL_TREE_SCENE + ", код: " + str(err))
	else:
		print("Открываем древо навыков: ", SKILL_TREE_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F9:
		var total: int = _add_crystals(50)
		get_tree().set_meta("crystals", total)
		_refresh_crystals_label()
		print("Кристаллов теперь: ", total)


func _prepare_background() -> void:
	var map_background := get_node_or_null("MapBackground") as TextureRect

	if map_background == null:
		push_error("Не найден TextureRect с именем MapBackground.")
		return

	map_background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	map_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_background.stretch_mode = TextureRect.STRETCH_SCALE
	map_background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	map_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_background.z_index = -100

	var dark_overlay := get_node_or_null("DarkOverlay") as Control
	if dark_overlay:
		dark_overlay.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT
		)
		dark_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ensure_marker_layer() -> void:
	_marker_layer = get_node_or_null("MarkerLayer") as Control

	if _marker_layer == null:
		_marker_layer = Control.new()
		_marker_layer.name = "MarkerLayer"
		add_child(_marker_layer)

	_marker_layer.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	_marker_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker_layer.z_index = 20


func _remove_old_buttons() -> void:
	var old_names := [
		"Level1_Forest",
		"Level2_Mountain",
		"Level3_Swamp",
		"Level4_Castle",
		"Level5_Volcano"
	]

	for old_name in old_names:
		var old_button := get_node_or_null(old_name)

		if old_button:
			old_button.get_parent().remove_child(old_button)
			old_button.queue_free()


func _clear_marker_layer() -> void:
	if _marker_layer == null:
		return

	for child in _marker_layer.get_children():
		_marker_layer.remove_child(child)
		child.queue_free()


func _get_map_rect() -> Rect2:
	var map_background := get_node_or_null("MapBackground") as TextureRect

	if map_background:
		return map_background.get_global_rect()

	return get_global_rect()


func _create_level_markers() -> void:
	if _marker_layer == null:
		return

	var map_rect := _get_map_rect()
	var layer_inverse: Transform2D = (
		_marker_layer.get_global_transform().affine_inverse()
	)
	var highest_unlocked := clampi(
		int(get_tree().get_meta("unlocked_level", 1)),
		1,
		TOTAL_LEVELS
	)

	var level_id := 1

	for biome_index in range(BIOME_MARKER_PIXELS.size()):
		var points: Array = BIOME_MARKER_PIXELS[biome_index]
		var biome_count: int = points.size()

		for local_index in range(biome_count):
			var pixel_position: Vector2i = points[local_index]

			var relative_position := Vector2(
				float(pixel_position.x) / MAP_SOURCE_SIZE.x * map_rect.size.x,
				float(pixel_position.y) / MAP_SOURCE_SIZE.y * map_rect.size.y
			)

			var global_position: Vector2 = map_rect.position + relative_position
			var marker_position: Vector2 = layer_inverse * global_position

			var level_data := _get_level_data(
				level_id,
				biome_index,
				local_index + 1,
				biome_count
			)

			var button := Button.new()
			button.name = "Level" + str(level_id)
			button.text = str(level_id)
			button.tooltip_text = (
			str(level_data["name"])
			+ " · +" + str(int(level_data["crystals"])) + " кристаллов"
		)
			button.custom_minimum_size = MARKER_SIZE
			button.size = MARKER_SIZE
			button.pivot_offset = MARKER_SIZE / 2.0
			button.focus_mode = Control.FOCUS_NONE
			button.mouse_filter = Control.MOUSE_FILTER_STOP
			button.z_index = 20
			button.add_theme_font_size_override(
				"font_size",
				MARKER_FONT_SIZE
			)
			button.position = marker_position - MARKER_SIZE / 2.0

			_apply_marker_style(button)

			var is_unlocked: bool = level_id <= highest_unlocked
			button.disabled = not is_unlocked

			if is_unlocked:
				button.pressed.connect(
					_on_level_clicked.bind(level_data)
				)

				if level_id == highest_unlocked:
					_pulse_animation(button)

			_marker_layer.add_child(button)
			level_id += 1


func _apply_marker_style(button: Button) -> void:
	button.add_theme_stylebox_override(
		"normal",
		_make_marker_style(Color("#FFC928"), Color("#FFF0A3"))
	)
	button.add_theme_stylebox_override(
		"hover",
		_make_marker_style(Color("#FFE66D"), Color("#FFFFFF"))
	)
	button.add_theme_stylebox_override(
		"pressed",
		_make_marker_style(Color("#E9A91B"), Color("#FFF0A3"))
	)
	button.add_theme_stylebox_override(
		"disabled",
		_make_marker_style(Color("#D6B45B"), Color("#F2D98B"))
	)
	button.add_theme_stylebox_override(
		"focus",
		_make_marker_style(Color("#FFE66D"), Color("#FFFFFF"))
	)

	button.add_theme_color_override("font_color", Color("#382000"))
	button.add_theme_color_override(
		"font_hover_color",
		Color("#241400")
	)
	button.add_theme_color_override(
		"font_pressed_color",
		Color("#241400")
	)
	button.add_theme_color_override(
		"font_disabled_color",
		Color("#5D471C")
	)


func _make_marker_style(
	background_color: Color,
	border_color: Color
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(20)
	style.shadow_size = 3
	style.shadow_color = Color(0, 0, 0, 0.65)
	style.content_margin_left = 2
	style.content_margin_right = 2
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


func _pulse_animation(button: Control) -> void:
	var tween := create_tween()
	tween.set_loops()
	tween.tween_property(button, "scale", Vector2(1.05, 1.05), 1.1)
	tween.tween_property(button, "scale", Vector2(1.0, 1.0), 1.1)


func _get_level_data(
	level_id: int,
	biome_index: int,
	local_level: int,
	biome_count: int
) -> Dictionary:
	var biome_name: String = BIOME_NAMES[biome_index]
	var progress: float = float(local_level) / float(biome_count)
	var difficulty := "Легко"

	if local_level == biome_count:
		difficulty = "Босс"
	elif progress >= 0.7:
		difficulty = "Сложно"
	elif progress >= 0.4:
		difficulty = "Средне"

	return {
		"id": level_id,
		"name": "%s — этап %d" % [biome_name, local_level],
		"difficulty": difficulty,
		"description": "Этап %d в биоме «%s»." % [
			local_level,
			biome_name
		],
		"enemies": BIOME_ENEMIES[biome_index],
		"reward": "%d золота" % (100 + (level_id - 1) * 50),
		"crystals": 10 if level_id == 3 else 5
	}


func _is_level_unlocked(level_id: int) -> bool:
	var highest_unlocked := clampi(
		int(get_tree().get_meta("unlocked_level", 1)),
		1,
		TOTAL_LEVELS
	)
	return level_id <= highest_unlocked


func _create_info_panel() -> void:
	var viewport_size := get_viewport_rect().size
	var panel_width := 450.0
	var panel_height := viewport_size.y - 100.0

	_info_panel = PanelContainer.new()
	_info_panel.name = "InfoPanel"
	_info_panel.position = Vector2(viewport_size.x + 40.0, 50.0)
	_info_panel.size = Vector2(panel_width, panel_height)
	_info_panel.custom_minimum_size = Vector2(panel_width, panel_height)
	_info_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_info_panel.z_index = 100
	add_child(_info_panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.05, 0.03, 0.96)
	panel_style.set_border_width_all(3)
	panel_style.border_color = Color(0.55, 0.41, 0.08, 1.0)
	panel_style.set_corner_radius_all(12)
	panel_style.shadow_size = 15
	panel_style.shadow_color = Color(0, 0, 0, 0.6)
	panel_style.content_margin_left = 25
	panel_style.content_margin_right = 25
	panel_style.content_margin_top = 20
	panel_style.content_margin_bottom = 20
	_info_panel.add_theme_stylebox_override("panel", panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 15)
	_info_panel.add_child(vbox)

	_info_title = Label.new()
	_info_title.text = "Выберите уровень"
	_info_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_title.add_theme_font_size_override("font_size", 28)
	_info_title.add_theme_color_override("font_color", Color("#FFD700"))
	vbox.add_child(_info_title)

	vbox.add_child(HSeparator.new())

	_info_difficulty = Label.new()
	_info_difficulty.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_info_difficulty)

	_info_description = Label.new()
	_info_description.custom_minimum_size = Vector2(0, 120)
	_info_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_description.add_theme_font_size_override("font_size", 16)
	_info_description.add_theme_color_override(
		"font_color",
		Color("#E8DCC8")
	)
	vbox.add_child(_info_description)

	_info_enemies = Label.new()
	_info_enemies.add_theme_font_size_override("font_size", 16)
	_info_enemies.add_theme_color_override(
		"font_color",
		Color("#FF6B6B")
	)
	vbox.add_child(_info_enemies)

	_info_reward = Label.new()
	_info_reward.add_theme_font_size_override("font_size", 18)
	_info_reward.add_theme_color_override(
		"font_color",
		Color("#FFD700")
	)
	vbox.add_child(_info_reward)

	_info_crystals = Label.new()
	_info_crystals.add_theme_font_size_override("font_size", 17)
	_info_crystals.add_theme_color_override(
		"font_color",
		Color("#7FE7FF")
	)
	vbox.add_child(_info_crystals)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	_btn_start = Button.new()
	_btn_start.text = "Начать битву!"
	_btn_start.custom_minimum_size = Vector2(0, 60)
	_btn_start.disabled = true
	_btn_start.add_theme_font_size_override("font_size", 22)
	_btn_start.add_theme_color_override(
		"font_color",
		Color("#FFD700")
	)
	vbox.add_child(_btn_start)

	_btn_close = Button.new()
	_btn_close.text = "← Назад к карте"
	_btn_close.custom_minimum_size = Vector2(0, 45)
	vbox.add_child(_btn_close)

	_btn_start.pressed.connect(_on_start_pressed)
	_btn_close.pressed.connect(_on_close_panel)


func _show_info_panel(should_show: bool) -> void:
	if _info_panel == null:
		return

	var viewport_width := get_viewport_rect().size.x
	var target_x: float

	if should_show:
		target_x = viewport_width - _info_panel.size.x - 30.0
	else:
		target_x = viewport_width + 40.0

	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_info_panel, "position:x", target_x, 0.4)


func _update_info_panel(level: Dictionary) -> void:
	if level.is_empty():
		_info_title.text = "Выберите уровень"
		_info_difficulty.text = ""
		_info_description.text = ""
		_info_enemies.text = ""
		_info_reward.text = ""
		_info_crystals.text = ""
		_btn_start.disabled = true
		return

	var level_id: int = int(level.get("id", 0))
	var difficulty: String = str(level.get("difficulty", ""))

	_info_title.text = "Уровень %d: %s" % [
		level_id,
		str(level.get("name", ""))
	]
	_info_difficulty.text = "Сложность: " + difficulty
	_info_description.text = str(level.get("description", ""))
	_info_enemies.text = "Враги: " + str(level.get("enemies", ""))
	_info_reward.text = "Награда: " + str(level.get("reward", ""))
	_info_crystals.text = "Кристаллы за победу: +%d" % int(level.get("crystals", 5))

	match difficulty:
		"Легко":
			_info_difficulty.add_theme_color_override(
				"font_color",
				Color("#90EE90")
			)
		"Средне":
			_info_difficulty.add_theme_color_override(
				"font_color",
				Color("#FFD700")
			)
		"Сложно", "Босс":
			_info_difficulty.add_theme_color_override(
				"font_color",
				Color("#FF4444")
			)
		_:
			_info_difficulty.add_theme_color_override(
				"font_color",
				Color("#E8DCC8")
			)

	_btn_start.disabled = not _is_level_unlocked(level_id)


func _on_level_clicked(level: Dictionary) -> void:
	if level.is_empty():
		return

	var level_id: int = int(level.get("id", 0))
	if not _is_level_unlocked(level_id):
		return

	selected_level = level
	_update_info_panel(level)
	_show_info_panel(true)


func _on_start_pressed() -> void:
	if selected_level.is_empty():
		return

	var level_id: int = int(selected_level.get("id", 1))
	if not _is_level_unlocked(level_id):
		return

	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	var highest_unlocked := maxi(
		int(config.get_value("progress", "max_unlocked_level", 1)),
		int(config.get_value("progress", "unlocked_level", 1))
	)

	config.set_value("progress", "max_unlocked_level", highest_unlocked)
	config.set_value("progress", "unlocked_level", highest_unlocked)
	config.set_value("progress", "current_level", level_id)

	var save_error := config.save(PROGRESS_FILE)
	if save_error != OK:
		push_error("Не удалось сохранить выбранный уровень")

	get_tree().set_meta("current_level", level_id)
	get_tree().set_meta("selected_level_id", level_id)

	# Уровень 1 — обычная сцена, 2, 3, 4+ — отдельные сцены со своими картами.
	var scene_path := "res://game.tscn"
	if level_id == 2:
		scene_path = "res://game_level_2.tscn"
	elif level_id == 3:
		scene_path = "res://game_level_3.tscn"
	elif level_id >= 4:
		var custom_path := "res://game_level_%d.tscn" % level_id
		if ResourceLoader.exists(custom_path):
			scene_path = custom_path

	var scene_error := get_tree().change_scene_to_file(scene_path)
	if scene_error != OK:
		push_error("Не удалось открыть сцену: " + scene_path)


func _on_close_panel() -> void:
	selected_level = {}
	_update_info_panel({})
	_show_info_panel(false)


func _input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and event.keycode == KEY_ESCAPE
	):
		if not selected_level.is_empty():
			_on_close_panel()
		else:
			get_tree().change_scene_to_file("res://main_menu.tscn")