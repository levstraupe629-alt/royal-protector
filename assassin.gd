extends Node2D

@export var damage: int = 24
@export var attack_range: float = 115.0
@export var attack_cooldown: float = 0.6

var attack_timer: float = 0.0
var sprite: AnimatedSprite2D


func _ready() -> void:
	add_to_group("towers")
	add_to_group("melee")
	sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if sprite.sprite_frames and sprite.sprite_frames.has_animation("idle"):
			sprite.play("idle")
		elif sprite.sprite_frames and sprite.sprite_frames.has_animation("default"):
			sprite.animation = "default"
			sprite.frame = 0


func _process(delta: float) -> void:
	attack_timer -= delta
	if attack_timer <= 0.0:
		var target := _find_target()
		if target:
			_attack(target)
			attack_timer = attack_cooldown


func _find_target() -> Node2D:
	var best: Node2D = null
	var best_dist := attack_range
	var candidates: Array = get_tree().get_nodes_in_group("enemies")
	if candidates.is_empty() and get_parent():
		candidates = get_parent().get_children()

	for enemy in candidates:
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if not enemy.has_method("take_damage"):
			continue
		var d := global_position.distance_to((enemy as Node2D).global_position)
		if d <= best_dist:
			best_dist = d
			best = enemy as Node2D
	return best


func _is_backstab(target: Node2D) -> bool:
	# Если у врага есть свойство direction или velocity, проверяем, стоит ли ассасин позади
	var move_dir := Vector2.RIGHT
	if "velocity" in target and target.get("velocity") is Vector2:
		var v: Vector2 = target.get("velocity")
		if v.length_squared() > 1.0:
			move_dir = v.normalized()
	elif "direction" in target and target.get("direction") is Vector2:
		var d: Vector2 = target.get("direction")
		if d.length_squared() > 0.01:
			move_dir = d.normalized()

	var to_assassin := (global_position - target.global_position).normalized()
	return move_dir.dot(to_assassin) < -0.2


func _attack(target: Node2D) -> void:
	if sprite:
		sprite.flip_h = target.global_position.x < global_position.x
		if sprite.sprite_frames and sprite.sprite_frames.has_animation("attack"):
			sprite.play("attack")
		elif sprite.sprite_frames and sprite.sprite_frames.has_animation("default"):
			sprite.frame = 0
			sprite.play("default")

	var final_damage := damage
	if _is_backstab(target):
		final_damage *= 2

	if target.has_method("take_damage"):
		target.take_damage(final_damage)