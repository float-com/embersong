extends Node
## Global visual, audio and persistence notifications.

signal damage_number(position: Vector2, amount: float, kind: StringName)
signal combat_bubble(position: Vector2, message: String)
signal screen_shake(direction: Vector2, strength: float)
signal shockwave_requested(position: Vector2, strength: float)
signal outfit_changed(outfit_id: StringName)
signal perfect_parry
signal enemy_defeated(enemy_id: StringName)
signal player_defeated
signal achievement_unlocked(id: StringName)
signal save_completed(slot: int, layer: StringName)
signal save_recovered(slot: int, layer: StringName)

# Rich contextual signals for M3B achievements, Boss fight, and Hub integration.
signal parry_resolved(payload: Dictionary)
signal parry_whiffed(payload: Dictionary)
signal enemy_killed_detail(payload: Dictionary)
signal seal_detonated(payload: Dictionary)
signal ultimate_cast_detail(payload: Dictionary)
signal wall_slam_triggered(payload: Dictionary)
signal coupon_triggered(payload: Dictionary)
signal curse_lifted(payload: Dictionary)
signal boss_defeated(payload: Dictionary)
signal secret_room_entered(payload: Dictionary)
signal weapon_formally_equipped(payload: Dictionary)
