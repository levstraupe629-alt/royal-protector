extends Control

const PROGRESS_FILE := "user://progress.cfg"

var crystals_label: Label
var crystals_icon: TextureRect
var crystal_texture: Texture2D
var btn_back: Button
var message_label: Label

# Область панорамирования и зума
var viewport_area: Control
var tree_root: Control
var lines_layer: Control
var is_dragging: bool = false
var drag_start_pos: Vector2 = Vector2.ZERO
var tree_zoom: float = 1.0

# Панель информации о выбранном узле
var info_panel: PanelContainer
var info_title: Label
var info_desc: Label
var info_cost: Label
var btn_upgrade: Button
var selected_skill_index: int = -1

var skills: Array[Dictionary] = []
var node_buttons: Dictionary = {}
var node_positions: Dictionary = {}
var node_radii: Dictionary = {}


func _ready() -> void:
	get_tree().set_meta("crystals", _load_crystals())

	if ResourceLoader.exists("res://crystal_icon.png"):
		crystal_texture = load("res://crystal_icon.png") as Texture2D
	else:
		push_warning("Не найден res://crystal_icon.png")

	_init_skills()
	_load_skill_progress()
	_build_ui()
	_refresh_ui()


func _init_skills() -> void:
	# 16 основных узлов + процедурное расширение до ~100 узлов по 4 секторам
	skills = [
		{"id": "core", "title": "Сердце Защитника", "description": "+2 к стартовым жизням.", "price": 20, "max_level": 1, "current_level": 0, "requires": [], "pos": Vector2(0, 0), "size": 72.0, "color": Color(0.25, 0.72, 0.95)},

		# Вверх (Синяя)
		{"id": "archer_damage", "title": "Острые стрелы", "description": "+10 урона лучника за уровень.", "price": 40, "max_level": 3, "current_level": 0, "requires": ["core"], "pos": Vector2(0, -120), "size": 46.0, "color": Color(0.35, 0.65, 0.98)},
		{"id": "attack_speed", "title": "Быстрая перезарядка", "description": "+10% скорости атаки.", "price": 60, "max_level": 3, "current_level": 0, "requires": ["archer_damage"], "pos": Vector2(-95, -220), "size": 46.0, "color": Color(0.35, 0.65, 0.98)},
		{"id": "crit_chance", "title": "Меткий глаз", "description": "+10% шанс крита (x1.5).", "price": 80, "max_level": 3, "current_level": 0, "requires": ["archer_damage"], "pos": Vector2(95, -220), "size": 46.0, "color": Color(0.35, 0.65, 0.98)},
		{"id": "sniper_mastery", "title": "Мастерство стрельбы", "description": "+25% урона дальнобойным.", "price": 120, "max_level": 1, "current_level": 0, "requires": ["attack_speed", "crit_chance"], "pos": Vector2(0, -340), "size": 62.0, "color": Color(0.45, 0.80, 1.0)},

		# Вправо (Красная)
		{"id": "gladiator_damage", "title": "Тяжёлый клинок", "description": "+15 урона гладиатора.", "price": 60, "max_level": 3, "current_level": 0, "requires": ["core"], "pos": Vector2(120, 0), "size": 46.0, "color": Color(0.95, 0.42, 0.35)},
		{"id": "all_damage", "title": "Боевой дух", "description": "+10% общего урона.", "price": 75, "max_level": 3, "current_level": 0, "requires": ["gladiator_damage"], "pos": Vector2(220, -95), "size": 46.0, "color": Color(0.95, 0.42, 0.35)},
		{"id": "melee_fury", "title": "Ярость клинка", "description": "+15% скорости ближнего боя.", "price": 70, "max_level": 2, "current_level": 0, "requires": ["gladiator_damage"], "pos": Vector2(220, 95), "size": 46.0, "color": Color(0.95, 0.42, 0.35)},
		{"id": "warlord", "title": "Полководец", "description": "+30% урона ближнему бою.", "price": 130, "max_level": 1, "current_level": 0, "requires": ["all_damage", "melee_fury"], "pos": Vector2(340, 0), "size": 62.0, "color": Color(1.0, 0.55, 0.35)},

		# Вниз (Зелёная)
		{"id": "max_hp", "title": "Крепкие стены", "description": "+5 макс. жизней.", "price": 50, "max_level": 5, "current_level": 0, "requires": ["core"], "pos": Vector2(0, 120), "size": 46.0, "color": Color(0.35, 0.85, 0.52)},
		{"id": "extra_tower_slot", "title": "Тактика", "description": "+1 слот башни.", "price": 100, "max_level": 1, "current_level": 0, "requires": ["max_hp"], "pos": Vector2(-95, 220), "size": 56.0, "color": Color(0.35, 0.85, 0.52)},
		{"id": "fortress_shield", "title": "Несокрушимость", "description": "+10 жизней на старте.", "price": 90, "max_level": 2, "current_level": 0, "requires": ["max_hp"], "pos": Vector2(95, 220), "size": 46.0, "color": Color(0.35, 0.85, 0.52)},

		# Влево (Золотая)
		{"id": "start_gold", "title": "Стартовый капитал", "description": "+20 стартового золота.", "price": 30, "max_level": 2, "current_level": 0, "requires": ["core"], "pos": Vector2(-120, 0), "size": 46.0, "color": Color(0.95, 0.78, 0.32)},
		{"id": "kill_gold", "title": "Трофеи", "description": "+2 золота за врага.", "price": 70, "max_level": 3, "current_level": 0, "requires": ["start_gold"], "pos": Vector2(-220, -95), "size": 46.0, "color": Color(0.95, 0.78, 0.32)},
		{"id": "wave_bonus", "title": "Военный налог", "description": "+15 золота за волну.", "price": 65, "max_level": 2, "current_level": 0, "requires": ["start_gold"], "pos": Vector2(-220, 95), "size": 46.0, "color": Color(0.95, 0.78, 0.32)},
		{"id": "golden_age", "title": "Золотой век", "description": "+50 золота и +1 слот башни.", "price": 150, "max_level": 1, "current_level": 0, "requires": ["kill_gold", "wave_bonus"], "pos": Vector2(-340, 0), "size": 62.0, "color": Color(1.0, 0.88, 0.38)}
	]

	# Генерация внешних колец по 6 секторам (как в PoE) с разнообразными навыками и кольцевыми связями
	var skill_pool := [
		{"title": "Орлиный глаз", "desc": "+5% дальности атаки всех бойцов."},
		{"title": "Бронебойный выстрел", "desc": "+4% урона дальнобойным."},
		{"title": "Стальная хватка", "desc": "+4% урона ближнему бою."},
		{"title": "Быстрая рука", "desc": "+4% скорости атаки."},
		{"title": "Критическая точка", "desc": "+3% шанса крит. удара."},
		{"title": "Золотая жила", "desc": "+10 стартового золота."},
		{"title": "Военная добыча", "desc": "+1 золота за каждого врага."},
		{"title": "Дань победы", "desc": "+5 золота после волны."},
		{"title": "Каменная кладка", "desc": "+3 к стартовым жизням."},
		{"title": "Магический поток", "desc": "+5% урона Мага."},
		{"title": "Рыцарский обет", "desc": "+5% урона Рыцаря."},
		{"title": "Теневой клинок", "desc": "+5% урона Ассасина."},
		{"title": "Серебряный болт", "desc": "+5% урона Арбалетчика."},
		{"title": "Боевой клич", "desc": "+3% общего урона всех бойцов."}
	]

	var sector_roots := ["sniper_mastery", "all_damage", "melee_fury", "fortress_shield", "wave_bonus", "kill_gold"]
	var sector_colors := [
		Color(0.35, 0.65, 0.98),
		Color(0.95, 0.42, 0.35),
		Color(0.35, 0.85, 0.52),
		Color(0.95, 0.78, 0.32),
		Color(0.65, 0.45, 0.95),
		Color(0.95, 0.55, 0.25)
	]

	var radii := [470.0, 600.0, 730.0, 860.0]
	var pool_idx: int = 0

	for s_idx in range(6):
		var base_angle: float = -PI * 0.5 + float(s_idx) * (TAU / 6.0)
		var prev_ring_ids: Array[String] = [sector_roots[s_idx]]
		var col: Color = sector_colors[s_idx]

		for r_idx in range(radii.size()):
			var rad: float = radii[r_idx]
			var count: int = 4 if r_idx < 3 else 3
			var spread: float = 0.52
			var cur_ring_ids: Array[String] = []

			for k in range(count):
				var t: float = (float(k) / float(maxi(1, count - 1))) - 0.5
				var ang: float = base_angle + t * spread
				var pos := Vector2(cos(ang), sin(ang)) * rad
				var node_id := "ext_%d_%d_%d" % [s_idx, r_idx, k]
				var parent_id: String = prev_ring_ids[mini(k, prev_ring_ids.size() - 1)]
				var reqs: Array = [parent_id]
				if k > 0 and cur_ring_ids.size() > 0 and r_idx % 2 == 1:
					reqs.append(cur_ring_ids[k - 1])

				var is_keystone: bool = (r_idx == radii.size() - 1 and k == 1)
				var template: Dictionary = skill_pool[pool_idx % skill_pool.size()]
				pool_idx += 1

				skills.append({
					"id": node_id,
					"title": ("Мастер: " + str(template["title"])) if is_keystone else str(template["title"]),
					"description": str(template["desc"]),
					"price": 35 + r_idx * 15 + (45 if is_keystone else 0),
					"max_level": 1 if is_keystone else 2,
					"current_level": 0,
					"requires": reqs,
					"pos": pos,
					"size": 58.0 if is_keystone else 34.0,
					"color": col
				})
				cur_ring_ids.append(node_id)

			prev_ring_ids = cur_ring_ids


