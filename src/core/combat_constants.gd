extends RefCounted

const PHYSICS_HZ: int = 60
const MOVE_SPEED: float = 188.0
const SKILL_MOVE_SPEED: float = 220.0
const GROUND_ACCEL: float = 2300.0
const GROUND_DECEL: float = 2700.0
const AIR_ACCEL: float = 1500.0
const AIR_DECEL: float = 620.0
const UP_GRAVITY: float = 980.0
const DOWN_GRAVITY: float = 1540.0
const MAX_FALL_SPEED: float = 480.0
const JUMP_VELOCITY: float = -348.0
const DOUBLE_JUMP_VELOCITY: float = -318.0
const JUMP_CUT: float = 0.48
const WALL_SLIDE_SPEED: float = 65.0
const WALL_JUMP_X: float = 215.0
const WALL_JUMP_Y: float = -335.0
const COYOTE_TIME: float = 0.10
const JUMP_BUFFER: float = 0.12
const ACTION_BUFFER: float = 0.15
const DROP_TIME: float = 0.18
const GLIDE_MAX_FALL_SPEED: float = 82.0

const DASH_SPEED: float = 335.0
const DASH_DURATION: float = 0.21
const DASH_INVINCIBILITY: float = 0.28
const DASH_COOLDOWN: float = 0.42

const LIGHT_HITSTOP: float = 0.035
const HEAVY_HITSTOP: float = 0.065
const PARRY_HITSTOP: float = 0.110
const ULTIMATE_HITSTOP: float = 0.100
const LIGHT_SHAKE: float = 2.5
const HEAVY_SHAKE: float = 5.5
const ULTIMATE_SHAKE: float = 8.5
const PARRY_SLOW_SCALE: float = 0.25
const PARRY_SLOW_DURATION: float = 0.14
const PARRY_VIBRATION_MS: int = 25

const PARRY_WINDOW_FRAMES: int = 11
const PARRY_WINDOW: float = float(PARRY_WINDOW_FRAMES) / float(PHYSICS_HZ)
const PARRY_STUN: float = 1.4
const PARRY_REFLECT_MULTIPLIER: float = 2.5
const PARRY_COOLDOWN: float = 0.75
const PARRY_CHARGE: float = 20.0
const PARRY_CRIT_TIME: float = 1.5

const WALL_SLAM_SPEED: float = 190.0
const WALL_SLAM_DAMAGE: float = 0.25
const WALL_SLAM_STUN: float = 1.0
const RALLY_DURATION: float = 2.8
const RALLY_RECOVERY: float = 0.70

const SKILL_HP_COST: float = 0.25
const SKILL_DURATION: float = 8.0
const SKILL_COOLDOWN: float = 12.0
const SKILL_KILL_BONUS: float = 0.8
const SKILL_KILL_CAP: float = 4.0
const SKILL_FIRE_BONUS: float = 0.45
const SKILL_REACH_MULTIPLIER: float = 1.20
const SKILL_DASH_DAMAGE: float = 9.0
const BLOSSOM_DURATION: float = 6.0
const BLOSSOM_INTERVAL: float = 1.5
const BLOSSOM_STACK_CAP: int = 3
const BLOSSOM_STACK_DAMAGE: float = 3.0
const LOW_HP_THRESHOLD: float = 0.5
const LOW_HP_FIRE_BONUS: float = 0.33
const LOW_HP_SPEED_BONUS: float = 0.12
const CRIT_MULTIPLIER: float = 1.6
const ULTIMATE_ENERGY: float = 100.0
const ULTIMATE_BASE_DAMAGE: float = 58.0
const ULTIMATE_LOW_HP_DAMAGE_BONUS: float = 0.40
const ULTIMATE_HEAL_PER_TARGET: float = 0.08
const ULTIMATE_LOW_HP_HEAL_MULTIPLIER: float = 2.0
const ULTIMATE_HEAL_CAP: int = 5
