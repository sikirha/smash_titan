extends SceneTree

const DT := 1.0 / 60.0
var game
var actor
var target
var checks := 0
var failures := 0
var giant_flight_distance := 0.
var giant_flight_time := 0.

func _initialize(): run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	failures += int(not condition)
	print("PASS " if condition else "FAIL ", label)

func tick(count := 1) -> void:
	for frame in count:
		game._process(DT)
		game._physics_process(DT)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	root.push_input(event, true)

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)

func point(location: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	event.position = game.camera.unproject_position(location)
	event.global_position = event.position
	event.relative = event.position - game.aim_screen
	root.push_input(event, true)

func right(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = down
	event.position = game.aim_screen
	event.global_position = event.position
	root.push_input(event, true)

func prepare(other_mass: float, frontal := false, arena_mode := 1):
	game.start_game(arena_mode)
	await physics_frame
	actor = game.fighters[0]
	target = game.fighters[1]
	actor.configure(100.0, Vector2.RIGHT)
	target.configure(other_mass, Vector2.LEFT if frontal else Vector2.RIGHT)
	actor.position = Vector3(-1.4, 0, 1)
	target.position = actor.position + Vector3.RIGHT * (1.45 if other_mass >= 12.5 else 1.2)
	if game.fighters.size() > 2:
		game.fighters[2].position = Vector3(14, 0, 8)
		game.models[2].sync(DT, game.fighters[2])
	game.field.rock.position = Vector3(8, game.field.ROCK_RADIUS, -7)
	game.models[0].sync(DT, actor)
	game.models[1].sync(DT, target)
	game.focus_point = actor.position + Vector3.RIGHT + Vector3.UP
	game.camera_pose()
	key(KEY_SPACE, true)
	point(target.joint_sample("chest").center)
	tap(KEY_R)
	for frame in 75:
		tick()
		if actor.link_owner != null: break
	var found: bool = actor.link_owner != null and actor.link_owner.partner == target
	check(found, "R grabs %s kg arena giant, frontal=%s mode=%s" % [other_mass, frontal, arena_mode])
	return found

func small() -> void:
	if not await prepare(8.): return
	var link = actor.link_owner
	var left := INF
	var rightmost := -INF
	var peak := 0.
	var travel := Vector2.ZERO
	for i in 190:
		var heading := Vector2.RIGHT.rotated(1.45 * sin(i * .083))
		point(actor.position + Vector3(heading.x, 0., heading.y) * 4.5)
		var last: Vector2 = target.planar_position()
		tick()
		if actor.link_owner != link: break
		travel = (target.planar_position() - last) / DT
		peak = maxf(peak, travel.length())
		left = minf(left, target.position.z - actor.position.z)
		rightmost = maxf(rightmost, target.position.z - actor.position.z)
	print("SWISH span=", rightmost - left, " speed=", peak)
	check(actor.link_owner == link and peak > 2.5 and rightmost - left > .60, "light captive follows both cursor reversals for three seconds")
	if actor.link_owner != link: return
	right(true)
	tick()
	check(actor.link_owner == null and target.state == "launched", "below half height, RMB press immediately releases")
	right(false)

func size_limits() -> void:
	if not await prepare(12.49): return
	right(true)
	for i in 6:
		tick()
		if actor.link_owner == null: break
	check(actor.link_owner == null and target.state == "launched", "just below half-height uses one-hand flick")
	right(false)
	if not await prepare(130.): return
	right(true)
	tick(2)
	check(target.state != "launched", "a 30 percent heavier giant cannot be flung on RMB press")
	right(false)

func spin_giant(other_mass: float, frames: int, front := false, mode := 1) -> float:
	giant_flight_distance = 0.
	giant_flight_time = 0.
	if not await prepare(other_mass, front, mode): return -1.
	var link = actor.link_owner
	var start: Vector2 = actor.planar_position()
	var last: Vector2 = target.planar_position()
	var radial: Vector2 = last - start
	var travel := Vector2.ZERO
	var early := 0.
	var middle := 0.
	var late := 0.
	var orbit := 0.
	var max_drift := 0.
	right(true)
	for i in frames:
		tick()
		if actor.link_owner != link: break
		var pos: Vector2 = target.planar_position()
		var next: Vector2 = pos - actor.planar_position()
		var turn := radial.angle_to(next)
		orbit += turn
		if i >= 6 and i < 18: early += absf(turn) / (12. * DT)
		if i >= 60 and i < 72: middle += absf(turn) / (12. * DT)
		if i >= frames - 12: late += absf(turn) / (12. * DT)
		travel = (pos - last) / DT
		last = pos
		radial = next
		max_drift = maxf(max_drift, start.distance_to(actor.planar_position()))
	var label := "%s kg (%d frames, frontal=%s, mode=%s)" % [other_mass, frames, front, mode]
	print("GIANT ORBIT ", label, " orbit=", orbit, " rate=", [early, middle, late], " drift=", max_drift)
	check(actor.link_owner == link and link.spin_active, "holding RMB retains physically eligible giant " + label)
	if actor.link_owner != link or not link.spin_active: return -1.
	if frames > 120:
		check(middle > early + .40 and late > middle + .15 and absf(orbit) > TAU, "fixed cursor winds through a full orbit and gains speed across wind-up " + label)
	check(max_drift < .80 * actor.size_factor, "thrower keeps planted pivot " + label)
	right(false)
	tick()
	var velocity: Vector2 = target.recoil
	print("GIANT FLIGHT ", label, " tangent=", travel, " actual=", velocity)
	check(actor.link_owner == null and target.link_owner == null and target.state == "launched" and target.throw_source == actor, "RMB release launches the target " + label)
	check(velocity.normalized().dot(travel.normalized()) > .68 and absf(velocity.normalized().dot(radial.normalized().orthogonal())) > .64, "release follows observed trajectory tangent " + label)
	var origin: Vector2 = target.planar_position()
	for i in 120:
		tick()
		giant_flight_distance = target.planar_position().distance_to(origin)
		giant_flight_time = (i + 1) * DT
		if target.state != "launched": break
	print("GIANT RANGE ", label, " ground displacement=", giant_flight_distance, " airtime=", giant_flight_time)
	return velocity.length()

func base_power() -> float:
	return 10.0 * pow(actor.mass / 100.0, .48) * (1.0 + 4.0 * clampf(actor.move_speed / actor.TOP_SPEED, 0., 1.))

func prop_setup(structure: bool, mass := 100.):
	game.start_game(1)
	await physics_frame
	actor = game.fighters[0]
	target = game.fighters[1]
	actor.configure(mass, Vector2.RIGHT)
	target.position = Vector3(13, 0, -8)
	actor.position = Vector3(-4, 0, 1)
	var item = game.field.rock
	if structure:
		item = game.arena.pillars[1]
		actor.position = Vector3(3.8, 0., 1.9)
	else:
		item.position = actor.position + Vector3(1.2, game.field.ROCK_RADIUS, 0)
	game.models[0].sync(DT, actor)
	game.models[1].sync(DT, target)
	game.focus_point = actor.position + Vector3.RIGHT + Vector3.UP
	game.camera_pose()
	key(KEY_SPACE, true)
	var center: Vector3 = item.position if not structure else item.position + Vector3.UP * item.height * .5
	point(center)
	tap(KEY_R)
	for frame in 65:
		tick()
		if game.held_prop == item: break
	check(game.held_prop == item, "R picks " + ("29 kg pillar" if structure else "18 kg rock"))
	if game.held_prop != item: return null
	tick(45)
	return item

func power_lifecycle() -> void:
	var rock = await prop_setup(false)
	if rock == null: return
	target.facing = Vector2.LEFT
	target.configure(150., Vector2.LEFT)
	var advantaged: int = actor.attack_band_against(target)
	actor.fall(Vector2.RIGHT, 1.)
	tick(2)
	var unarmed: int = actor.attack_band_against(target)
	check(game.held_prop == null and is_equal_approx(actor.combat_power(), base_power()), "knockdown drops prop and clears power")
	check(advantaged == 0 and unarmed > advantaged, "held power changes actual opponent advantage band")
	var meal = await prop_setup(false, 320.)
	if meal == null: return
	var initial: float = actor.mass
	tap(KEY_R)
	tick(86)
	check(game.held_prop == null and not meal.visible and is_equal_approx(actor.mass - initial, 2. * game.field.ROCK_MASS), "R swallows small rock and credits exactly double nutrition")
	check(is_equal_approx(actor.combat_power(), base_power()), "after swallowing only the new body mass contributes power")

func charging_impact() -> void:
	var rock = await prop_setup(false)
	if rock == null: return
	target.configure(100., Vector2.LEFT)
	target.position = actor.position + Vector3.RIGHT * 6.5
	game.models[1].sync(DT, target)
	var initial: float = target.mass
	var spacing := 0.
	key(KEY_SPACE, false)
	for i in 170:
		point(actor.position + Vector3.RIGHT * 9.)
		tick()
		if target.mass < initial:
			spacing = actor.planar_position().distance_to(target.planar_position())
			break
	print("CHARGING IMPACT loss=", initial - target.mass, " separation=", spacing, " body radii=", actor.radius() + target.radius())
	check(target.mass < initial and spacing > actor.radius() + target.radius() + .12, "running held rock hits rival ahead of the thrower's torso")

func walking_spin(with_item: bool) -> void:
	var item
	if with_item:
		item = await prop_setup(false)
		if item == null: return
	elif not await prepare(100.): return
	var link = actor.link_owner
	right(true)
	tick(32)
	var origin: Vector2 = actor.planar_position()
	var direction := Vector2.DOWN
	key(KEY_SPACE,false)
	for i in 95:
		point(actor.position + Vector3(direction.x,0.,direction.y)*6.)
		tick()
		if (game.held_prop!=item if with_item else actor.link_owner!=link): break
	var displacement: Vector2 = actor.planar_position()-origin
	var label := "rock" if with_item else "arena giant"
	check(displacement.dot(direction)>.5 and displacement.normalized().dot(direction)>.8,"RMB wind-up walks in ground cursor direction with "+label)
	key(KEY_SPACE,true)
	tick(44)
	var brake_at: Vector2 = actor.planar_position()
	var stopped_angle := 0.
	var last: Vector2 = Vector2(item.position.x,item.position.z) if with_item else target.planar_position()
	var radial := last-brake_at
	for i in 55:
		tick()
		var current: Vector2 = Vector2(item.position.x,item.position.z) if with_item else target.planar_position()
		var next: Vector2 = current - actor.planar_position()
		stopped_angle+=radial.angle_to(next)
		radial=next
	var drift: float = actor.planar_position().distance_to(brake_at)
	print("MOBILE WIND ",label," planned dir=",direction," moved=",displacement," post-stop drift=",drift," continued turn=",stopped_angle)
	check(drift<.20*actor.size_factor and absf(stopped_angle)>2.,"Space plants feet and keeps spinning "+label)
	right(false)
	tick(4)
	check((game.held_prop==null and game.field.momentum.length()>2.) if with_item else (actor.link_owner==null and target.state=="launched" and target.recoil.length()>2.),"release after walking and planting still throws "+label)

func item_test(frames: int, structure := false) -> float:
	var item = await prop_setup(structure)
	if item == null: return -1.
	var weight: float = game.prop_mass(item)
	check(is_equal_approx(actor.combat_power() - base_power(), 2. * weight), "carried %s kg adds exactly %s power at rest" % [weight, weight * 2.])
	if not structure:
		key(KEY_SPACE, false)
		point(actor.position + Vector3.RIGHT * 8.)
		tick(56)
		var axis: Vector2 = Vector2(item.position.x, item.position.z) - actor.planar_position()
		var palm: Vector3 = (Vector3(actor.joint_sample("left_hand").center) + Vector3(actor.joint_sample("right_hand").center)) * .5
		print("CARRY ", actor.move_speed, "m/s in front ", axis.dot(actor.facing), " palms gap ", item.position.distance_to(palm), " power ", actor.combat_power())
		check(actor.move_speed > 1. and axis.normalized().dot(actor.facing) > .90 and axis.dot(actor.facing) > .43 * actor.size_factor, "running carries rock in front of the chest")
		check(item.position.distance_to(palm) < game.field.ROCK_RADIUS + .23 * actor.size_factor, "hands stay on the running rock")
		check(is_equal_approx(actor.combat_power() - base_power(), 2. * weight), "running combat power adds weight only once")
		key(KEY_SPACE, true)
		tick(60)
	var start: Vector2 = actor.planar_position()
	var last := Vector2(item.position.x, item.position.z)
	var radial := last - start
	var travel := Vector2.ZERO
	var orbit := 0.
	var early := 0.
	var middle := 0.
	var late := 0.
	right(true)
	for i in frames:
		tick()
		if game.held_prop != item: break
		var pos := Vector2(item.position.x, item.position.z)
		var next: Vector2 = pos - actor.planar_position()
		var turn := radial.angle_to(next)
		orbit += turn
		if i >= 6 and i < 18: early += absf(turn) / (12. * DT)
		if i >= 60 and i < 72: middle += absf(turn) / (12. * DT)
		if i >= frames - 12: late += absf(turn) / (12. * DT)
		travel = (pos - last) / DT
		last = pos
		radial = next
	print("PROP ORBIT ", weight, "kg ", frames, " frames rate=", [early, middle, late], " orbit=", orbit)
	if frames > 120:
		check(middle > early + .4 and late > middle + .15 and absf(orbit) > TAU, "RMB alone continuously accelerates %s kg around thrower" % weight)
	check(game.held_prop == item and is_equal_approx(actor.combat_power() - base_power(), 2. * weight), "bonus remains applied during wind-up")
	right(false)
	tick()
	var velocity: Vector3 = game.field.momentum if not structure else Vector3.ZERO
	if structure and not game.flying_props.is_empty(): velocity = game.flying_props.back().velocity
	var planar := Vector2(velocity.x, velocity.z)
	print("PROP LAUNCH ", weight, "kg ", frames, " frames tangent=", travel, " velocity=", velocity)
	check(game.held_prop == null and is_equal_approx(actor.combat_power(), base_power()), "release clears bonus in launch frame")
	check(planar.length() > .25 and planar.normalized().dot(travel.normalized()) > .65 and absf(planar.normalized().dot(radial.normalized().orthogonal())) > .6, "prop leaves the hand tangentially with measured direction")
	return planar.length()

func run():
	game = load("res://arena.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	if not game.has_method("start_game"):
		check(false, "arena scene has a valid game script")
		quit(1)
		return
	game.set_process(false)
	game.set_physics_process(false)
	await small()
	await size_limits()
	var short: float = await spin_giant(100., 22)
	var short_range := giant_flight_distance
	var long: float = await spin_giant(100., 204)
	var long_range := giant_flight_distance
	check(short > 0. and long > short * 1.4, "longer wind-up throws equal giant significantly faster")
	check(short_range > .1 and long_range > short_range * 1.4, "longer wind-up flings giant farther before landing on arena floor")
	await spin_giant(12.5, 192)
	await spin_giant(100., 105, true)
	await spin_giant(50., 105, false, 0)
	var slow: float = await item_test(22)
	var fast: float = await item_test(204)
	check(slow > .25 and fast > slow * 1.4, "longer wind-up throws rock significantly faster")
	await item_test(192, true)
	await power_lifecycle()
	await charging_impact()
	await walking_spin(false)
	await walking_spin(true)
	print("ARENA THROW21 ", checks, " checks / ", failures, " failures")
	for sound in game.sounds + game.step_sounds: sound.stop()
	game.queue_free()
	var until := Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < until: await process_frame
	quit(failures)
