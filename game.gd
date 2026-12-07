extends Control

const PROGRESS_FILE := "user://progress.cfg"
const MAX_LEVELS: int = 89
const GAME_SPEEDS := [1.0, 2.0, 3.0]
const BASE_TOWER_LIMIT: int = 12

const ARCHER_PROFILE_PATH := "res://archer_profile.png"
const GLADIATOR_PROFILE_PATH := "res://gladiator_profile.png"

@export_range(0.0, 100.0, 1.0) var road_placement_margin: float = 20.0

var current_level_id: int = 1
var game_speed_index: int = 0

# Предпросмотр выбранного бойца.
var placement_preview_root: Node2D
var placement_preview_node: Node2D

# Надписи внутри карточек бойцов.
var archer_card_name_label: Label
var archer_card_price_label: Label
var gladiator_card_name_label: Label
var gladiator_card_price_label: Label

# === ИГРОВЫЕ ПЕРЕМЕННЫЕ ===
var gold: int = 200
var lives: int = 20
var current_wave: int = 0
var total_waves: int = 5
var wave_in_progress: bool = false
var enemies_to_spawn: int = 0
var spawn_timer: float = 0.0
var spawn_interval: float = 1.5
var wave_spawn_queue: Array[Dictionary] = []
var game_ended: bool = false

var last_crystal_reward: int = 0
var perm_archer_dmg: int = 0
var perm_gladiator_dmg: int = 0
var extra_tower_slots: int = 0
var tower_limit: int = BASE_TOWER_LIMIT
var perm_all_damage_mult: float = 1.0
var perm_attack_speed_mult: float = 1.0
var perm_ranged_damage_mult: float = 1.0
var perm_melee_damage_mult: float = 1.0
var perm_melee_speed_mult: float = 1.0
var perm_wave_gold_bonus: int = 0

# === СЦЕНЫ И БОЙЦЫ ===
var enemy_scene: PackedScene = preload("res://enemy.tscn")
var pixie_enemy_scene: PackedScene = preload("res://pixie_enemy.tscn")
var ogre_enemy_scene: PackedScene = preload("res://ogre_enemy.tscn")
var archer_scene: PackedScene = preload("res://archer.tscn")
var gladiator_scene: PackedScene = preload("res://gladiator.tscn")

var archer_cost: int = 50
var gladiator_cost: int = 80

var placing_archer: bool = false
var placing_gladiator: bool = false
var placing_custom_unit: String = ""
var custom_unit_buttons: Dictionary = {}

const CUSTOM_UNITS := {
	"mage": {"shop_id": "char_mage", "title": "Маг", "cost": 120, "scene": "res://mage.tscn", "icon": "res://mage_profile.png"},
	"knight": {"shop_id": "char_knight", "title": "Рыцарь", "cost": 100, "scene": "res://knight.tscn", "icon": "res://knight_profile.png"},
	"crossbowman": {"shop_id": "char_crossbowman", "title": "Арбалетчик", "cost": 90, "scene": "res://crossbowman.tscn", "icon": "res://crossbowman_profile.png"},
	"assassin": {"shop_id": "char_assassin", "title": "Ассасин", "cost": 130, "scene": "res://assassin.tscn", "icon": "res://assassin_profile.png"}
}

# Line2D с маршрутом: TextureRect/EnemyPath.
# Точки задаются в инспекторе сцены.
var enemy_path_line: Line2D

# === HUD ===
var gold_label: Label
var lives_label: Label
var wave_label: Label
var btn_start_wave: Button
var btn_back: Button
var btn_archer: Button
var btn_gladiator: Button
var speed_button: Button

# HUD босса и объявление волн.
var boss_hud: PanelContainer
var boss_name_label: Label
var boss_health_bar: ProgressBar
var wave_announcement_label: Label
var wave_announcement_timer: float = 0.0

# === ЭКРАН ПОБЕДЫ/ПОРАЖЕНИЯ ===
var end_screen: ColorRect
var end_panel: Panel
var end_title: Label
var end_stats: Label
var btn_restart: Button
var btn_menu: Button


func _ready() -> void:
	Engine.time_scale = 1.0
	game_speed_index = 0

	current_level_id = maxi(
		1,
		int(
			get_tree().get_meta(
				"selected_level_id",
				get_tree().get_meta("current_level", 1)
			)
		)
	)

	get_tree().set_meta("crystals", _load_crystals())
	_load_player_meta()

	var background := get_node_or_null("TextureRect") as TextureRect
	if background:
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	enemy_path_line = get_node_or_null("TextureRect/EnemyPath") as Line2D
	if not enemy_path_line:
		push_error("Не найден узел TextureRect/EnemyPath")

	_find_ui_elements()
	_style_unit_buttons()
	_create_unlocked_character_buttons()
	_create_speed_button()
	_create_boss_hud()
	_create_wave_announcement()
	_create_end_screen()
	_connect_signals()
	_update_ui()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _load_crystals() -> int:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)
	return maxi(0, int(config.get_value("progress", "crystals", 0)))


func _add_crystals(amount: int) -> int:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	var crystals: int = maxi(
		0,
		int(config.get_value("progress", "crystals", 0))
	)

	crystals += maxi(0, amount)
	config.set_value("progress", "crystals", crystals)

	var save_error: int = config.save(PROGRESS_FILE)
	if save_error != OK:
		push_error("Не удалось сохранить кристаллы, код: " + str(save_error))
	else:
		print("crystals записаны в progress.cfg: ", crystals)

	return crystals


func _save_crystals(value: int) -> void:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)
	config.set_value("progress", "crystals", maxi(0, value))

	var save_error: int = config.save(PROGRESS_FILE)
	if save_error != OK:
		push_error("Не удалось сохранить кристаллы")


func _load_skill_level(config: ConfigFile, key: String) -> int:
	var val: int = int(config.get_value("skill_tree", key, -1))
	if val < 0:
		val = int(config.get_value("shop", key, 0))
	return maxi(0, val)


func _load_player_meta() -> void:
	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	var hp_level: int = _load_skill_level(config, "max_hp")
	var core_level: int = _load_skill_level(config, "core")
	var shield_level: int = _load_skill_level(config, "fortress_shield")
	var gold_level: int = _load_skill_level(config, "start_gold")
	var golden_age_level: int = _load_skill_level(config, "golden_age")
	var archer_level: int = _load_skill_level(config, "archer_damage")
	var gladiator_level: int = _load_skill_level(config, "gladiator_damage")

	lives += hp_level * 5 + core_level * 2 + shield_level * 10
	gold += gold_level * 20 + golden_age_level * 50
	perm_archer_dmg = archer_level * 10
	perm_gladiator_dmg = gladiator_level * 15
	extra_tower_slots = _load_skill_level(config, "extra_tower_slot") + golden_age_level
	tower_limit = BASE_TOWER_LIMIT + extra_tower_slots

	perm_all_damage_mult = 1.0 + _load_skill_level(config, "all_damage") * 0.10
	perm_attack_speed_mult = 1.0 + _load_skill_level(config, "attack_speed") * 0.10
	perm_ranged_damage_mult = 1.0 + _load_skill_level(config, "sniper_mastery") * 0.25
	perm_melee_damage_mult = 1.0 + _load_skill_level(config, "warlord") * 0.30
	perm_melee_speed_mult = 1.0 + _load_skill_level(config, "melee_fury") * 0.15
	perm_wave_gold_bonus = _load_skill_level(config, "wave_bonus") * 15


