extends CharacterBody2D
class_name Player

const NORMAL_ANIMATION_PREFIX := &"normal"

const BULLET_SCENE := preload("res://scene/bullet.tscn")
const ARMED_ANIMATION_PREFIX := &"armed"
const DEFAULT_MOVE_SPEED_MULTIPLIER := 1.0
const DEFAULT_FIRE_RATE_MULTIPLIER := 1.0
const SPIRAL_PHASE_STEP := PI / 12
const BLINK_ENABLED_SHADER_PARAMETER := &"blink_enabled"
const WORLD_COLLISION_MASK := 1

# 角色动画节点
@onready var body_sprite: AnimatedSprite2D = $BodySprite

# 浮游炮特效
@onready var armed_effect_sprite: AnimatedSprite2D = $ArmedEffectSprite
# 射击计时器
@onready var shooting_timer: Timer = $ShootingTimer
@onready var shoot_sfx_player: AudioStreamPlayer = $AudioContainer/ShootSfxPlayer
@onready var move_sfx_player: AudioStreamPlayer = $AudioContainer/MoveSfxPlayer
@onready var pickup_sfx_player: AudioStreamPlayer = $AudioContainer/PickupSfxPlayer

# 朝向后缀
var facing_suffix: StringName = &"right"

# 当前移速倍率
var current_move_speed_multiplier: float = DEFAULT_MOVE_SPEED_MULTIPLIER
# 普通射速倍速
var rapid_fire_rate_multiplier: float = DEFAULT_FIRE_RATE_MULTIPLIER
# 强化形态射速倍率
var from_fire_rate_multiplier: float = DEFAULT_FIRE_RATE_MULTIPLIER
# 当前玩家形态
var current_from_mode: int = PickupConfig.PlayerFromMode.NORMAL
# 当前弹幕模式
var current_shot_pattern: int = PickupConfig.ShotPattern.NORMAL
# 三类buff分别剩余持续时间
var speed_buff_time_left: float = 0.0
var rapid_buff_time_left: float = 0.0
var from_buff_time_left: float = 0.0
# 螺旋弹幕的相位
var spiral_phase: float = 0.0

# 玩家移动速度
@export var move_speed: float = 120.0
# 玩家最大生命值
@export var max_health: int = 5
# 受伤后进入闪烁
@export var invincibility_duration: float = 1.0

# 玩家当前状态
var current_health: int = 0
# 无敌剩余时间
var invincibility_time_left: float = 0.0
# 玩家死亡后停止移动和攻击
var is_dead: bool = false

# 连续开火间隔时间
@export var fire_interval: float = 0.18
# 子弹生成相对位置（避免子弹生成在角色中心）
@export var bullet_spawn_distance: float = 18.0

func _ready() -> void:
	current_health = maxi(max_health, 1)
	shooting_timer.one_shot = true
	shooting_timer.wait_time = _get_effective_fire_interval()
	_set_hurt_blink_enabled(false)
	_update_animation()
	_update_armed_effect()

func _physics_process(delta: float) -> void:
	_update_invincibility(delta)
	_update_pickup_effects(delta)
	
	if is_dead:
		velocity = Vector2.ZERO
		_set_move_sfx_active(false)
		return
		
	# 读取方向键
	var move_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# 射击方向
	var shoot_input := Input.get_vector("shoot_left", "shoot_right", "shoot_up", "shoot_down")
	var is_moving := move_input != Vector2.ZERO
	
	# 控制移动
	velocity = move_input * _get_effrective_move_speed()
	move_and_slide()
	_set_move_sfx_active(is_moving)
	
	if current_shot_pattern == PickupConfig.ShotPattern.SPIRAL:
		_try_auto_spiral_shoot()
	elif shoot_input != Vector2.ZERO:
		_try_shoot(shoot_input)
	
	_update_facing(move_input, shoot_input)
	_update_animation()
	_update_armed_effect()

# 更新朝向
func _update_animation() -> void:
	var animation_name := StringName("%s_%s" % [_get_animation_prefix(), facing_suffix])
	
	if not body_sprite.sprite_frames.has_animation(animation_name):
		var fallback_animation_name := StringName("%s_%s" % [NORMAL_ANIMATION_PREFIX, facing_suffix])
		if not body_sprite.sprite_frames.has_animation(fallback_animation_name):
			push_warning("Missing player animation %s" % animation_name)
			return
		animation_name = fallback_animation_name
	
	if body_sprite.animation != animation_name:
		body_sprite.play(animation_name)

# 射击方向优先于移动方向
func _update_facing(move_input: Vector2, shoot_input: Vector2) -> void:
	if current_shot_pattern == PickupConfig.ShotPattern.SPIRAL:
		if move_input != Vector2.ZERO:
			facing_suffix = _vector_to_facing_suffix(move_input)
		return
		
	if shoot_input != Vector2.ZERO:
		facing_suffix = _vector_to_facing_suffix(shoot_input)
	elif move_input != Vector2.ZERO:
		facing_suffix = _vector_to_facing_suffix(move_input)

