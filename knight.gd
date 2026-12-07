extends Node2D

# === ХАРАКТЕРИСТИКИ ===
@export var level: int = 1
@export var max_level: int = 10
@export var attack_range: float = 110.0
@export var damage: int = 25
@export var attack_cooldown: float = 1.0
@export var upgrade_cost: int = 45
@export_range(0.1, 0.9, 0.05) var hit_frame_ratio: float = 0.55

# Угол зелёного сектора удара.
@export var attack_zone_angle: float = 100.0
@export var attack_zone_pulse_duration: float = 0.25

const BASE_COST: int = 100

# === ВНУТРЕННИЕ ПЕРЕМЕННЫЕ ===
var current_target: Node2D = null
var sprite: AnimatedSprite2D
var range_circle: Line2D

var attack_zone: Node2D
var attack_zone_fill: Polygon2D
var attack_zone_glow: Line2D
var attack_zone_outline: Line2D

var show_stats: bool = false
var _attack_timer: float = 0.0
var _is_attacking: bool = false
var _attack_elapsed: float = 0.0
var _attack_duration: float = 0.6
var _damage_applied: bool = false
var _attack_zone_pulse_left: float = 0.0
var _total_spent: int = BASE_COST

# Панель характеристик
var panel_offset: Vector2 = Vector2(70.0, -130.0)
var panel_size: Vector2 = Vector2(205.0, 195.0)
var _upgrade_btn_rect: Rect2 = Rect2()
var _sell_btn_rect: Rect2 = Rect2()


func _ready() -> void:
	sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D

	if sprite:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.z_index = 1

		if sprite.sprite_frames:
			if sprite.sprite_frames.has_animation("default"):
				sprite.sprite_frames.set_animation_loop("default", false)

		if not sprite.animation_finished.is_connected(_on_animation_finished):
			sprite.animation_finished.connect(_on_animation_finished)

		_play_idle()
	else:
		push_error("В сцене Knight не найден узел AnimatedSprite2D.")

	_create_range_circle()
	_create_attack_zone()
	_attack_timer = maxf(attack_cooldown, 0.05)


func _process(delta: float) -> void:
	_update_attack_zone_direction()
	_update_attack_zone_pulse(delta)

	_attack_timer += delta

	if _is_attacking:
		_attack_elapsed += delta

		var hit_time: float = _attack_duration * hit_frame_ratio
		if not _damage_applied and _attack_elapsed >= hit_time:
			_damage_applied = true
			_apply_damage_to_target()

		if _attack_elapsed >= _attack_duration + 0.08:
			if not _damage_applied:
				_damage_applied = true
				_apply_damage_to_target()

			_finish_attack()

		return

	if not _target_is_in_range():
		_play_idle()
		return

	_face_target()

	if _attack_timer >= maxf(attack_cooldown, 0.05):
		_start_attack()
	else:
		_play_idle()


# === ЦЕЛЬ ДЛЯ УДАРА ===
func set_target(enemy: Node2D) -> void:
	current_target = enemy

	if range_circle:
		range_circle.default_color = Color(1.0, 0.5, 0.0, 0.4)

	_update_attack_zone_direction()


func remove_target() -> void:
	current_target = null

	if range_circle:
		range_circle.default_color = Color(0.0, 1.0, 0.0, 0.3)

	_update_attack_zone_direction()


func _target_is_in_range() -> bool:
	if not is_instance_valid(current_target):
		return false

	if not current_target.has_method("take_damage"):
		return false

	if "reached_end" in current_target:
		if bool(current_target.get("reached_end")):
			return false

	return global_position.distance_to(current_target.global_position) <= attack_range


func _face_target() -> void:
	if not sprite or not is_instance_valid(current_target):
		return

	# Спрайт должен изначально смотреть вправо.
	sprite.flip_h = current_target.global_position.x < global_position.x