func _get_tower_count() -> int:
	var count: int = 0

	for child in get_children():
		if child.is_in_group("archers") or child.is_in_group("gladiators") or child.is_in_group("towers"):
			count += 1

	return count


func _apply_permanent_damage(unit: Node2D, bonus: int) -> void:
	if unit == null or bonus <= 0:
		return

	if "damage" in unit:
		unit.set("damage", int(unit.get("damage")) + bonus)
	elif "attack_damage" in unit:
		unit.set("attack_damage", int(unit.get("attack_damage")) + bonus)




# Переводит точки EnemyPath в координаты корневого узла Game.
func _get_enemy_route() -> Array[Vector2]:
	var route: Array[Vector2] = []

	if not enemy_path_line:
		return route

	var global_to_game: Transform2D = get_global_transform().affine_inverse()

	for line_point in enemy_path_line.points:
		var point_in_global: Vector2 = enemy_path_line.to_global(line_point)
		route.append(global_to_game * point_in_global)

	return route


func _find_ui_elements() -> void:
	var hud := get_node_or_null("HUD") as Control
	if not hud:
		push_warning("Узел HUD не найден")
		return

	hud.mouse_filter = Control.MOUSE_FILTER_PASS
	hud.z_index = 100
	hud.anchor_left = 0.0
	hud.anchor_top = 0.0
	hud.anchor_right = 1.0
	hud.anchor_bottom = 1.0

	var topbar := hud.get_node_or_null("TopBar") as Control
	if topbar:
		gold_label = topbar.get_node_or_null("GoldLabel") as Label
		lives_label = topbar.get_node_or_null("LivesLabel") as Label
		wave_label = topbar.get_node_or_null("WaveLabel") as Label
		btn_start_wave = topbar.get_node_or_null("BtnStartWave") as Button
		btn_back = topbar.get_node_or_null("BtnBack") as Button

	var tower_panel := hud.get_node_or_null("TowerPanel") as Control
	if not tower_panel:
		push_warning("Узел HUD/TowerPanel не найден")
		return

	btn_archer = tower_panel.get_node_or_null("BtnArcher") as Button
	btn_gladiator = tower_panel.get_node_or_null("BtnGladiator") as Button

	if not btn_archer:
		btn_archer = Button.new()
		btn_archer.name = "BtnArcher"
		tower_panel.add_child(btn_archer)

		if not (tower_panel is Container):
			btn_archer.position = Vector2(0.0, 0.0)

	if not btn_gladiator:
		btn_gladiator = Button.new()
		btn_gladiator.name = "BtnGladiator"
		tower_panel.add_child(btn_gladiator)

		if not (tower_panel is Container):
			btn_gladiator.position = (
				btn_archer.position + Vector2(188.0, 0.0)
			)


# === КАРТОЧКИ КНОПОК БОЙЦОВ ===
func _style_unit_buttons() -> void:
	var archer_portrait := load(ARCHER_PROFILE_PATH) as Texture2D
	var gladiator_portrait := load(GLADIATOR_PROFILE_PATH) as Texture2D

	if archer_portrait == null:
		push_error("Не найден портрет лучника: " + ARCHER_PROFILE_PATH)

	if gladiator_portrait == null:
		push_error("Не найден портрет гладиатора: " + GLADIATOR_PROFILE_PATH)

	if btn_archer:
		var archer_labels := _build_unit_card(
			btn_archer,
			"Лучник",
			archer_portrait,
			"1"
		)

		if archer_labels.size() >= 2:
			archer_card_name_label = archer_labels[0]
			archer_card_price_label = archer_labels[1]

	if btn_gladiator:
		var gladiator_labels := _build_unit_card(
			btn_gladiator,
			"Гладиатор",
			gladiator_portrait,
			"1"
		)

		if gladiator_labels.size() >= 2:
			gladiator_card_name_label = gladiator_labels[0]
			gladiator_card_price_label = gladiator_labels[1]


func _build_unit_card(
	button: Button,
	unit_title: String,
	portrait_texture: Texture2D,
	level_text: String
) -> Array[Label]:
	var result: Array[Label] = []

	var old_content := button.get_node_or_null("GeneratedCardContent")
	if old_content:
		old_content.queue_free()

	button.text = ""
	button.custom_minimum_size = Vector2(176.0, 76.0)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP

	if not (button.get_parent() is Container):
		button.size = Vector2(176.0, 76.0)

	button.add_theme_stylebox_override(
		"normal",
		_make_card_style(
			Color(0.035, 0.10, 0.24, 0.98),
			Color(0.12, 0.42, 0.82, 1.0)
		)
	)
	button.add_theme_stylebox_override(
		"hover",
		_make_card_style(
			Color(0.06, 0.18, 0.38, 0.98),
			Color(0.40, 0.78, 1.0, 1.0)
		)
	)
	button.add_theme_stylebox_override(
		"pressed",
		_make_card_style(
			Color(0.025, 0.07, 0.17, 1.0),
			Color(1.0, 0.78, 0.24, 1.0)
		)
	)
	button.add_theme_stylebox_override(
		"disabled",
		_make_card_style(
			Color(0.07, 0.08, 0.12, 0.95),
			Color(0.25, 0.28, 0.33, 0.9)
		)
	)

	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override(
		"font_disabled_color",
		Color(0.7, 0.7, 0.7)
	)
	button.add_theme_font_size_override("font_size", 14)

	var row := HBoxContainer.new()
	row.name = "GeneratedCardContent"
	row.anchor_left = 0.0
	row.anchor_top = 0.0
	row.anchor_right = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = 6.0
	row.offset_top = 6.0
	row.offset_right = -6.0
	row.offset_bottom = -6.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	button.add_child(row)

	var portrait_panel := Panel.new()
	portrait_panel.custom_minimum_size = Vector2(60.0, 60.0)
	portrait_panel.size = Vector2(60.0, 60.0)
	portrait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var portrait_panel_style := StyleBoxFlat.new()
	portrait_panel_style.bg_color = Color(0.02, 0.06, 0.13, 1.0)
	portrait_panel_style.border_color = Color(0.25, 0.62, 1.0, 1.0)
	portrait_panel_style.set_border_width_all(2)
	portrait_panel_style.set_corner_radius_all(6)
	portrait_panel.add_theme_stylebox_override(
		"panel",
		portrait_panel_style
	)
	row.add_child(portrait_panel)

	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.anchor_left = 0.0
	portrait.anchor_top = 0.0
	portrait.anchor_right = 1.0
	portrait.anchor_bottom = 1.0
	portrait.offset_left = 3.0
	portrait.offset_top = 3.0
	portrait.offset_right = -3.0
	portrait.offset_bottom = -3.0
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.texture = portrait_texture
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_panel.add_child(portrait)

	var badge := Panel.new()
	badge.name = "LevelBadge"
	badge.position = Vector2(2.0, 2.0)
	badge.size = Vector2(21.0, 21.0)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(0.03, 0.20, 0.48, 0.96)
	badge_style.border_color = Color(0.45, 0.80, 1.0, 1.0)
	badge_style.set_border_width_all(1)
	badge_style.set_corner_radius_all(4)
	badge.add_theme_stylebox_override("panel", badge_style)
	portrait_panel.add_child(badge)

	var badge_label := Label.new()
	badge_label.text = level_text
	badge_label.anchor_left = 0.0
	badge_label.anchor_top = 0.0
	badge_label.anchor_right = 1.0
	badge_label.anchor_bottom = 1.0
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.add_theme_font_size_override("font_size", 13)
	badge_label.add_theme_color_override("font_color", Color.WHITE)
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(badge_label)

	var text_column := VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_column.add_theme_constant_override("separation", 1)
	row.add_child(text_column)

	var name_label := Label.new()
	name_label.text = unit_title
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color.WHITE)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_column.add_child(name_label)

	var price_label := Label.new()
	price_label.text = ""
	price_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	price_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	price_label.add_theme_font_size_override("font_size", 14)
	price_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.78, 0.16, 1.0)
	)
	price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_column.add_child(price_label)

	result.append(name_label)
	result.append(price_label)
	return result


