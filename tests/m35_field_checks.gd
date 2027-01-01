extends "res://tests/m2_suite.gd"
## M3.5 field checks: 3 sub-biome scenes, climbable chains, breakable stone floor slabs,
## scroll choice modal, reforge furnace modal and cold-reload persistence.

const Synergy = preload("res://src/core/synergy_catalog.gd")
const ClimbChain = preload("res://src/world/climb_chain.gd")
const BreakableFloor = preload("res://src/world/breakable_floor.gd")

var trip: Run
var game: Builder
var screen: SubViewport


func exercise() -> bool:
	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	screen.world_2d = World2D.new()
	add_child(screen)
	await _sub_biomes()
	await _chain_climbing()
	await _breakable_floor_breach()
	await _scroll_and_reforge_modals()
	return true


func _enter(id: String, value: int = 7726) -> void:
	if is_instance_valid(game):
		game.free()
	HitstopManager.clear()
	InputRouter.clear()
	trip = Run.new()
	trip.start(value, {}, Gen.M35)
	trip.current = id
	trip.visits[id] = Run.Visit.new()
	game = Builder.new()
	game.save_slot = 2
	game.run = trip
	screen.add_child(game)
	_freeze_foes()


func _freeze_foes() -> void:
	for foe: Enemy in game.level.foes:
		foe.set_physics_process(false)


func _find_room(kind: String) -> String:
	var g := Gen.new()
	g.generate(7726, Gen.M35)
	var ids: Array[String] = g.rooms.keys()
	ids.sort()
	for id: String in ids:
		if g.rooms[id].kind == kind:
			return id
	return ""


func _sub_biomes() -> void:
	# 1. Indoor shrine/crypt (AMBUSH)
	var ambush_id: String = _find_room(Gen.AMBUSH)
	_enter(ambush_id)
	var sky := game.level._sky
	var ambient := game.level.get_node("NightAmbient") as CanvasModulate
	var moon := game.level.get_node("Moonlight") as DirectionalLight2D
	_check(sky.biome == Gen.BIOME_INDOOR and sky.get_node_or_null("CryptBackdrop") != null and sky.get_node_or_null("MoonGodRays") != null,
		"indoor room builds stone crypt masonry and moonlight God-Rays")
	_check(not sky._panorama.visible and ambient.color.get_luminance() < 0.25 and moon.energy < 0.30,
		"indoor room hides open sky and deepens CanvasModulate lighting contrast")
	_check(game.level._sconce_lights.size() >= 3, "indoor room mounts flickering wall sconces")
	# 2. Outdoor bamboo hall (BAMBOO_HALL)
	var hall_id: String = _find_room(Gen.BAMBOO_HALL)
	_enter(hall_id)
	sky = game.level._sky
	_check(sky.biome == Gen.BIOME_OUTDOOR and sky.get_node_or_null("GroundMist") != null and sky.get_node_or_null("ForegroundParallax") != null,
		"outdoor room builds ground mist shader and foreground silhouette parallax")
	var fg := sky.get_node("ForegroundParallax") as Node2D
	_check(fg.z_index == 30 and not sky._fg_items.is_empty(), "foreground parallax sits at z=+30 with silhouettes")
	var before_x: float = (sky._fg_items[0]["node"] as Sprite2D).position.x
	sky.set_view(Vector2(620, 155), 256)
	var after_x: float = (sky._fg_items[0]["node"] as Sprite2D).position.x
	_check(after_x != before_x, "foreground parallax pans relative to camera")
	# 3. Tower biome (PAGODA_TOWER)
	var tower_id: String = _find_room(Gen.PAGODA_TOWER)
	_enter(tower_id)
	_check(game.level._sky.biome == Gen.BIOME_TOWER and game.level.chains.size() >= 2,
		"pagoda tower activates tower biome and vertical chains")


func _chain_climbing() -> void:
	var hall_id: String = _find_room(Gen.BAMBOO_HALL)
	_enter(hall_id)
	_check(game.level.chains.size() >= 2, "bamboo hall spawns climbable iron chains")
	var chain: ClimbChain = game.level.chains[0]
	var hero := game.level.player
	hero.position = Vector2(chain.global_position.x, chain.bottom_y)
	hero.velocity = Vector2.ZERO
	var start_y: float = hero.position.y
	# Hold Up to grab and climb the iron chain
	Input.action_press(&"move_up")
	for _i: int in 24:
		await _ticks(1)
	Input.action_release(&"move_up")
	_check(hero.on_chain() and hero.position.y < start_y - 25.0,
		"holding Up grabs iron chain and climbs steadily upward")
	# Jump cleanly dismounts the chain with upward jump velocity
	Input.action_press(&"jump")
	InputRouter.buffer_action(&"jump")
	await _ticks(2)
	Input.action_release(&"jump")
	_check(not hero.on_chain() and hero.velocity.y < -250.0, "Jump cleanly leaps off iron chain")


