extends "res://tests/m4d_mobile_ux_checks.gd"
const ChainF = preload("res://src/world/climb_chain.gd")
const MotionF = preload("res://src/entities/player/climb_motion.gd")


func exercise() -> bool:
	var before := Engine.physics_ticks_per_second
	var device := InputRouter.active_device
	screen = SubViewport.new()
	screen.size = Vector2i(1600,720)
	screen.world_2d = World2D.new()
	add_child(screen)
	for hz: int in [60,100]:
		Engine.physics_ticks_per_second = hz
		await _rhythm(hz)
	Engine.physics_ticks_per_second = before
	Input.action_release(&"move_up")
	Input.action_release(&"move_down")
	_clear_field()
	InputRouter.active_device = device
	await _ticks(42)
	return true


func _rhythm(hz: int) -> void:
	_fixture(Vector2(302,239))
	_block(Rect2(0,240,600,48))
	_block(Rect2(210,88,210,12),true)
	var chain := ChainF.new()
	chain.setup(302,76,236)
	field.add_child(chain)
	hero.state.weapon_slots = [Weapons.MAIN_ID,Weapons.CROSSBOW]
	hero.refresh_equipment()
	await _ticks(3)
	Input.action_press(&"move_up")
	await _ticks(2)
	var motion := hero._climb
	_check(hero.on_chain() and motion.visible and motion.backs.size()==2 and motion.backs[0].texture!=null
		and motion.backs[1].texture!=null and motion.backs[0].rotation<-.8 and motion.backs[0].z_index<0
		and hero._gear.all(func(p:Sprite2D)->bool:return not p.visible)
		and hero._weapon_sprites.all(func(p:Sprite2D)->bool:return not p.visible),"both weapons on back")
	var ascent := hero.position.y
	var phase := hero._climb_phase
	var high := -INF
	var low := INF
	var tilt := 0.0
	var left := false
	var right := false
	var swapped := false
	var regular := true
	var clip := Player.Pixel.player_clip(&"wall_slide")
	for i: int in floori(.56*hz):
		var prior := hero._climb_phase
		await _ticks(1)
		regular = regular and hero._climb_phase>prior and hero.on_chain()
		var ratio := hero._sprite.scale.y/clip.world_scale
		high = maxf(high,ratio)
		low = minf(low,ratio)
		tilt = maxf(tilt,absf(hero._sprite.rotation-motion.rock))
		left = left or motion._arms[0].y < motion._arms[1].y
		right = right or motion._arms[0].y > motion._arms[1].y
		swapped = swapped or (motion._arms[0].y-motion._arms[1].y)*(motion._toes[0].y-motion._toes[1].y)<0
	_check(regular and is_equal_approx(hero._climb_phase-phase,(ascent-hero.position.y)*PI/MotionF.STRIDE),
		"phase integrates only real vertical movement at %d"%hz)
	_check(tilt >= deg_to_rad(5.3) and tilt<=deg_to_rad(5.51) and low<.956 and high>1.044
		and motion.grips >= 4 and left and right and swapped, "alternating hand and opposed foot, tilt and stretch")
	Input.action_release(&"move_up")
	await _ticks(2)
	var still := hero._climb_phase
	var sway := motion.rock
	var at := hero.position
	chain.impulse(106)
	await _ticks(ceili(.19*hz))
	_check(hero.position.distance_to(at)<.05 and hero._climb_phase==still and absf(sway-motion.rock)>.015
		and absf(motion.rock-.5*chain.swing_angle)<.02, "breathing stay linked to chain sway")
	Input.action_press(&"move_down")
	await _ticks(ceili(.19*hz))
	_check(motion.slipping and motion.spark_count>6 and not motion.sparks.is_empty() and hero.velocity.y>195,
		"down accelerates and sparks")
	Input.action_release(&"move_down")
	Input.action_press(&"move_up")
	var lift := 0
	var ceiling := 240.0
	for i: int in ceili(hz*1.4):
		await _ticks(1)
		if motion.vault_left>0: lift += 1
		ceiling = minf(ceiling,hero.position.y)
		if lift>0 and hero.is_on_floor() and not hero.on_chain(): break
	Input.action_release(&"move_up")
	await _ticks(3)
	_check(absf(float(lift)/hz-.14)<=1.1/hz and ceiling<82 and hero.is_on_floor()
		and not hero.on_chain() and absf(hero.position.y-88)<.5 and not motion.visible and absf(hero._sprite.rotation)<.001,
		"vault %.3fs y%.2f reaches stable platform"%[float(lift)/hz,hero.position.y])
	Input.action_press(&"move_right")
	await _ticks(ceili(.18*hz))
	_check(hero.is_on_floor() and hero.position.x>319 and not hero.on_chain(),"run immediately after vault")
	Input.action_release(&"move_right")
	print("M4F chain ",hz," Hz stretch=",low,"..",high," tilt=",rad_to_deg(tilt)," vault frames=",lift)