func _load_crystals() -> int:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)
	return maxi(0, int(config.get_value("progress", "crystals", 0)))


func _save_crystals(value: int) -> void:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)
	config.set_value("progress", "crystals", maxi(0, value))
	var err: int = config.save(PROGRESS_FILE)
	if err != OK:
		push_error("Не удалось сохранить кристаллы")


func _load_skill_progress() -> void:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	for skill in skills:
		var id: String = str(skill.get("id", ""))
		var max_lvl: int = int(skill.get("max_level", 1))
		var saved: int = int(config.get_value("skill_tree", id, -1))
		if saved < 0:
			saved = int(config.get_value("shop", id, 0))
		skill["current_level"] = clampi(saved, 0, max_lvl)


func _save_skill_progress() -> void:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	for skill in skills:
		var id: String = str(skill.get("id", ""))
		var level: int = int(skill.get("current_level", 0))
		config.set_value("skill_tree", id, level)

	config.save(PROGRESS_FILE)


func _get_skill_by_id(skill_id: String) -> Dictionary:
	for skill in skills:
		if str(skill.get("id", "")) == skill_id:
			return skill
	return {}


func _is_skill_unlocked(skill: Dictionary) -> bool:
	var reqs: Array = skill.get("requires", [])
	if reqs.is_empty():
		return true
	# Достаточно хотя бы одного открытого родителя (как в PoE)
	for req_id in reqs:
		var parent_skill: Dictionary = _get_skill_by_id(str(req_id))
		if not parent_skill.is_empty() and int(parent_skill.get("current_level", 0)) >= 1:
			return true
	return false


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Область для панорамирования и зума
	viewport_area = Control.new()
	viewport_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport_area.clip_contents = true
	viewport_area.gui_input.connect(_on_viewport_gui_input)
	add_child(viewport_area)

	tree_root = Control.new()
	tree_root.position = get_viewport_rect().size * 0.5
	viewport_area.add_child(tree_root)

	lines_layer = Control.new()
	lines_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines_layer.draw.connect(_on_lines_draw)
	tree_root.add_child(lines_layer)

	for i in range(skills.size()):
		var skill: Dictionary = skills[i]
		var id: String = str(skill.get("id", ""))
		var pos: Vector2 = skill.get("pos", Vector2.ZERO)
		var sz: float = float(skill.get("size", 46.0))
		node_positions[id] = pos
		node_radii[id] = sz * 0.5

		var btn := Button.new()
		btn.position = pos - Vector2(sz * 0.5, sz * 0.5)
		btn.size = Vector2(sz, sz)
		btn.text = ""
		btn.tooltip_text = "%s\n%s" % [str(skill.get("title", "")), str(skill.get("description", ""))]
		btn.pressed.connect(_on_skill_selected.bind(i))
		tree_root.add_child(btn)
		node_buttons[id] = btn

	# Верхняя панель
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 20
	top_bar.offset_top = 16
	top_bar.offset_right = -20
	top_bar.offset_bottom = 72
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Color(0.08, 0.10, 0.16, 0.90)
	top_style.border_color = Color(0.45, 0.38, 0.22, 0.9)
	top_style.set_border_width_all(2)
	top_style.set_corner_radius_all(10)
	top_style.content_margin_left = 16
	top_style.content_margin_right = 16
	top_bar.add_theme_stylebox_override("panel", top_style)
	add_child(top_bar)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	top_bar.add_child(header)

	var title := Label.new()
	title.text = "Древо навыков (тяните ЛКМ, колёсико — зум)"
	title.add_theme_font_size_override("font_size", 20)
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

	# Панель информации о выбранном навыке (снизу справа)
	info_panel = PanelContainer.new()
	info_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	info_panel.offset_left = -360
	info_panel.offset_top = -210
	info_panel.offset_right = -20
	info_panel.offset_bottom = -20
	info_panel.add_theme_stylebox_override("panel", top_style)
	add_child(info_panel)

	var info_vbox := VBoxContainer.new()
	info_vbox.add_theme_constant_override("separation", 8)
	info_panel.add_child(info_vbox)

	info_title = Label.new()
	info_title.text = "Выберите узел"
	info_title.add_theme_font_size_override("font_size", 18)
	info_title.add_theme_color_override("font_color", Color("#FFE9A8"))
	info_vbox.add_child(info_title)

	info_desc = Label.new()
	info_desc.text = "Нажмите на любой узел древа, чтобы посмотреть его бонус и изучить."
	info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_vbox.add_child(info_desc)

	info_cost = Label.new()
	info_cost.add_theme_font_size_override("font_size", 15)
	info_vbox.add_child(info_cost)

	btn_upgrade = Button.new()
	btn_upgrade.text = "Изучить"
	btn_upgrade.custom_minimum_size = Vector2(0, 40)
	btn_upgrade.disabled = true
	btn_upgrade.pressed.connect(_on_upgrade_pressed)
	info_vbox.add_child(btn_upgrade)

	message_label = Label.new()
	message_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	message_label.offset_left = 24
	message_label.offset_top = -46
	message_label.offset_right = 500
	message_label.offset_bottom = -16
	message_label.add_theme_font_size_override("font_size", 16)
	message_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	add_child(message_label)