func _make_card_style(
	background_color: Color,
	border_color: Color
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(9)
	return style


func _create_speed_button() -> void:
	speed_button = Button.new()
	speed_button.name = "BtnSpeed"
	speed_button.text = "Скорость: x1"
	speed_button.custom_minimum_size = Vector2(160.0, 48.0)
	speed_button.size = Vector2(160.0, 48.0)
	speed_button.focus_mode = Control.FOCUS_NONE
	speed_button.mouse_filter = Control.MOUSE_FILTER_STOP
	speed_button.z_index = 130

	speed_button.anchor_left = 1.0
	speed_button.anchor_right = 1.0
	speed_button.anchor_top = 0.0
	speed_button.anchor_bottom = 0.0
	speed_button.offset_left = -180.0
	speed_button.offset_right = -20.0
	speed_button.offset_top = 110.0
	speed_button.offset_bottom = 158.0

	speed_button.pressed.connect(_cycle_game_speed)
	add_child(speed_button)


func _cycle_game_speed() -> void:
	game_speed_index = (game_speed_index + 1) % GAME_SPEEDS.size()

	var new_speed: float = GAME_SPEEDS[game_speed_index]
	Engine.time_scale = new_speed

	if speed_button:
		speed_button.text = "Скорость: x" + str(int(new_speed))

	print("Скорость игры: x", int(new_speed))


func _create_boss_hud() -> void:
	boss_hud = PanelContainer.new()
	boss_hud.name = "BossHUD"
	boss_hud.anchor_left = 0.5
	boss_hud.anchor_right = 0.5
	boss_hud.anchor_top = 0.0
	boss_hud.anchor_bottom = 0.0
	boss_hud.offset_left = -230.0
	boss_hud.offset_right = 230.0
	boss_hud.offset_top = 55.0
	boss_hud.offset_bottom = 125.0
	boss_hud.custom_minimum_size = Vector2(460.0, 70.0)
	boss_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud.z_index = 120
	boss_hud.visible = false

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.075, 0.055, 0.05, 0.98)
	panel_style.border_color = Color(0.78, 0.59, 0.25, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 12.0
	panel_style.content_margin_right = 12.0
	panel_style.content_margin_top = 5.0
	panel_style.content_margin_bottom = 5.0
	boss_hud.add_theme_stylebox_override("panel", panel_style)
	add_child(boss_hud)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 4)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hud.add_child(layout)

	boss_name_label = Label.new()
	boss_name_label.text = "БОСС"
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.add_theme_font_size_override("font_size", 16)
	boss_name_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.83, 0.60)
	)
	boss_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(boss_name_label)

	boss_health_bar = ProgressBar.new()
	boss_health_bar.custom_minimum_size = Vector2(0.0, 22.0)
	boss_health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_health_bar.min_value = 0.0
	boss_health_bar.max_value = 1500.0
	boss_health_bar.value = 1500.0
	boss_health_bar.show_percentage = false
	boss_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bar_background := StyleBoxFlat.new()
	bar_background.bg_color = Color(0.075, 0.055, 0.05, 1.0)
	bar_background.border_color = Color(0.62, 0.45, 0.19, 1.0)
	bar_background.set_border_width_all(1)
	bar_background.set_corner_radius_all(5)
	boss_health_bar.add_theme_stylebox_override(
		"background",
		bar_background
	)

	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.76, 0.12, 0.09, 1.0)
	bar_fill.border_color = Color(0.50, 0.07, 0.055, 1.0)
	bar_fill.set_border_width_all(1)
	bar_fill.set_corner_radius_all(5)
	boss_health_bar.add_theme_stylebox_override("fill", bar_fill)

	layout.add_child(boss_health_bar)


func _update_boss_hud() -> void:
	if boss_hud == null:
		return

	var boss: Node = null

	for child in get_children():
		if child.is_in_group("level3_boss"):
			boss = child
			break

	if boss == null:
		boss_hud.visible = false
		return

	if not ("health" in boss) or not ("max_health" in boss):
		boss_hud.visible = false
		return

	var max_health: float = float(boss.get("max_health"))
	var current_health: float = float(boss.get("health"))

	if max_health <= 0.0 or current_health <= 0.0:
		boss_hud.visible = false
		return

	boss_health_bar.max_value = max_health
	boss_health_bar.value = clampf(current_health, 0.0, max_health)
	boss_name_label.text = "ДРЕВНИЙ СТРАЖ — %d / %d" % [
		int(current_health),
		int(max_health)
	]
	boss_hud.visible = true


func _create_wave_announcement() -> void:
	wave_announcement_label = Label.new()
	wave_announcement_label.name = "WaveAnnouncement"
	wave_announcement_label.anchor_left = 0.5
	wave_announcement_label.anchor_right = 0.5
	wave_announcement_label.anchor_top = 0.5
	wave_announcement_label.anchor_bottom = 0.5
	wave_announcement_label.offset_left = -340.0
	wave_announcement_label.offset_right = 340.0
	wave_announcement_label.offset_top = -100.0
	wave_announcement_label.offset_bottom = -40.0
	wave_announcement_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_announcement_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wave_announcement_label.add_theme_font_size_override("font_size", 36)
	wave_announcement_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.82, 0.28)
	)
	wave_announcement_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_announcement_label.z_index = 125
	wave_announcement_label.visible = false
	add_child(wave_announcement_label)


