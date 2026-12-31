extends RefCounted
## Pure data configuration for the 2-phase Boss "Wuwang Shadow" (无妄煞影).
## All timings are calibrated for 60 Hz physics.

const ARENA_WIDTH: int = 880
const FLOOR_Y: int = 240
const LEFT_BOUND: float = 48.0
const RIGHT_BOUND: float = 832.0
const LEFT_PLATFORM := Rect2i(112, 164, 152, 16)
const RIGHT_PLATFORM := Rect2i(616, 164, 152, 16)

const BASE_HP: float = 720.0
const MAX_POISE: float = 120.0
const PHASE2_THRESHOLD: float = 0.50
const KNEEL_DURATION: float = 2.20
const POISE_REGEN_DELAY: float = 3.20
const POISE_REGEN_RATE: float = 14.0
const PHASE2_TRANSITION_TIME: float = 1.05
const KILL_SEQUENCE_TIME: float = 1.15

# Move 1: 3-Hit Iai Dash Combo (三连居合突刺)
const IAI_WINDUP_P1: float = 0.38
const IAI_WINDUP_P2: float = 0.34
const IAI_ACTIVE: float = 0.14
const IAI_BETWEEN: float = 0.30
const IAI_RECOVERY: float = 0.72
const IAI_DASH_SPEED: float = 390.0
const IAI_REACH: float = 76.0
const IAI_DAMAGE: float = 16.0
const IAI_PARRY_POISE: float = 35.0

# Move 2: Leaping Fan Wisps (跃空扇形鬼火)
const LEAP_WINDUP: float = 0.42
const LEAP_RECOVERY: float = 0.58
const LEAP_APEX_Y: float = 124.0
const WISP_ANGLES: Array[float] = [-0.52, -0.26, 0.0, 0.26, 0.52]
const WISP_DAMAGE: float = 14.0

# Move 3: Unparryable Wall-Breaker Charge (蓄力破墙冲锋斩)
const CHARGE_WINDUP: float = 0.62
const CHARGE_LOCK_AT: float = 0.42
const CHARGE_SPEED: float = 500.0
const CHARGE_WALL_STUN: float = 0.88
const CHARGE_DAMAGE: float = 28.0
const CHARGE_REACH: float = 52.0

# Move 4 (Phase 2): Teleport Backstab Slash (瞬移背刺斩)
const TELEPORT_VANISH: float = 0.22
const TELEPORT_SLASH_DELAY: float = 0.35
const TELEPORT_ACTIVE: float = 0.14
const TELEPORT_RECOVERY: float = 0.55
const TELEPORT_DAMAGE: float = 20.0
const TELEPORT_REACH: float = 72.0
const TELEPORT_OFFSET: float = 46.0

# Move 5 (Phase 2): Crimson Plum Flame Pillars (红梅地火柱阵)
const PILLAR_CAST: float = 0.36
const PILLAR_WARN: float = 0.55
const PILLAR_ACTIVE: float = 0.45
const PILLAR_RECOVERY: float = 0.62
const PILLAR_WIDTH: float = 48.0
const PILLAR_HEIGHT: float = 172.0
const PILLAR_DAMAGE: float = 18.0
const PILLAR_COUNT: int = 5
const PILLAR_STAGGER: float = 0.22

const P1_MOVES: Array[StringName] = [&"iai_triple", &"leap_wisps", &"wall_charge"]
const P2_MOVES: Array[StringName] = [&"iai_triple", &"teleport_backstab", &"flame_pillars", &"wall_charge", &"leap_wisps"]


static func next_rng(state: int) -> int:
	var s: int = state if state > 0 else 133791
	return (s * 48271) % 2147483647


static func safe_teleport_x(player_x: float, player_facing: float) -> float:
	# Place behind the player at TELEPORT_OFFSET; if against wall, flip to clear front side.
	var behind: float = player_x - player_facing * TELEPORT_OFFSET
	if behind >= LEFT_BOUND + 12.0 and behind <= RIGHT_BOUND - 12.0:
		return behind
	var alt: float = player_x + player_facing * (TELEPORT_OFFSET + 8.0)
	return clampf(alt, LEFT_BOUND + 12.0, RIGHT_BOUND - 12.0)


static func resolve_teleport_landing(planned_x: float, player_x: float, player_facing: float) -> float:
	# Secondary occupancy check right before materialization: if player moved onto the
	# locked mark during vanish, step cleanly outside overlap distance inside arena bounds!
	var min_gap: float = 38.0
	if absf(planned_x - player_x) >= min_gap:
		return clampf(planned_x, LEFT_BOUND + 12.0, RIGHT_BOUND - 12.0)
	var pref_dir: float = -1.0 if planned_x <= player_x else 1.0
	if is_equal_approx(planned_x, player_x):
		pref_dir = -player_facing if player_facing != 0.0 else -1.0
	var primary: float = player_x + pref_dir * min_gap
	if primary >= LEFT_BOUND + 12.0 and primary <= RIGHT_BOUND - 12.0:
		return primary
	var fallback: float = player_x - pref_dir * min_gap
	return clampf(fallback, LEFT_BOUND + 12.0, RIGHT_BOUND - 12.0)


static func build_pillar_layout(player_x: float, rng_val: int) -> Array[Dictionary]:
	# 5 pillars across the floor with a guaranteed >=130px safe refuge corridor
	# AND keeping at least one side platform completely unobstructed.
	var left_safe: bool = (rng_val % 2) == 0
	var xs: Array[float] = []
	if left_safe:
		# Safe refuge on left floor (60..220) + left platform (112..264)
		xs = [280.0, 396.0, 512.0, 628.0, 744.0]
	else:
		# Safe refuge on right floor (660..820) + right platform (616..768)
		xs = [136.0, 252.0, 368.0, 484.0, 600.0]
	# Sweep from left-to-right or right-to-left depending on player side for thrilling rhythm
	if player_x > float(ARENA_WIDTH) * 0.5:
		xs.reverse()
	var out: Array[Dictionary] = []
	for i: int in xs.size():
		out.append({
			"x": xs[i],
			"delay": float(i) * PILLAR_STAGGER,
			"warn": PILLAR_WARN,
			"life": PILLAR_ACTIVE,
			"age": 0.0,
			"hit_done": false,
		})
	return out
