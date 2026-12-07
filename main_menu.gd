extends Control

const PROGRESS_FILE := "user://progress.cfg"
const MAX_LEVELS := 89

var _bg_image: TextureRect
var _logo_image: TextureRect
var _subtitle_label: Label
var _btn_new: TextureButton
var _btn_cont: TextureButton
var _btn_sett: TextureButton
var _btn_quit: TextureButton


func _ready() -> void:
	_create_ui()
	_connect_buttons()


func _create_ui() -> void:
	var w := 1280
	var h := 720
	var vp := get_viewport_rect()
	if vp.size.x > 0:
		w = int(vp.size.x)
	if vp.size.y > 0:
		h = int(vp.size.y)

	# Фон
	_bg_image = TextureRect.new()
	var bg_tex := load("res://menu_bg_castle.png")
	if bg_tex:
		_bg_image.texture = bg_tex
	_bg_image.anchor_left = 0.0
	_bg_image.anchor_top = 0.0
	_bg_image.anchor_right = 1.0
	_bg_image.anchor_bottom = 1.0
	add_child(_bg_image)

	# Логотип
	_logo_image = TextureRect.new()
	var logo_tex := load("res://logo_royal_protector.png")
	if logo_tex:
		_logo_image.texture = logo_tex
	_logo_image.size = Vector2(280, 130)
	_logo_image.anchor_left = 0.5
	_logo_image.anchor_top = 0.0
	_logo_image.anchor_right = 0.5
	_logo_image.anchor_bottom = 0.0
	_logo_image.offset_left = -140.0
	_logo_image.offset_top = 130.0
	_logo_image.offset_right = 140.0
	_logo_image.offset_bottom = 130.0
	add_child(_logo_image)

	# Подзаголовок
	_subtitle_label = Label.new()
	_subtitle_label.text = "Defend the Kingdom"
	_subtitle_label.horizontal_alignment = 1
	_subtitle_label.vertical_alignment = 1
	_subtitle_label.size = Vector2(300, 30)
	_subtitle_label.add_theme_font_size_override("font_size", 28)
	_subtitle_label.add_theme_color_override("font_color", Color("#E8DCC8"))
	_subtitle_label.anchor_left = 0.5
	_subtitle_label.anchor_top = 0.0
	_subtitle_label.anchor_right = 0.5
	_subtitle_label.anchor_bottom = 0.0
	_subtitle_label.offset_left = -150.0
	_subtitle_label.offset_top = 355.0
	_subtitle_label.offset_right = 150.0
	_subtitle_label.offset_bottom = 355.0
	add_child(_subtitle_label)

	# Кнопки
	var btn_x := w / 2 - 190
	var btn_y := 400
	var btn_w := 380
	var btn_h := 60
	var btn_gap := 12

	var labels : PackedStringArray = ["NEW GAME", "CONTINUE", "SETTINGS", "QUIT"]
	var btn_paths := [
		"res://btn_newgame.png",
		"res://btn_continue.png",
		"res://btn_settings.png",
		"res://btn_quit.png"
	]

	for i in range(labels.size()):
		var label : String = labels[i]
		var btn := TextureButton.new()
		btn.name = "Btn" + label.split(" ")[0]
		btn.size = Vector2(btn_w, btn_h)
		btn.stretch_mode = 2

		var tex := load(btn_paths[i])
		if tex:
			btn.texture_normal = tex
			btn.texture_hover = tex
			btn.texture_pressed = tex

		btn.anchor_left = 0.5
		btn.anchor_top = 0.0
		btn.anchor_right = 0.5
		btn.anchor_bottom = 0.0
		btn.offset_left = -btn_w / 2.0
		btn.offset_top = btn_y
		btn.offset_right = btn_w / 2.0
		btn.offset_bottom = btn_y
		add_child(btn)

		match label:
			"NEW GAME":
				_btn_new = btn
			"CONTINUE":
				_btn_cont = btn
				btn.disabled = not _has_save()
			"SETTINGS":
				_btn_sett = btn
			"QUIT":
				_btn_quit = btn

		btn_y += btn_h + btn_gap


func _has_save() -> bool:
	return FileAccess.file_exists(PROGRESS_FILE)


func _connect_buttons() -> void:
	_btn_new.pressed.connect(_on_new_game_pressed)
	_btn_cont.pressed.connect(_on_continue_pressed)
	_btn_sett.pressed.connect(_on_settings_pressed)
	_btn_quit.pressed.connect(_on_quit_pressed)


func _on_new_game_pressed() -> void:
	_reset_progress()
	get_tree().set_meta("unlocked_level", 1)
	get_tree().set_meta("current_level", 1)
	get_tree().set_meta("selected_level_id", 1)
	get_tree().change_scene_to_file("res://intro_cutscene.tscn")


func _reset_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "max_unlocked_level", 1)
	config.set_value("progress", "unlocked_level", 1)
	config.set_value("progress", "current_level", 1)
	config.save(PROGRESS_FILE)


func _on_continue_pressed() -> void:
	var config := ConfigFile.new()
	if config.load(PROGRESS_FILE) != OK:
		_on_new_game_pressed()
		return

	var max1 := int(config.get_value("progress", "max_unlocked_level", 1))
	var max2 := int(config.get_value("progress", "unlocked_level", 1))
	var highest := clampi(maxi(max1, max2), 1, MAX_LEVELS)

	var saved := int(config.get_value("progress", "current_level", highest))
	saved = clampi(saved, 1, highest)

	get_tree().set_meta("unlocked_level", highest)
	get_tree().set_meta("current_level", saved)
	get_tree().set_meta("selected_level_id", saved)
	get_tree().change_scene_to_file("res://world_map.tscn")


func _on_settings_pressed() -> void:
	print("[MENU] Settings!")


func _on_quit_pressed() -> void:
	get_tree().quit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().quit()