func _show_wave_announcement(message: String) -> void:
	if wave_announcement_label == null:
		return

	wave_announcement_label.text = message
	wave_announcement_label.modulate = Color.WHITE
	wave_announcement_label.visible = true
	wave_announcement_timer = 2.5


func _update_wave_announcement(delta: float) -> void:
	if wave_announcement_label == null:
		return

	if wave_announcement_timer <= 0.0:
		return

	wave_announcement_timer = maxf(
		0.0,
		wave_announcement_timer - delta
	)

	if wave_announcement_timer <= 0.0:
		wave_announcement_label.visible = false


func _connect_signals() -> void:
	if btn_start_wave:
		btn_start_wave.disabled = false
		if not btn_start_wave.pressed.is_connected(_on_start_wave_pressed):
			btn_start_wave.pressed.connect(_on_start_wave_pressed)

	if btn_back:
		if not btn_back.pressed.is_connected(_on_back_pressed):
			btn_back.pressed.connect(_on_back_pressed)

	if btn_archer:
		if not btn_archer.pressed.is_connected(_on_archer_button_pressed):
			btn_archer.pressed.connect(_on_archer_button_pressed)

	if btn_gladiator:
		if not btn_gladiator.pressed.is_connected(_on_gladiator_button_pressed):
			btn_gladiator.pressed.connect(_on_gladiator_button_pressed)

	if btn_restart:
		if not btn_restart.pressed.is_connected(_on_restart_pressed):
			btn_restart.pressed.connect(_on_restart_pressed)

	if btn_menu:
		if not btn_menu.pressed.is_connected(_on_menu_pressed):
			btn_menu.pressed.connect(_on_menu_pressed)


# === ЭКРАН ПОБЕДЫ/ПОРАЖЕНИЯ ===
func _create_end_screen() -> void:
	end_screen = ColorRect.new()
	end_screen.name = "EndScreen"
	end_screen.color = Color(0.0, 0.0, 0.0, 0.78)
	end_screen.anchor_left = 0.0
	end_screen.anchor_top = 0.0
	end_screen.anchor_right = 1.0
	end_screen.anchor_bottom = 1.0
	end_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	end_screen.z_index = 150
	add_child(end_screen)

	end_panel = Panel.new()
	end_panel.name = "EndPanel"
	end_panel.anchor_left = 0.5
	end_panel.anchor_top = 0.5
	end_panel.anchor_right = 0.5
	end_panel.anchor_bottom = 0.5
	end_panel.offset_left = -220.0
	end_panel.offset_top = -170.0
	end_panel.offset_right = 220.0
	end_panel.offset_bottom = 170.0
	end_screen.add_child(end_panel)

	end_title = Label.new()
	end_title.name = "EndTitle"
	end_title.anchor_left = 0.0
	end_title.anchor_right = 1.0
	end_title.offset_top = 18.0
	end_title.offset_bottom = 62.0
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_title.add_theme_font_size_override("font_size", 34)
	end_panel.add_child(end_title)

	end_stats = Label.new()
	end_stats.name = "EndStats"
	end_stats.anchor_left = 0.08
	end_stats.anchor_right = 0.92
	end_stats.offset_top = 70.0
	end_stats.offset_bottom = 225.0
	end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_stats.add_theme_font_size_override("font_size", 16)
	end_panel.add_child(end_stats)

	btn_restart = Button.new()
	btn_restart.name = "BtnRestart"
	btn_restart.text = "Играть снова"
	btn_restart.anchor_left = 0.15
	btn_restart.anchor_right = 0.85
	btn_restart.offset_top = 235.0
	btn_restart.offset_bottom = 275.0
	end_panel.add_child(btn_restart)

	btn_menu = Button.new()
	btn_menu.name = "BtnMenu"
	btn_menu.text = "В меню"
	btn_menu.anchor_left = 0.15
	btn_menu.anchor_right = 0.85
	btn_menu.offset_top = 285.0
	btn_menu.offset_bottom = 325.0
	end_panel.add_child(btn_menu)

	end_screen.visible = false


func _show_end_screen(is_victory: bool) -> void:
	if game_ended:
		return

	game_ended = true
	_cancel_placement()

	if boss_hud:
		boss_hud.visible = false
	if wave_announcement_label:
		wave_announcement_label.visible = false

	var reward_line: String = ""

	if is_victory:
		print("ПОБЕДА: вызываю _unlock_next_level()")
		_unlock_next_level()
		reward_line = "Получено кристаллов: +%d\n" % last_crystal_reward
		end_title.text = "ПОБЕДА!"
		end_title.add_theme_color_override(
			"font_color",
			Color(1.0, 0.82, 0.22, 1.0)
		)
	else:
		end_title.text = "ПОРАЖЕНИЕ"
		end_title.add_theme_color_override(
			"font_color",
			Color(1.0, 0.32, 0.25, 1.0)
		)

	var archer_count: int = 0
	var gladiator_count: int = 0
	var highest_archer_level: int = 0

	for child in get_children():
		if child.is_in_group("archers"):
			archer_count += 1

			if child.has_method("get_stats"):
				var stats: Dictionary = child.call("get_stats")
				highest_archer_level = maxi(
					highest_archer_level,
					int(stats.get("level", 0))
				)

		if child.is_in_group("gladiators"):
			gladiator_count += 1

	end_stats.text = (
		"Уровень: " + str(current_level_id) + "\n"
		+ "Пройдено волн: " + str(current_wave) + "/" + str(total_waves) + "\n"
		+ reward_line
		+ "Лучников построено: " + str(archer_count) + "\n"
		+ "Гladiаторов построено: " + str(gladiator_count) + "\n"
		+ "Макс. уровень лучника: " + str(highest_archer_level) + "\n"
		+ "Осталось золота: " + str(gold) + "\n"
		+ "Осталось жизней: " + str(lives)
	)

	end_screen.visible = true


func _unlock_next_level() -> void:
	print("ПОБЕДА: начисляем кристаллы, уровень = ", current_level_id)

	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	var old_max: int = maxi(
		int(config.get_value("progress", "max_unlocked_level", 1)),
		int(config.get_value("progress", "unlocked_level", 1))
	)

	var next_level: int = mini(current_level_id + 1, MAX_LEVELS)
	var new_max: int = maxi(old_max, next_level)

	var continue_level: int = next_level
	if current_level_id >= MAX_LEVELS:
		continue_level = current_level_id

	config.set_value("progress", "max_unlocked_level", new_max)
	config.set_value("progress", "unlocked_level", new_max)
	config.set_value("progress", "current_level", continue_level)

	var save_error: int = config.save(PROGRESS_FILE)
	if save_error != OK:
		# Важно: не выходим, иначе кристаллы не начислятся.
		push_error("Не удалось сохранить прогресс, но кристаллы всё равно начислим")

	get_tree().set_meta("unlocked_level", new_max)

	var reward: int = 10 if current_level_id == 3 else 5
	last_crystal_reward = reward

	var total_crystals: int = _add_crystals(reward)
	get_tree().set_meta("crystals", total_crystals)

	print(
		"Начислено кристаллов: +",
		reward,
		", всего: ",
		total_crystals
	)