func _on_viewport_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			is_dragging = mb.pressed
			drag_start_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			tree_zoom = clampf(tree_zoom + 0.1, 0.28, 1.8)
			tree_root.scale = Vector2(tree_zoom, tree_zoom)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			tree_zoom = clampf(tree_zoom - 0.1, 0.28, 1.8)
			tree_root.scale = Vector2(tree_zoom, tree_zoom)
	elif event is InputEventMouseMotion and is_dragging:
		var mm := event as InputEventMouseMotion
		tree_root.position += mm.relative


func _on_lines_draw() -> void:
	# Декоративные орбиты вокруг центра
	for r in [120.0, 220.0, 340.0, 460.0, 580.0, 700.0, 830.0]:
		lines_layer.draw_arc(Vector2.ZERO, r, 0.0, TAU, 96, Color(0.22, 0.26, 0.36, 0.30), 1.5, true)

	for skill in skills:
		var id: String = str(skill.get("id", ""))
		var reqs: Array = skill.get("requires", [])
		if reqs.is_empty() or not node_positions.has(id):
			continue

		var to_pos: Vector2 = node_positions[id]
		var unlocked: bool = _is_skill_unlocked(skill)
		var active: bool = int(skill.get("current_level", 0)) > 0

		for req_id in reqs:
			var r_id: String = str(req_id)
			if not node_positions.has(r_id):
				continue
			var from_pos: Vector2 = node_positions[r_id]
			var line_color := Color(0.30, 0.33, 0.42, 0.6)
			var width := 3.0
			if active:
				line_color = Color(0.95, 0.78, 0.28, 0.95)
				width = 4.5
			elif unlocked:
				line_color = Color(0.45, 0.78, 0.95, 0.85)
				width = 3.5
			lines_layer.draw_line(from_pos, to_pos, line_color, width, true)