# 尝试发射子弹
func _try_shoot(shoot_input: Vector2) -> void:
	if not shooting_timer.is_stopped():
		return
	
	var shoot_direction := shoot_input.normalized()
	var has_spawned_bullet := _fire_bullet(shoot_direction)
	if has_spawned_bullet:
		_play_sfx(shoot_sfx_player)
	shooting_timer.start(_get_effective_fire_interval())

# 道具影响玩家
func apply_pickup(config: PickupConfig) -> bool:
	if config == null:
		return false
	
	var applied := false
	var should_refresh_shooting_timer := false
	var buff_duration := maxf(config.duration, 0.0)
	var has_from_override := (
		config.player_from_mode != PickupConfig.PlayerFromMode.NORMAL
		or config.shot_pattern != PickupConfig.ShotPattern.NORMAL
	)
	var has_fire_rate_override := not is_equal_approx(
		config.fire_rate_multiplier,
		DEFAULT_FIRE_RATE_MULTIPLIER
	)
	
	if not is_equal_approx(config.move_speed_multiplier, DEFAULT_MOVE_SPEED_MULTIPLIER):
		current_move_speed_multiplier = config.move_speed_multiplier
		speed_buff_time_left = buff_duration
		applied = true
	
	# 普通射速道具与形态射速拆开维护
	if has_fire_rate_override and not has_from_override:
		rapid_fire_rate_multiplier = config.fire_rate_multiplier
		rapid_buff_time_left = buff_duration
		should_refresh_shooting_timer = true
		applied = true
		
	if has_from_override:
		current_from_mode = config.player_from_mode
		current_shot_pattern = config.shot_pattern
		from_fire_rate_multiplier = (
			config.fire_rate_multiplier if has_fire_rate_override else DEFAULT_FIRE_RATE_MULTIPLIER
		)
		from_buff_time_left = buff_duration
		spiral_phase = 0.0
		should_refresh_shooting_timer = true
		applied = true
	
	if should_refresh_shooting_timer:
		_refresh_shooting_timer_wait_time()
	
	if applied:
		_play_sfx(pickup_sfx_player)
	return applied

# 敌人或其他伤害来源让玩家受伤
func apply_damage(amount: int) -> bool:
	if is_dead:
		return false
	if amount <= 0:
		return false
	if invincibility_time_left > 0.0:
		return false
		
	current_health = maxi(current_health - amount, 0)
	if current_health <= 0:
		_die()
		return true
		
	_start_invincibility()
	return true

# 获取生命值
func get_current_health() -> int:
	return current_health

# 发射子弹
func _fire_bullet(base_direction: Vector2) -> bool:
	if current_shot_pattern == PickupConfig.ShotPattern.SPIRAL:
		var has_spawn_forward_bullet := _spawn_bullet(base_direction)
		var has_spawn_backward_bullet := _spawn_bullet(base_direction.rotated(PI))
		spiral_phase = wrapf(spiral_phase + SPIRAL_PHASE_STEP, 0.0, TAU)
		return has_spawn_forward_bullet or has_spawn_backward_bullet
		
	return _spawn_bullet(base_direction)

# 生成实例子弹
func _spawn_bullet(shoot_direction: Vector2) -> bool:
	if not _can_spawn_bullet(shoot_direction):
		return false
		
	var bullet := BULLET_SCENE.instantiate() as Bullet
	if bullet == null:
		return false
	
	bullet.top_level = true
	bullet.setup(shoot_direction)
	
	# 子弹挂在到主场景下，避免和玩家一起移动
	var spawn_parent := get_tree().current_scene
	if spawn_parent == null:
		return false
		
	spawn_parent.add_child(bullet)
	bullet.global_position = global_position + shoot_direction * bullet_spawn_distance
	return true
	
# 检测子弹位置
func _can_spawn_bullet(shoot_direction: Vector2) -> bool:
	var spawn_position := global_position + shoot_direction * bullet_spawn_distance
	var space_state := get_world_2d().direct_space_state
	if space_state == null:
		return true
	
	var query := PhysicsRayQueryParameters2D.create(
		global_position,
		spawn_position,
		WORLD_COLLISION_MASK
	)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	
	var hit_result: Dictionary = space_state.intersect_ray(query)
	return hit_result.is_empty()
	
# 螺旋射击子弹
func _try_auto_spiral_shoot() -> void:
	if not shooting_timer.is_stopped():
		return
		
	var spiral_direction := Vector2.RIGHT.rotated(spiral_phase)
	var has_spawned_bullet := _fire_bullet(spiral_direction)
	if has_spawned_bullet:
		_play_sfx(shoot_sfx_player)
	shooting_timer.start(_get_effective_fire_interval())