# === АТАКА ===
func _start_attack() -> void:
	_is_attacking = true
	_attack_elapsed = 0.0
	_attack_timer = 0.0
	_damage_applied = false
	_attack_duration = _get_attack_animation_duration()

	if _has_animation("default"):
		sprite.play("default")
	else:
		push_warning("У гладиатора не найдена анимация attack.")


func _apply_damage_to_target() -> void:
	if not _target_is_in_range():
		return

	_show_attack_zone_pulse()
	current_target.call("take_damage", damage)


func _finish_attack() -> void:
	_is_attacking = false
	_attack_elapsed = 0.0
	_damage_applied = false
	_play_idle()


func _on_animation_finished() -> void:
	if not _is_attacking or not sprite:
		return

	if sprite.animation == "default":
		if not _damage_applied:
			_damage_applied = true
			_apply_damage_to_target()

		_finish_attack()


func _get_attack_animation_duration() -> float:
	if not _has_animation("default"):
		return 0.6

	var frame_count: int = sprite.sprite_frames.get_frame_count("default")
	var animation_fps: float = (
		sprite.sprite_frames.get_animation_speed("default")
		* maxf(sprite.speed_scale, 0.01)
	)

	if frame_count <= 0 or animation_fps <= 0.0:
		return 0.6

	return maxf(float(frame_count) / animation_fps, 0.1)


func _has_animation(animation_name: StringName) -> bool:
	return (
		sprite != null
		and sprite.sprite_frames != null
		and sprite.sprite_frames.has_animation(animation_name)
	)


func _play_idle() -> void:
	if not _has_animation("default"):
		return

	sprite.stop()
	sprite.animation = "default"
	sprite.frame = 0


# === КРУГ ДАЛЬНОСТИ ===
func _create_range_circle() -> void:
	range_circle = Line2D.new()
	range_circle.name = "RangeCircle"
	range_circle.width = 2.0
	range_circle.default_color = Color(0.0, 1.0, 0.0, 0.3)

	add_child(range_circle)
	_update_range_circle()


func _update_range_circle() -> void:
	if not range_circle:
		return

	var points := PackedVector2Array()
	var point_count: int = 48

	for i in range(point_count + 1):
		var angle: float = (PI * 2.0 * float(i)) / float(point_count)
		points.append(
			Vector2(
				cos(angle) * attack_range,
				sin(angle) * attack_range
			)
		)

	range_circle.points = points


# === СЕКТОР УДАРА: ЕГО КРАЙ СОВПАДАЕТ С КРУГОМ ДАЛЬНОСТИ ===
func _create_attack_zone() -> void:
	attack_zone = Node2D.new()
	attack_zone.name = "AttackZone"
	attack_zone.z_index = 0
	attack_zone.visible = true
	add_child(attack_zone)

	attack_zone_fill = Polygon2D.new()
	attack_zone_fill.name = "AttackZoneFill"
	attack_zone_fill.color = Color(0.25, 1.0, 0.15, 0.28)
	attack_zone.add_child(attack_zone_fill)

	attack_zone_glow = Line2D.new()
	attack_zone_glow.name = "AttackZoneGlow"
	attack_zone_glow.width = 10.0
	attack_zone_glow.default_color = Color(0.2, 1.0, 0.1, 0.22)
	attack_zone_glow.z_index = 1
	attack_zone.add_child(attack_zone_glow)

	attack_zone_outline = Line2D.new()
	attack_zone_outline.name = "AttackZoneOutline"
	attack_zone_outline.width = 3.0
	attack_zone_outline.default_color = Color(0.3, 1.0, 0.15, 0.9)
	attack_zone_outline.z_index = 2
	attack_zone.add_child(attack_zone_outline)

	_update_attack_zone_shape()
	_update_attack_zone_direction()


