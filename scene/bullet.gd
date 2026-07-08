extends Area2D
class_name Bullet

const WORLD_COLLISION_MASK := 1

# 子弹飞行速度
@export var speed: float = 320.0
# 子弹存活时间
@export var max_lifetime: float = 2.0

# 子弹飞行方向
var direction: Vector2 = Vector2.RIGHT
# 剩余存活时间
var remaining_lifetime: float = 0.0


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	remaining_lifetime = max_lifetime
	area_entered.connect(_on_area_entered)

# 生成子弹后初始方向
func setup(initial_direction: Vector2) -> void:
	if initial_direction != Vector2.ZERO:
		direction = initial_direction.normalized()
		
	rotation = direction.angle()

# 子弹物理
func _physics_process(delta: float) -> void:
	var current_position := global_position
	var next_position := current_position + direction * speed * delta
	
	if _will_hit_world(current_position, next_position):
		queue_free()
		return
		
	global_position = next_position
	
	# 如果没命中
	remaining_lifetime -= delta
	if remaining_lifetime <= 0.0:
		queue_free()

# 避免子弹穿过边界
func _will_hit_world(from_position: Vector2, to_position: Vector2) -> bool:
	var space_state := get_world_2d().direct_space_state
	if space_state == null:
		return false
		
	var query := PhysicsRayQueryParameters2D.create(
		from_position,
		to_position,
		WORLD_COLLISION_MASK
	)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	
	var hit_result: Dictionary = space_state.intersect_ray(query)
	return not hit_result.is_empty()

# 碰撞后销毁
func _on_area_entered(area: Area2D) -> void:
	if area is Bullet:
		return
	
	queue_free()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