func _breakable_floor_breach() -> void:
	var hall_id: String = _find_room(Gen.BAMBOO_HALL)
	_enter(hall_id)
	_check(game.level.slabs.size() >= 1, "bamboo hall spawns breakable stone floor slab")
	var slab: BreakableFloor = game.level.slabs[0]
	var hero := game.level.player
	# Equip non-Homa weapon (Butterfly Blades) to prove universal Dive Slam shatters slabs!
	hero.state.equip_weapon(0, Weapons.BLADES)
	hero.refresh_equipment()
	# Place an enemy directly underneath the vaulted slab (in the sunken crypt floor for Layout v3)
	var foe: Enemy = game.level.foes[0]
	foe.reset_training_state()
	foe.position = Vector2(slab.rect.get_center().x, float(game.level.room.bottom_floor()) - 1.0)
	var foe_hp0: float = foe.health
	# Drop from above the slab with Dive Slam
	hero.position = Vector2(slab.rect.get_center().x, slab.rect.position.y - 38.0)
	hero.velocity = Vector2.ZERO
	await _ticks(1)
	_check(hero.use_weapon(0, true) and hero._is_dive, "Butterfly Blades initiates aerial Dive Slam above slab")
	for _i: int in 45:
		await _ticks(1)
		if not slab.intact and hero.position.y > slab.rect.position.y + 32.0:
			break
	_check(not slab.intact and slab.collision_layer == 0, "aerial Dive Slam shatters cracked stone slab")
	_check(hero.position.y > slab.rect.position.y + 32.0, "Hu Tao drops cleanly through breached slab into lower lane")
	_check(foe.health < foe_hp0 and foe.stun_left > 0.0, "slab shatter shockwave damages and stuns enemy below")
	_check(slab.slab_index in trip.visit().broken_slabs, "broken slab recorded in room visit")
	# Cold reload persists broken slab state
	_check(game.checkpoint() == OK, "checkpoint saves broken slab")
	var fresh := Run.new()
	_check(fresh.restore(SaveManager.playable_run(2)), "cold reload restores run with broken slab")
	trip = fresh
	game.run = trip
	game._enter()
	_freeze_foes()
	_check(not game.level.slabs[0].intact and game.level.slabs[0].collision_layer == 0,
		"shattered floor slab stays breached after cold reload")


func _scroll_and_reforge_modals() -> void:
	# 1. Three-color Power Scroll modal in BAMBOO_HALL
	var hall_id: String = _find_room(Gen.BAMBOO_HALL)
	_enter(hall_id)
	var scroll_pt: Stage.Point = null
	for p: Stage.Point in game.level.points:
		if p.type == &"scroll":
			scroll_pt = p
			break
	_check(scroll_pt != null, "bamboo hall holds a 3-color power scroll")
	game.level.player.position = scroll_pt.at - Vector2.DOWN
	_check(game.interact() and game.menu.visible and game.menu.options.size() == 3,
		"interacting with scroll opens 3-card modal")
	var max_before: float = trip.state.max_hp
	game._choice(0) # Choose Crimson
	_check(not game.menu.visible and trip.state.scrolls == [2, 1, 1] and trip.state.max_hp > max_before,
		"choosing Crimson scroll increments level and raises max HP")
	_check(scroll_pt.used, "scroll pedestal marks used after claim")
	# 2. Dual-color Scroll modal in CURSED_CHEST
	var curse_id: String = _find_room(Gen.CURSED_CHEST)
	_enter(curse_id)
	var dual_pt: Stage.Point = null
	for p: Stage.Point in game.level.points:
		if p.type == &"scroll_dual":
			dual_pt = p
			break
	_check(dual_pt != null, "cursed chest room holds a dual-color scroll")
	game.level.player.position = dual_pt.at - Vector2.DOWN
	_check(game.interact() and game.menu.visible and game.menu.options.size() == 2,
		"dual scroll opens 2-card modal")
	game._choice(1)
	_check(not game.menu.visible and (trip.state.scrolls[0] + trip.state.scrolls[1] + trip.state.scrolls[2]) == 4,
		"dual scroll upgrades selected school")
	# 3. Reforge Furnace in SHOP (夜行市)
	var shop_id: String = _find_room(Gen.SHOP)
	_enter(shop_id)
	var furnace: Stage.Point = null
	for p: Stage.Point in game.level.points:
		if p.type == &"reforge":
			furnace = p
			break
	_check(furnace != null, "shop room contains Reforge Furnace")
	trip.state.coins = 120
	game.level.player.position = furnace.at - Vector2.DOWN
	_check(game.interact() and game.menu.visible and game.menu.options.size() == 4,
		"interacting with Reforge Furnace opens 4-slot modal")
	game._choice(0) # Reforge Weapon 1 (25 coins)
	_check(trip.state.coins == 95 and trip.state.reforge_count == 1 and not trip.state.weapon_synergy_list(0).is_empty(),
		"reforging weapon 1 deducts 25 coins and assigns valid synergy")
	game._choice(2) # Reforge Gadget 1 (40 coins)
	_check(trip.state.coins == 55 and trip.state.reforge_count == 2 and not trip.state.gadget_synergy_list(0).is_empty(),
		"reforging gadget 1 deducts 40 coins and assigns valid synergy")
	game._choice(-1) # Close modal
	_check(not game.menu.visible and not furnace.used, "Reforge Furnace remains repeatable after closing")
	# Persist across cold reload
	var reloaded := Run.new()
	_check(reloaded.restore(SaveManager.playable_run(2)) and reloaded.state.reforge_count == 2 and reloaded.state.coins == 55,
		"reforge results persist cleanly across cold reload")
