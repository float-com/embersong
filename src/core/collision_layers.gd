extends RefCounted

const WORLD: int = 1 << 0
const ONEWAY: int = 1 << 1
const PLAYER: int = 1 << 2
const ENEMY: int = 1 << 3
const PLAYER_ATTACK: int = 1 << 4
const ENEMY_ATTACK: int = 1 << 5
const PLAYER_PROJECTILE: int = 1 << 6
const ENEMY_PROJECTILE: int = 1 << 7
const INTERACTABLE: int = 1 << 8

const ONE_WAY: int = ONEWAY
const PLAYER_HIT: int = PLAYER_ATTACK
const ENEMY_HIT: int = ENEMY_ATTACK