func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	get_tree().change_scene_to_file("res://world_map.tscn")


# === ОБНОВЛЕНИЕ HUD ===
func _update_ui() -> void:
	if gold_label:
		gold_label.text = "Золото: " + str(gold)

	if lives_label:
		lives_label.text = "Жизни: " + str(lives)

	if wave_label:
		wave_label.text = "Волна: " + str(current_wave) + "/" + str(total_waves)

	if btn_archer:
		btn_archer.disabled = gold < archer_cost

	if btn_gladiator:
		btn_gladiator.disabled = gold < gladiator_cost

	if archer_card_name_label:
		archer_card_name_label.text = "Лучник"

	if archer_card_price_label:
		archer_card_price_label.text = str(archer_cost) + " золота"

	if gladiator_card_name_label:
		gladiator_card_name_label.text = "Гладиатор"

	if gladiator_card_price_label:
		gladiator_card_price_label.text = str(gladiator_cost) + " золота"


# === НАЧАЛО ВОЛНЫ ===
func _on_start_wave_pressed() -> void:
	if game_ended or wave_in_progress:
		return

	if current_wave >= total_waves:
		return

	current_wave += 1
	wave_in_progress = true

	wave_spawn_queue = _build_wave_queue(current_wave)
	enemies_to_spawn = wave_spawn_queue.size()
	spawn_timer = 0.0

	if current_level_id == 3 and current_wave == total_waves:
		_show_wave_announcement("БОСС: ДРЕВНИЙ СТРАЖ")
	elif current_level_id == 2 and current_wave == total_waves:
		_show_wave_announcement("БОСС: ЛЕСНОЙ ВОЖАК")
	else:
		_show_wave_announcement("ВОЛНА " + str(current_wave))

	if btn_start_wave:
		btn_start_wave.disabled = true

	_update_ui()


func _build_wave_queue(wave_number: int) -> Array[Dictionary]:
	var queue: Array[Dictionary] = []

	# Уровень 1 оставляем без изменений.
	if current_level_id == 1:
		var enemy_count: int = 3 + wave_number * 2
		var enemy_health: int = 80 + wave_number * 20
		var enemy_speed: float = 80.0 + wave_number * 5.0

		_append_enemy_group(
			queue,
			enemy_count,
			"normal",
			enemy_health,
			enemy_speed,
			25,
			1.0,
			Color.WHITE
		)
		return queue

	# Уровень 2: пикси вместо разведчиков, огр — тяжёлый враг.
	if current_level_id == 2:
		match wave_number:
			1:
				_append_enemy_group(
					queue, 5, "normal", 100, 78.0, 20, 1.0, Color.WHITE
				)

			2:
				_append_enemy_group(
					queue, 4, "normal", 115, 80.0, 22, 1.0, Color.WHITE
				)
				_append_enemy_group(
					queue, 3, "scout", 65, 125.0, 16, 0.85,
					Color.WHITE
				)

			3:
				_append_enemy_group(
					queue, 4, "normal", 130, 82.0, 24, 1.0, Color.WHITE
				)
				_append_enemy_group(
					queue, 2, "brute", 260, 50.0, 35, 1.25,
					Color.WHITE, 2
				)

			4:
				_append_enemy_group(
					queue, 3, "scout", 75, 130.0, 18, 0.85,
					Color.WHITE
				)
				_append_enemy_group(
					queue, 4, "normal", 145, 84.0, 25, 1.0, Color.WHITE
				)
				_append_enemy_group(
					queue, 3, "brute", 310, 52.0, 38, 1.25,
					Color.WHITE, 2
				)

			5:
				_append_enemy_group(
					queue, 4, "normal", 160, 86.0, 27, 1.0, Color.WHITE
				)
				_append_enemy_group(
					queue, 4, "scout", 85, 135.0, 20, 0.85,
					Color.WHITE
				)
				_append_enemy_group(
					queue, 2, "brute", 360, 55.0, 42, 1.25,
					Color.WHITE, 2
				)
				_append_enemy_group(
					queue, 1, "boss", 1500, 38.0, 220, 1.65,
					Color(1.0, 0.48, 0.38), 5
				)

		return queue

	# Уровень 3: лесная тема, свои волны, босс «Древний страж».
	if current_level_id == 3:
		match wave_number:
			1:
				_append_enemy_group(
					queue, 5, "normal", 120, 80.0, 22, 1.0, Color.WHITE
				)

			2:
				_append_enemy_group(
					queue, 4, "normal", 135, 82.0, 24, 1.0, Color.WHITE
				)
				_append_enemy_group(
					queue, 3, "scout", 70, 128.0, 17, 0.85,
					Color.WHITE
				)

			3:
				_append_enemy_group(
					queue, 4, "normal", 150, 84.0, 26, 1.0, Color.WHITE
				)
				_append_enemy_group(
					queue, 2, "brute", 300, 50.0, 40, 1.25,
					Color.WHITE, 2
				)

			4:
				_append_enemy_group(
					queue, 3, "scout", 85, 135.0, 20, 0.85,
					Color.WHITE
				)
				_append_enemy_group(
					queue, 4, "normal", 165, 86.0, 28, 1.0, Color.WHITE
				)
				_append_enemy_group(
					queue, 2, "brute", 340, 53.0, 45, 1.25,
					Color.WHITE, 2
				)

			5:
				_append_enemy_group(
					queue, 4, "normal", 180, 88.0, 30, 1.0, Color.WHITE
				)
				_append_enemy_group(
					queue, 3, "scout", 95, 140.0, 22, 0.85,
					Color.WHITE
				)
				_append_enemy_group(
					queue, 2, "brute", 390, 56.0, 48, 1.25,
					Color.WHITE, 2
				)
				_append_enemy_group(
					queue, 1, "boss", 1800, 36.0, 250, 1.7,
					Color(1.0, 0.48, 0.38), 4
				)

		return queue

	return queue


func _append_enemy_group(
	queue: Array[Dictionary],
	amount: int,
	enemy_type: String,
	health: int,
	speed: float,
	reward: int,
	sprite_scale: float,
	tint: Color,
	leak_damage: int = 1
) -> void:
	for i in range(amount):
		queue.append({
			"type": enemy_type,
			"health": health,
			"speed": speed,
			"reward": reward,
			"sprite_scale": sprite_scale,
			"tint": tint,
			"leak_damage": leak_damage
		})


