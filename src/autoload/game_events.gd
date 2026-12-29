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
