# Study_Game

一个基于 Godot 4.7 开发的俯视角射击生存小游戏，灵感来自《明日方舟》。

感谢 Bilibili UP主 [Voidmatrix](https://space.bilibili.com/3959880) 的视频教程：[BV1UQRwBoEiy](https://www.bilibili.com/video/BV1UQRwBoEiy)

## 玩法

- **移动**: WASD
- **射击**: 方向键（↑↓←→）
- **目标**: 在倒计时结束前存活下来，消灭不断涌来的敌人

## 敌人类型

| 类型 | 特点 |
|------|------|
| 基础敌人 | 均衡的移动速度和生命值 |
| 甲壳敌人 | 高生命值，移动缓慢 |
| 快速敌人 | 低生命值，高速追击 |
| 自爆敌人 | 死亡后爆炸，对周围造成范围伤害 |

## 道具

击杀敌人有概率掉落道具：

| 道具 | 效果 |
|------|------|
| 移速提升 | 短时间内提升移动速度 |
| 速射 | 短时间内提升射击频率 |
| 螺旋弹幕 | 切换为螺旋弹幕 + 浮游炮形态 |

## 技术栈

- Godot 4.7
- GDScript
- 资源系统（Resource）驱动的敌人/道具配置
- 物理层碰撞系统（World / Player / Enemy / Bullet / Pickup）

## 开发

使用 Godot 4.7 打开项目根目录即可。

```
git clone https://github.com/LittleCxwx/study-game.git
```

然后在 Godot 编辑器中导入 `project.godot`。

## 许可

MIT