# === СОЗДАНИЕ ВРАГА ===
func _spawn_enemy(enemy_data: Dictionary) -> void:
	var route: Array[Vector2] = _get_enemy_route()
	if route.size() < 2:
		push_error("В EnemyPath нужно минимум две точки")
		return

	var enemy_type: String = str(
		enemy_data.get("type", "normal")
	)

	var is_pixie_scout: bool = (enemy_type == "scout")
	var is_ogre_brute: bool = (enemy_type == "brute")
	var is_boss: bool = (enemy_type == "boss")

	var scene_to_spawn: PackedScene = enemy_scene

	if is_pixie_scout:
		scene_to_spawn = pixie_enemy_scene
	elif is_ogre_brute or is_boss:
		scene_to_spawn = ogre_enemy_scene

	if scene_to_spawn == null:
		push_error("Не назначена сцена врага для типа: " + enemy_type)
		return

	var enemy: Node = scene_to_spawn.instantiate()

	var health: int = int(
		enemy_data.get("health", 80 + current_wave * 20)
	)
	var speed: float = float(
		enemy_data.get("speed", 80.0 + current_wave * 5.0)
	)
	var sprite_scale: float = float(
		enemy_data.get("sprite_scale", 1.0)
	)
	var tint: Color = enemy_data.get("tint", Color.WHITE)
	var leak_damage: int = int(
		enemy_data.get("leak_damage", 1)
	)

	if "max_health" in enemy:
		enemy.set("max_health", health)
	if "health" in enemy:
		enemy.set("health", health)
	if "speed" in enemy:
		enemy.set("speed", speed)
	if "reward" in enemy:
		enemy.set("reward", int(enemy_data.get("reward", 25)))
	if "leak_damage" in enemy:
		enemy.set("leak_damage", leak_damage)

	enemy.set_meta("enemy_type", enemy_type)
	if is_boss:
		enemy.add_to_group("level3_boss")

	var animated_sprite := _find_animated_sprite_recursive(enemy)
	var static_sprite := _find_sprite2d_recursive(enemy)

	if animated_sprite:
		animated_sprite.scale *= sprite_scale

		if is_pixie_scout or is_ogre_brute:
			animated_sprite.modulate = Color.WHITE
		else:
			animated_sprite.modulate = tint

	elif static_sprite:
		static_sprite.scale *= sprite_scale

		if is_pixie_scout or is_ogre_brute:
			static_sprite.modulate = Color.WHITE
		else:
			static_sprite.modulate = tint

	add_child(enemy)

	if is_pixie_scout:
		if (
			animated_sprite != null
			and animated_sprite.sprite_frames != null
			and animated_sprite.sprite_frames.has_animation("fly")
		):
			animated_sprite.play("fly")
		else:
			push_warning(
				"У pixie_enemy.tscn не найдена анимация 'fly'"
			)

	elif is_ogre_brute or is_boss:
		if (
			animated_sprite != null
			and animated_sprite.sprite_frames != null
			and animated_sprite.sprite_frames.has_animation("walk")
		):
			animated_sprite.play("walk")
		else:
			push_warning(
				"У ogre_enemy.tscn не найдена анимация 'walk'"
			)

	if enemy.has_method("set_path"):
		enemy.call("set_path", route)


# === ПРЕДПРОСМОТР ПЕРСОНАЖА ===
func _start_placement_preview(unit_scene: PackedScene) -> void:
	_clear_placement_preview()

	if unit_scene == null:
		push_error("Не задана сцена бойца для предпросмотра")
		return

	var temporary_unit: Node = unit_scene.instantiate()
	var source_animated := _find_animated_sprite_recursive(temporary_unit)
	var source_static := _find_sprite2d_recursive(temporary_unit)

	var preview_node: Node2D = null
	var preview_frames: SpriteFrames = null
	var preview_animation: StringName = &"idle"

	if source_animated != null and source_animated.sprite_frames != null:
		preview_frames = source_animated.sprite_frames

		var preview_sprite := AnimatedSprite2D.new()
		preview_sprite.sprite_frames = preview_frames
		preview_sprite.position = source_animated.position
		preview_sprite.scale = source_animated.scale
		preview_sprite.rotation = source_animated.rotation
		preview_sprite.offset = source_animated.offset
		preview_sprite.centered = source_animated.centered
		preview_sprite.flip_h = source_animated.flip_h
		preview_sprite.speed_scale = source_animated.speed_scale
		preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		preview_node = preview_sprite

	elif source_static != null and source_static.texture != null:
		var preview_sprite := Sprite2D.new()
		preview_sprite.texture = source_static.texture
		preview_sprite.position = source_static.position
		preview_sprite.scale = source_static.scale
		preview_sprite.rotation = source_static.rotation
		preview_sprite.offset = source_static.offset
		preview_sprite.centered = source_static.centered
		preview_sprite.flip_h = source_static.flip_h
		preview_sprite.flip_v = source_static.flip_v
		preview_sprite.region_enabled = source_static.region_enabled
		preview_sprite.region_rect = source_static.region_rect
		preview_sprite.hframes = source_static.hframes
		preview_sprite.vframes = source_static.vframes
		preview_sprite.frame = source_static.frame
		preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		preview_node = preview_sprite

	if preview_node == null:
		temporary_unit.free()
		push_error(
			"В сцене бойца не найден AnimatedSprite2D со SpriteFrames "
			+ "или Sprite2D с назначенной текстурой."
		)
		return

	placement_preview_root = Node2D.new()
	placement_preview_root.name = "PlacementPreview"
	placement_preview_root.z_index = 90
	placement_preview_root.modulate = Color(0.5, 1.0, 0.5, 0.65)

	if temporary_unit is Node2D:
		var source_root := temporary_unit as Node2D
		placement_preview_root.scale = source_root.scale
		placement_preview_root.rotation = source_root.rotation

	placement_preview_root.add_child(preview_node)
	add_child(placement_preview_root)

	placement_preview_node = preview_node
	placement_preview_root.global_position = get_global_mouse_position()

	if preview_node is AnimatedSprite2D and preview_frames != null:
		if not preview_frames.has_animation(preview_animation):
			var animation_names := preview_frames.get_animation_names()
			if animation_names.size() > 0:
				preview_animation = animation_names[0]

		var animated_preview := preview_node as AnimatedSprite2D
		if preview_frames.has_animation(preview_animation):
			animated_preview.play(preview_animation)

	temporary_unit.free()


func _find_animated_sprite_recursive(node: Node) -> AnimatedSprite2D:
	if node is AnimatedSprite2D:
		return node as AnimatedSprite2D

	for child in node.get_children():
		var result := _find_animated_sprite_recursive(child)
		if result != null:
			return result

	return null


func _find_sprite2d_recursive(node: Node) -> Sprite2D:
	if node is Sprite2D:
		return node as Sprite2D

	for child in node.get_children():
		var result := _find_sprite2d_recursive(child)
		if result != null:
			return result

	return null