func _refresh_ui() -> void:
	var crystals: int = _load_crystals()
	crystals_label.text = "Кристаллы: %d" % crystals

	for i in range(skills.size()):
		var skill: Dictionary = skills[i]
		var id: String = str(skill.get("id", ""))
		var btn: Button = node_buttons.get(id) as Button
		if not btn:
			continue

		var current: int = int(skill.get("current_level", 0))
		var max_lvl: int = int(skill.get("max_level", 1))
		var unlocked: bool = _is_skill_unlocked(skill)
		var base_color: Color = skill.get("color", Color.WHITE)

		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(999)
		style.set_border_width_all(3)

		if current >= max_lvl:
			style.bg_color = base_color.darkened(0.15)
			style.border_color = Color(1.0, 0.85, 0.30)
		elif current > 0:
			style.bg_color = base_color.darkened(0.35)
			style.border_color = Color(0.95, 0.78, 0.28)
		elif unlocked:
			style.bg_color = Color(0.14, 0.18, 0.26)
			style.border_color = base_color
		else:
			style.bg_color = Color(0.08, 0.09, 0.13)
			style.border_color = Color(0.28, 0.30, 0.38)

		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style)
		btn.add_theme_stylebox_override("pressed", style)
		btn.text = "%d/%d" % [current, max_lvl]

	if selected_skill_index >= 0:
		_update_info_panel(selected_skill_index)

	if lines_layer:
		lines_layer.queue_redraw()


