extends Resource
class_name EnemyConfig

enum EnemyType {
	BASIC,
	SHELLED,
	FAST_SMALL,
	BOMBER,
}

@export_group("基础信息")
# 标记敌人的类型
@export var enemy_type: EnemyType = EnemyType.BASIC
# 显示名称
@export var display_name: String = "基础敌人"

@export_group("基础数值")
# 最大生命值
@export_range(1, 999, 1, "or_greater") var max_health: int = 3
# 移动速度
@export_range(0.0, 1000.0, 1.0, "or_greater") var move_speed: float = 60.0
# 圆形碰撞区域半径
@export_range(1.0, 256.0, 0.5, "or_greater") var collision_radius: float = 8

@export_group("动画资源")
# 敌人本体使用SpriteFrames资源
@export var enemy_frames: SpriteFrames
# 正常移动
@export var move_animation_name: StringName = &"move"
# 死亡动画
@export var death_animation_name: StringName = &"death"
# 爆炸特效
@export var explosion_animation_name: StringName = &"explode"

@export_group("死亡爆炸")
# 是否在死亡时爆炸
@export var explode_on_death: bool = false
# 自爆上海
@export_range(0, 999, 1, "or_greater") var explosion_damage: int = 0
# 自爆半径
@export_range(0.0, 512.0, 1.0, "or_greater") var explosion_radius: float = 0

@export_group("掉落")
# 敌人死亡有概率掉落道具
@export_range(0.0, 1.0, 0.01) var pickup_drop_chance: float = 0.3
# 允许掉落道具列表
@export var pickup_drop_configs: Array[PickupConfig] = [
	preload("res://resources/config/pickup_speed.tres"),
	preload("res://resources/config/pickup_rapid.tres"),
	preload("res://resources/config/pickup_spiral.tres"),
]