func _update_placement_preview() -> void:
	if not placing_archer and not placing_gladiator and placing_custom_unit.is_empty():
		return

	if not is_instance_valid(placement_preview_root):
		return

	var mouse_position: Vector2 = get_global_mouse_position()
	placement_preview_root.global_position = mouse_position

	if _is_on_enemy_road(mouse_position):
		placement_preview_root.modulate = Color(1.0, 0.35, 0.35, 0.65)
	else:
		placement_preview_root.modulate = Color(0.5, 1.0, 0.5, 0.65)


func _clear_placement_preview() -> void:
	if is_instance_valid(placement_preview_root):
		placement_preview_root.queue_free()

	placement_preview_root = null
	placement_preview_node = null


func _cancel_placement() -> void:
	placing_archer = false
	placing_gladiator = false
	_clear_placement_preview()


# Проверяет попадание на дорогу или рядом с ней.
func _is_on_enemy_road(global_position_to_check: Vector2) -> bool:
	if not enemy_path_line:
		return false

	var points: PackedVector2Array = enemy_path_line.points
	if points.size() < 2:
		return false

	var point_in_path: Vector2 = enemy_path_line.to_local(
		global_position_to_check
	)
	var forbidden_distance: float = (
		enemy_path_line.width * 0.5
		+ road_placement_margin
	)

	for i in range(points.size() - 1):
		var closest_point: Vector2 = Geometry2D.get_closest_point_to_segment(
			point_in_path,
			points[i],
			points[i + 1]
		)

		if point_in_path.distance_to(closest_point) <= forbidden_distance:
			return true

	return false


# === ИГРОВОЙ ЦИКЛ ===
func _process(delta: float) -> void:
	_update_placement_preview()
	_update_wave_announcement(delta)

	if game_ended:
		if boss_hud:
			boss_hud.visible = false
		return

	_update_boss_hud()

	if not wave_in_progress:
		return

	if enemies_to_spawn > 0:
		spawn_timer += delta

		if spawn_timer >= spawn_interval:
			spawn_timer = 0.0

			if not wave_spawn_queue.is_empty():
				var enemy_data: Dictionary = wave_spawn_queue.pop_front()
				_spawn_enemy(enemy_data)

		enemies_to_spawn = wave_spawn_queue.size()

	_update_archers()
	_check_wave_complete()


func _update_archers() -> void:
	for fighter_node in get_children():
		if not fighter_node.has_method("set_target"):
			continue
		if not (fighter_node is Node2D):
			continue

		var fighter := fighter_node as Node2D
		var attack_range: float = 150.0

		if "attack_range" in fighter_node:
			attack_range = float(fighter_node.get("attack_range"))

		var first_enemy: Node2D = null
		var greatest_progress: float = -1.0

		for enemy_node in get_children():
			if not enemy_node.has_method("take_damage"):
				continue
			if not (enemy_node is Node2D):
				continue

			if (
				"reached_end" in enemy_node
				and bool(enemy_node.get("reached_end"))
			):
				continue

			var enemy := enemy_node as Node2D
			var distance: float = fighter.global_position.distance_to(
				enemy.global_position
			)

			if distance > attack_range:
				continue

			var progress: float = 0.0
			if "path_progress" in enemy_node:
				progress = float(enemy_node.get("path_progress"))
			elif "current_point" in enemy_node:
				progress = float(enemy_node.get("current_point"))

			if progress > greatest_progress:
				greatest_progress = progress
				first_enemy = enemy

		if first_enemy:
			fighter_node.call("set_target", first_enemy)
		elif fighter_node.has_method("remove_target"):
			fighter_node.call("remove_target")


func _check_wave_complete() -> void:
	if not wave_in_progress or enemies_to_spawn > 0:
		return

	var enemies_alive: int = 0

	for child in get_children():
		if not child.has_method("take_damage"):
			continue

		if (
			"reached_end" not in child
			or not bool(child.get("reached_end"))
		):
			enemies_alive += 1

	if enemies_alive > 0:
		return

	wave_in_progress = false

	if btn_start_wave:
		btn_start_wave.disabled = false

	if current_wave >= total_waves:
		_show_end_screen(true)


# === УСТАНОВКА ЛУЧНИКА ===
func _on_archer_button_pressed() -> void:
	if game_ended:
		return

	if gold < archer_cost:
		print("Недостаточно золота. Нужно: " + str(archer_cost))
		return

	if _get_tower_count() >= tower_limit:
		print("Достигнут лимит башен: " + str(tower_limit))
		return

	placing_gladiator = false
	placing_archer = true
	_start_placement_preview(archer_scene)


func _place_archer(pos: Vector2) -> bool:
	if gold < archer_cost or game_ended:
		return false

	if _is_on_enemy_road(pos):
		print("Нельзя поставить лучника на дорогу.")
		return false

	if _get_tower_count() >= tower_limit:
		print("Достигнут лимит башен: " + str(tower_limit))
		return false

	var archer := archer_scene.instantiate() as Node2D
	if not archer:
		push_error("Корень сцены лучника должен быть Node2D")
		return false

	gold -= archer_cost
	add_child(archer)
	_apply_permanent_damage(archer, perm_archer_dmg)
	_apply_skill_bonuses_to_unit(archer, true, false)
	archer.global_position = pos
	archer.add_to_group("archers")
	_update_ui()
	return true


# === УСТАНОВКА ГЛАДИАТОРА ===
func _on_gladiator_button_pressed() -> void:
	if game_ended:
		return

	if gold < gladiator_cost:
		print("Недостаточно золота. Нужно: " + str(gladiator_cost))
		return

	if _get_tower_count() >= tower_limit:
		print("Достигнут лимит башен: " + str(tower_limit))
		return

	placing_archer = false
	placing_gladiator = true
	_start_placement_preview(gladiator_scene)


func _place_gladiator(pos: Vector2) -> bool:
	if gold < gladiator_cost or game_ended:
		return false

	if _is_on_enemy_road(pos):
		print("Нельзя поставить гладиатора на дорогу.")
		return false

	if _get_tower_count() >= tower_limit:
		print("Достигнут лимит башен: " + str(tower_limit))
		return false

	var gladiator := gladiator_scene.instantiate() as Node2D
	if not gladiator:
		push_error("Корень сцены гладиатора должен быть Node2D")
		return false

	gold -= gladiator_cost
	add_child(gladiator)
	_apply_permanent_damage(gladiator, perm_gladiator_dmg)
	_apply_skill_bonuses_to_unit(gladiator, false, true)
	gladiator.global_position = pos
	gladiator.add_to_group("gladiators")
	_update_ui()
	return true