func _update_attack_zone_shape() -> void:
	if not attack_zone_fill or not attack_zone_glow or not attack_zone_outline:
		return

	# Используется тот же attack_range, что и для окружности дальности.
	attack_zone_fill.polygon = _make_sector_points(
		attack_range,
		attack_zone_angle,
		48
	)

	var outline_points := _make_sector_outline_points(
		attack_range,
		attack_zone_angle,
		48
	)

	attack_zone_glow.points = outline_points
	attack_zone_outline.points = outline_points


func _make_sector_points(
	radius: float,
	angle_degrees: float,
	segments: int
) -> PackedVector2Array:
	var points := PackedVector2Array()
	var half_angle: float = deg_to_rad(angle_degrees * 0.5)

	points.append(Vector2.ZERO)

	for i in range(segments + 1):
		var t: float = float(i) / float(segments)
		var angle: float = lerpf(-half_angle, half_angle, t)
		points.append(Vector2(cos(angle), sin(angle)) * radius)

	return points


func _make_sector_outline_points(
	radius: float,
	angle_degrees: float,
	segments: int
) -> PackedVector2Array:
	var points := _make_sector_points(
		radius,
		angle_degrees,
		segments
	)

	points.append(Vector2.ZERO)
	return points


func _update_attack_zone_direction() -> void:
	if not attack_zone:
		return

	if is_instance_valid(current_target):
		var direction: Vector2 = (
			current_target.global_position - global_position
		)

		if direction.length_squared() > 0.001:
			attack_zone.rotation = direction.angle()
	elif sprite and sprite.flip_h:
		attack_zone.rotation = PI
	else:
		attack_zone.rotation = 0.0


func _show_attack_zone_pulse() -> void:
	if not attack_zone:
		return

	_attack_zone_pulse_left = attack_zone_pulse_duration
	attack_zone.scale = Vector2(1.12, 1.12)
	attack_zone.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _update_attack_zone_pulse(delta: float) -> void:
	if not attack_zone:
		return

	if _attack_zone_pulse_left <= 0.0:
		attack_zone.scale = Vector2.ONE
		attack_zone.modulate = Color(1.0, 1.0, 1.0, 0.65)
		return

	_attack_zone_pulse_left -= delta

	var progress: float = 1.0 - clampf(
		_attack_zone_pulse_left / maxf(attack_zone_pulse_duration, 0.01),
		0.0,
		1.0
	)

	var effect_scale: float = lerpf(1.12, 1.0, progress)
	attack_zone.scale = Vector2(effect_scale, effect_scale)

	var effect_alpha: float = lerpf(1.0, 0.65, progress)
	attack_zone.modulate = Color(1.0, 1.0, 1.0, effect_alpha)