# 每帧刷新buff剩余时间
func _update_pickup_effects(delta: float) -> void:
	if speed_buff_time_left > 0.0:
		speed_buff_time_left = maxf(speed_buff_time_left - delta, 0.0)
		if speed_buff_time_left <= 0.0:
			current_move_speed_multiplier = DEFAULT_MOVE_SPEED_MULTIPLIER
	
	if rapid_buff_time_left > 0.0:
		rapid_buff_time_left = maxf(rapid_buff_time_left - delta, 0.0)
		if rapid_buff_time_left <= 0.0:
			rapid_fire_rate_multiplier = DEFAULT_FIRE_RATE_MULTIPLIER
			_refresh_shooting_timer_wait_time()
	
	if from_buff_time_left > 0.0:
		from_buff_time_left = maxf(from_buff_time_left - delta, 0.0)
		if from_buff_time_left <= 0.0:
			current_from_mode = PickupConfig.PlayerFromMode.NORMAL
			current_shot_pattern = PickupConfig.ShotPattern.NORMAL
			from_fire_rate_multiplier = DEFAULT_FIRE_RATE_MULTIPLIER
			spiral_phase = 0.0
			_refresh_shooting_timer_wait_time()
			
# 更新玩家无敌时间
func _update_invincibility(delta: float) -> void:
	if invincibility_time_left <= 0.0:
		return 
		
	invincibility_time_left = maxf(invincibility_time_left - delta, 0.0)
	if invincibility_time_left > 0.0:
		return
		
	_set_hurt_blink_enabled(false)
	
func _get_effrective_move_speed() -> float:
	return move_speed * current_move_speed_multiplier

# 设置开火时间间隔
func _get_effective_fire_interval() -> float:
	return maxf(fire_interval / _get_effective_fire_rate_multiplier(), 0.01)
	
# 强化形态强化射速倍率
func _get_effective_fire_rate_multiplier() -> float:
	if _has_active_from_override():
		return maxf(from_fire_rate_multiplier, 0.01)
	
	return maxf(rapid_fire_rate_multiplier, 0.01)

# 玩家处于特殊形态或者特殊弹幕模式，则视为强化仍然生效
func _has_active_from_override() -> bool:
	return (
		current_from_mode != PickupConfig.PlayerFromMode.NORMAL
		or current_shot_pattern != PickupConfig.ShotPattern.NORMAL
	)
	
# 统一刷新计时器
func _refresh_shooting_timer_wait_time() -> void:
	var new_interval := _get_effective_fire_interval()
	shooting_timer.wait_time = new_interval
	
	# 如果玩家在冷却中拾取了更快的射速buff
	if shooting_timer.is_stopped():
		return
	if shooting_timer.time_left <= new_interval:
		return
	
	shooting_timer.start(new_interval)

# 开启受伤闪烁
func _start_invincibility() -> void:
	invincibility_time_left = maxf(invincibility_duration, 0.0)
	_set_hurt_blink_enabled(invincibility_time_left > 0.0)
	
# 玩家闪烁开关
func _set_hurt_blink_enabled(enabled: bool) -> void:
	var sprite_material := body_sprite.material as ShaderMaterial
	if sprite_material != null:
		sprite_material.set_shader_parameter(BLINK_ENABLED_SHADER_PARAMETER, enabled)

# 玩家死亡
func _die() -> void:
	is_dead = true
	velocity = Vector2.ZERO
	invincibility_time_left = 0.0
	_set_hurt_blink_enabled(false)
	shooting_timer.stop()
	_set_move_sfx_active(false)
	armed_effect_sprite.visible = false
	armed_effect_sprite.stop()

# 根据当前形态选择都精华前缀
func _get_animation_prefix() -> StringName:
	if current_from_mode == PickupConfig.PlayerFromMode.ARMED:
		return ARMED_ANIMATION_PREFIX
		
	return NORMAL_ANIMATION_PREFIX

# 浮游炮动画显示
func _update_armed_effect() -> void:
	var is_armed := current_from_mode == PickupConfig.PlayerFromMode.ARMED
	
	if not is_armed:
		if armed_effect_sprite.visible:
			armed_effect_sprite.visible = false
		if armed_effect_sprite.is_playing():
			armed_effect_sprite.stop()
		return
		
	if not armed_effect_sprite.visible:
		armed_effect_sprite.visible = true
	if armed_effect_sprite.is_playing():
		return
	if armed_effect_sprite.sprite_frames == null:
		return
	
	if armed_effect_sprite.sprite_frames.has_animation(&"default"):
		armed_effect_sprite.play(&"default")

# 主场景结算时调用接口
func stop_runtime_audio() -> void:
	_set_move_sfx_active(false)
	if shoot_sfx_player != null and shoot_sfx_player.playing:
		shoot_sfx_player.stop()
	if pickup_sfx_player != null and pickup_sfx_player.playing:
		pickup_sfx_player.stop()
		
# 移动状态启动停止移动音效
func _set_move_sfx_active(active: bool) -> void:
	if move_sfx_player == null or move_sfx_player.stream == null:
		return
		
	if active:
		if not move_sfx_player.playing:
			move_sfx_player.play()
		return
	
	if move_sfx_player.playing:
		move_sfx_player.stop()
		
# 一次性音效
func _play_sfx(audio_player: AudioStreamPlayer) -> void:
	if audio_player == null or audio_player.stream == null:
		return
	
	audio_player.stop()
	audio_player.play()

func _vector_to_facing_suffix(direction: Vector2) -> StringName:
	if abs(direction.x) >= abs(direction.y):
		return &"right" if direction.x > 0.0 else &"left"
																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																																													   
	return &"down" if direction.y > 0.0 else &"up"
	