func _input(event: InputEvent) -> void:
	if game_ended:
		return

	if event is InputEventKey:
		var key_event := event as InputEventKey

		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_F:
				_cycle_game_speed()
				return

			if key_event.keycode == KEY_ESCAPE:
				if placing_archer or placing_gladiator or not placing_custom_unit.is_empty():
					placing_custom_unit = ""
					_cancel_placement()
				else:
					get_tree().change_scene_to_file("res://world_map.tscn")
				return

	if placing_archer or placing_gladiator or not placing_custom_unit.is_empty():
		if (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT
		):
			var click_position: Vector2 = get_global_mouse_position()
			var placed_successfully: bool = false

			if placing_archer:
				placed_successfully = _place_archer(click_position)
			elif placing_gladiator:
				placed_successfully = _place_gladiator(click_position)
			elif not placing_custom_unit.is_empty():
				placed_successfully = _place_custom_unit(placing_custom_unit, click_position)

			# Если кликнули на дорогу, предпросмотр остаётся активным.
			if placed_successfully:
				placing_custom_unit = ""
				_cancel_placement()

		return


# === СОБЫТИЯ ОТ ВРАГОВ ===
func on_enemy_defeated(reward: int) -> void:
	if game_ended:
		return

	gold += reward
	_update_ui()

	for child in get_children():
		if child.has_method("_refresh_stats"):
			child.call("_refresh_stats")


func on_enemy_reached_end(leak_damage: int = 1) -> void:
	if game_ended:
		return

	lives = maxi(0, lives - maxi(leak_damage, 1))
	_update_ui()

	if lives <= 0:
		_show_end_screen(false)


func _on_back_pressed() -> void:
	if game_ended:
		return

	get_tree().change_scene_to_file("res://world_map.tscn")


func _create_unlocked_character_buttons() -> void:
	var tower_panel: Control = null
	if btn_gladiator and btn_gladiator.get_parent() is Control:
		tower_panel = btn_gladiator.get_parent() as Control
	elif btn_archer and btn_archer.get_parent() is Control:
		tower_panel = btn_archer.get_parent() as Control
	else:
		tower_panel = get_node_or_null("UI/TowerPanel") as Control

	if not tower_panel:
		push_error("Не найдена панель бойцов для добавления купленных персонажей!")
		return

	var config := ConfigFile.new()
	config.load(PROGRESS_FILE)

	var next_x: float = 376.0
	if btn_gladiator:
		next_x = btn_gladiator.position.x + btn_gladiator.size.x + 16.0

	for unit_key in ["mage", "knight", "crossbowman", "assassin"]:
		var data: Dictionary = CUSTOM_UNITS[unit_key]
		var shop_id: String = str(data["shop_id"])
		if not bool(config.get_value("shop", shop_id, false)):
			continue

		var btn: Button
		if btn_gladiator:
			btn = btn_gladiator.duplicate() as Button
			# Отключаем старые сигналы от дубликата
			for conn in btn.pressed.get_connections():
				btn.pressed.disconnect(conn["callable"])
		else:
			btn = Button.new()

		btn.name = "Btn_" + unit_key
		btn.position = Vector2(next_x, btn_gladiator.position.y if btn_gladiator else 0.0)
		btn.size = btn_gladiator.size if btn_gladiator else Vector2(170, 90)

		# Обновляем иконку и текст внутри дубликата (если есть дочерние узлы)
		var tex_nodes := btn.find_children("*", "TextureRect", true, false)
		if tex_nodes.size() > 0 and ResourceLoader.exists(str(data["icon"])):
			var tr := tex_nodes[0] as TextureRect
			tr.texture = load(str(data["icon"])) as Texture2D
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.clip_contents = true

		var labels := btn.find_children("*", "Label", true, false)
		var text_labels: Array[Label] = []
		for l in labels:
			var lbl := l as Label
			if lbl.text.strip_edges() == "1":
				continue
			text_labels.append(lbl)

		if text_labels.size() >= 2:
			text_labels[0].text = str(data["title"])
			text_labels[1].text = "%d золота" % int(data["cost"])
		elif text_labels.size() == 1:
			text_labels[0].text = "%s\n%d золота" % [str(data["title"]), int(data["cost"])]

		btn.pressed.connect(_on_custom_unit_button_pressed.bind(unit_key))
		tower_panel.add_child(btn)
		custom_unit_buttons[unit_key] = btn
		next_x += btn.size.x + 14.0


func _on_custom_unit_button_pressed(unit_key: String) -> void:
	if game_ended or not CUSTOM_UNITS.has(unit_key):
		return

	var data: Dictionary = CUSTOM_UNITS[unit_key]
	var cost: int = int(data["cost"])
	if gold < cost:
		print("Недостаточно золота. Нужно: ", cost)
		return

	if _get_tower_count() >= tower_limit:
		print("Достигнут лимит башен: ", tower_limit)
		return

	var scene_path: String = str(data["scene"])
	if not ResourceLoader.exists(scene_path):
		push_error("Сцена персонажа не найдена: " + scene_path)
		return

	placing_archer = false
	placing_gladiator = false
	placing_custom_unit = unit_key
	var packed := load(scene_path) as PackedScene
	if packed:
		_start_placement_preview(packed)


func _place_custom_unit(unit_key: String, pos: Vector2) -> bool:
	if game_ended or not CUSTOM_UNITS.has(unit_key):
		return false

	var data: Dictionary = CUSTOM_UNITS[unit_key]
	var cost: int = int(data["cost"])
	if gold < cost:
		return false

	if _is_on_enemy_road(pos):
		print("Нельзя поставить бойца на дорогу.")
		return false

	if _get_tower_count() >= tower_limit:
		return false

	var scene_path: String = str(data["scene"])
	if not ResourceLoader.exists(scene_path):
		return false

	var packed := load(scene_path) as PackedScene
	if not packed:
		return false

	var unit := packed.instantiate() as Node2D
	if not unit:
		return false

	unit.global_position = pos
	add_child(unit)
	_apply_skill_bonuses_to_unit(unit, unit_key in ["mage", "crossbowman"], unit_key in ["knight", "assassin"])
	gold -= cost
	_update_ui()
	return true


func _apply_skill_bonuses_to_unit(unit: Node2D, is_ranged: bool, is_melee: bool) -> void:
	if not unit:
		return
	var dmg_mult := perm_all_damage_mult
	if is_ranged:
		dmg_mult *= perm_ranged_damage_mult
	if is_melee:
		dmg_mult *= perm_melee_damage_mult

	if "damage" in unit:
		unit.set("damage", int(round(float(unit.get("damage")) * dmg_mult)))
	elif "attack_damage" in unit:
		unit.set("attack_damage", int(round(float(unit.get("attack_damage")) * dmg_mult)))

	var spd_mult := perm_attack_speed_mult
	if is_melee:
		spd_mult *= perm_melee_speed_mult
	if "attack_cooldown" in unit and spd_mult > 1.0:
		unit.set("attack_cooldown", maxf(0.15, float(unit.get("attack_cooldown")) / spd_mult))