# === ПАНЕЛЬ ХАРАКТЕРИСТИК ===
func _draw() -> void:
	if not show_stats:
		return

	draw_rect(
		Rect2(panel_offset, panel_size),
		Color(0.08, 0.08, 0.08, 0.94)
	)
	draw_rect(
		Rect2(panel_offset, panel_size),
		Color(1.0, 0.75, 0.2, 1.0),
		false,
		2.0
	)

	var font := ThemeDB.fallback_font
	var font_size: int = 13
	var x: float = panel_offset.x + 10.0
	var y: float = panel_offset.y + 24.0

	draw_string(
		font,
		Vector2(x, y),
		"Уровень: " + str(level) + "/" + str(max_level),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color.WHITE
	)
	y += 24.0

	draw_string(
		font,
		Vector2(x, y),
		"Урон: " + str(damage),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color(1.0, 0.5, 0.5)
	)
	y += 24.0

	draw_string(
		font,
		Vector2(x, y),
		"Скорость атаки: " + str(snappedf(attack_cooldown, 0.01)) + "с",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color(0.7, 1.0, 0.6)
	)
	y += 24.0

	draw_string(
		font,
		Vector2(x, y),
		"Дальность: " + str(int(attack_range)),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color(0.5, 0.8, 1.0)
	)
	y += 29.0

	if level < max_level:
		_upgrade_btn_rect = Rect2(
			x,
			y,
			panel_size.x - 20.0,
			24.0
		)

		var button_color := (
			Color(0.2, 0.65, 0.2, 1.0)
			if _can_afford_upgrade()
			else Color(0.45, 0.2, 0.2, 1.0)
		)

		draw_rect(_upgrade_btn_rect, button_color)
		draw_rect(
			_upgrade_btn_rect,
			Color(1.0, 0.75, 0.2, 1.0),
			false,
			1.0
		)
		draw_string(
			font,
			Vector2(x + 5.0, y + 17.0),
			"УЛУЧШИТЬ (" + str(upgrade_cost) + ")",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			Color.WHITE
		)
	else:
		_upgrade_btn_rect = Rect2()
		draw_string(
			font,
			Vector2(x, y + 17.0),
			"МАКС. УРОВЕНЬ",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			Color(1.0, 0.8, 0.1, 1.0)
		)

	y += 30.0

	_sell_btn_rect = Rect2(
		x,
		y,
		panel_size.x - 20.0,
		24.0
	)

	draw_rect(_sell_btn_rect, Color(0.6, 0.2, 0.2, 1.0))
	draw_rect(
		_sell_btn_rect,
		Color(1.0, 0.45, 0.4, 1.0),
		false,
		1.0
	)
	draw_string(
		font,
		Vector2(x + 5.0, y + 17.0),
		"ПРОДАТЬ (+" + str(get_sell_value()) + ")",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color.WHITE
	)


func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return

	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return

	var click_pos: Vector2 = to_local(get_global_mouse_position())

	if show_stats:
		if level < max_level and _upgrade_btn_rect.has_point(click_pos):
			_do_upgrade()
			return

		if _sell_btn_rect.has_point(click_pos):
			_do_sell()
			return

		var panel_rect := Rect2(panel_offset, panel_size)
		if not panel_rect.has_point(click_pos) and click_pos.length() > 65.0:
			show_stats = false
			queue_redraw()
	else:
		if click_pos.length() < 65.0:
			show_stats = true
			queue_redraw()


func _can_afford_upgrade() -> bool:
	var parent := get_parent()
	if parent == null or not ("gold" in parent):
		return false

	return int(parent.get("gold")) >= upgrade_cost


# === УЛУЧШЕНИЕ ===
func _do_upgrade() -> void:
	if level >= max_level:
		return

	var parent := get_parent()
	if parent == null or not ("gold" in parent):
		return

	var parent_gold: int = int(parent.get("gold"))
	if parent_gold < upgrade_cost:
		return

	parent.set("gold", parent_gold - upgrade_cost)
	_total_spent += upgrade_cost

	level += 1
	damage += 10
	attack_cooldown = maxf(0.35, attack_cooldown - 0.1)
	attack_range += 10.0
	upgrade_cost = int(float(upgrade_cost) * 1.5)

	_update_range_circle()
	_update_attack_zone_shape()
	queue_redraw()

	if parent.has_method("_update_ui"):
		parent.call("_update_ui")


# === ПРОДАЖА ===
func get_sell_value() -> int:
	# На первом уровне: 80 × 0.45 = 36 золота.
	return int(round(float(_total_spent) * 0.45))


func _do_sell() -> void:
	var parent := get_parent()
	if parent == null:
		return

	if "gold" in parent:
		parent.set(
			"gold",
			int(parent.get("gold")) + get_sell_value()
		)

	if parent.has_method("_update_ui"):
		parent.call("_update_ui")

	queue_free()


func _refresh_stats() -> void:
	if show_stats:
		queue_redraw()


func get_stats() -> Dictionary:
	return {
		"level": level,
		"damage": damage,
		"attack_cooldown": attack_cooldown,
		"attack_range": attack_range,
		"upgrade_cost": upgrade_cost
	}
