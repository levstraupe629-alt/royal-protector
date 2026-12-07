extends Node2D

@export var damage: int = 35
@export var attack_range: float = 220.0
@export var attack_cooldown: float = 1.4
@export var splash_radius: float = 95.0

var attack_timer: float = 0.0
var sprite: AnimatedSprite2D


func _ready() -> void:
	add_to_group("towers")
	add_to_group("ranged")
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
			_attack_area(target)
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


func _attack_area(center_target: Node2D) -> void:
	if sprite:
		sprite.flip_h = center_target.global_position.x < global_position.x
		if sprite.sprite_frames and sprite.sprite_frames.has_animation("attack"):
			sprite.play("attack")
		elif sprite.sprite_frames and sprite.sprite_frames.has_animation("default"):
			sprite.frame = 0
			sprite.play("default")

	var impact_pos := center_target.global_position
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if (enemy as Node2D).global_position.distance_to(impact_pos) <= splash_radius:
			if enemy.has_method("take_damage"):
				enemy.take_damage(damage)