func _on_skill_selected(index: int) -> void:
	selected_skill_index = index
	_update_info_panel(index)


func _update_info_panel(index: int) -> void:
	if index < 0 or index >= skills.size():
		return
	var skill: Dictionary = skills[index]
	var current: int = int(skill.get("current_level", 0))
	var max_lvl: int = int(skill.get("max_level", 1))
	var price: int = int(skill.get("price", 0))
	var unlocked: bool = _is_skill_unlocked(skill)
	var crystals: int = _load_crystals()

	info_title.text = "%s (%d/%d)" % [str(skill.get("title", "")), current, max_lvl]
	info_desc.text = str(skill.get("description", ""))

	if current >= max_lvl:
		info_cost.text = "Максимальный уровень"
		btn_upgrade.text = "Изучено"
		btn_upgrade.disabled = true
	elif not unlocked:
		info_cost.text = "Требуется открыть предыдущий узел"
		btn_upgrade.text = "Заблокировано"
		btn_upgrade.disabled = true
	else:
		info_cost.text = "Цена: %d кристаллов" % price
		btn_upgrade.text = "Изучить (%d)" % price
		btn_upgrade.disabled = crystals < price


func _on_upgrade_pressed() -> void:
	if selected_skill_index < 0 or selected_skill_index >= skills.size():
		return
	var skill: Dictionary = skills[selected_skill_index]
	var current: int = int(skill.get("current_level", 0))
	var max_lvl: int = int(skill.get("max_level", 1))
	var price: int = int(skill.get("price", 0))

	if not _is_skill_unlocked(skill) or current >= max_lvl:
		return

	var crystals: int = _load_crystals()
	if crystals < price:
		message_label.text = "Недостаточно кристаллов!"
		return

	crystals -= price
	skill["current_level"] = current + 1
	_save_crystals(crystals)
	_save_skill_progress()
	get_tree().set_meta("crystals", crystals)
	message_label.text = "Изучен навык: %s!" % str(skill.get("title", ""))
	_refresh_ui()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://world_map.tscn")
