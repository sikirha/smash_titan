extends SceneTree

const DT := 1.0 / 60.0
const HEALTHY_DURABILITY := 1000.
var game
var wielder
var victim
var weapon
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks += 1
	failures += int(not ok)
	print("PASS " if ok else "FAIL ", label)

func frame():
	game._process(DT)
	game._physics_process(DT)

func key(code: Key, down: bool):
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	root.push_input(e, true)

func point(at: Vector3):
	var e := InputEventMouseMotion.new()
	e.position = game.camera.unproject_position(at)
	e.global_position = e.position
	e.relative = e.position - game.aim_screen
	root.push_input(e, true)

func mouse(button: MouseButton, down: bool):
	var e := InputEventMouseButton.new()
	e.position = game.aim_screen
	e.global_position = e.position
	e.button_index = button
	e.pressed = down
	root.push_input(e, true)

func center() -> Vector3:
	return weapon.global_position if weapon == game.field.rock else weapon.to_global(Vector3.UP * weapon.height * 0.5)

func setup(kind: String, initial_hp := 100.0) -> bool:
	game.start_game(0 if kind == "rock" else (7 if kind == "hunt_rock" else 1))
	await physics_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.clear_input()
	wielder = game.fighters[0]
	victim = game.fighters[1]
	wielder.configure(100., Vector2.RIGHT)
	wielder.position = Vector3(-2.0, 0, 3)
	victim.configure(300. if kind == "hunt_rock" else 100., Vector2.LEFT)
	victim.position = Vector3(3.0, 0, 3)
	victim.stun_span = 20.
	victim.stun_left = 20.
	for i in range(2, game.fighters.size()):
		game.fighters[i].enter_action("out")
		game.fighters[i].hide()
	var is_rock := kind in ["rock", "hunt_rock"]
	if is_rock:
		weapon = game.field.rock
		game.rock_hp = initial_hp
	else:
		weapon = game.arena.pillars[1]
		weapon.hp = initial_hp
		game.field.rock.position = Vector3(-7, 0.48, 7)
	game.move_prop(weapon, wielder.position + Vector3(1.4, 0.48 if is_rock else 0.0, 0))
	for i in range(game.fighters.size()):
		game.models[i].sync(DT, game.fighters[i])
	game.focus_point = wielder.position + Vector3(1., 1., 0.)
	game.camera.size = 10.
	game.camera_pose()
	await physics_frame
	point(center())
	key(KEY_SPACE, true)
	key(KEY_R, true)
	key(KEY_R, false)
	for i in 50:
		frame()
		if game.held_prop == weapon and i > 35: break
	return game.held_prop == weapon

func melee(kind: String, initial_hp: float, distance: float) -> Dictionary:
	if not await setup(kind, initial_hp):
		return {"obtained":false}
	victim.position = wielder.position + Vector3.RIGHT * distance
	game.models[1].sync(DT, victim)
	point(victim.joint_sample("chest").center)
	var before: float = victim.mass
	var before_hp: float = game.rock_hp if kind == "rock" else weapon.hp
	var old_center := center()
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	var peak := 0.
	var first_hit := -1
	var damage := 0.
	var technical := false
	for i in 70:
		frame()
		peak = maxf(peak, center().distance_to(old_center))
		for notice in game.hud.hit_notices:
			technical = technical or (notice.word == "TECHNICAL" and notice.fighter == victim)
		if first_hit < 0 and victim.mass < before - 0.001:
			first_hit = i
			damage = before - victim.mass
	var hp: float = game.rock_hp if kind == "rock" else weapon.hp
	var broken: bool = not weapon.visible if kind == "rock" else weapon.broken
	var layers: int = -1 if kind == "rock" else weapon.collision_layer
	var result := {"obtained":true, "frame":first_hit, "damage":damage, "motion":peak, "hp":hp, "hp_before":before_hp, "broken":broken, "carried":game.held_prop == weapon, "layers":layers, "technical":technical}
	print("MELEE ", kind," at ",distance," ",result)
	return result

func wall() -> void:
	if not await setup("pillar", 0.01):
		expect(false, "pickup for breakable wall test")
		return
	victim.position = Vector3(8, 0, -6)
	var structure = game.arena.houses[0]
	structure.hp = 0.01
	game.move_prop(structure, wielder.position + Vector3(3.2, 0, 0))
	await physics_frame
	var rubble_count: int = game.field.rubble.size()
	point(structure.to_global(Vector3.UP * structure.height * 0.6))
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	var peak_rubble := 0
	var technical := false
	for i in 65:
		frame()
		peak_rubble = maxi(peak_rubble, game.field.rubble.size() - rubble_count)
		for notice in game.hud.hit_notices:
			technical = technical or notice.word == "TECHNICAL"
	print("WALL weapon=",weapon.broken, " wall hp=",structure.hp, " wall broken=",structure.broken, " rubble=",peak_rubble)
	expect(weapon.broken and structure.broken and peak_rubble > 0, "striking destructible masonry breaks both fragile bodies and spawns collectible rubble")
	expect(technical, "breaking static masonry awards TECHNICAL feedback")

func spinning(initial_hp: float) -> Dictionary:
	if not await setup("pillar", initial_hp):
		return {}
	victim.position = Vector3(8, 0, -7)
	game.models[1].sync(DT, victim)
	point(wielder.position + Vector3.RIGHT * 4.)
	mouse(MOUSE_BUTTON_RIGHT, true)
	for i in 110: frame()
	var before: float = victim.mass
	var axis: Vector2 = Vector2(center().x, center().z) - wielder.planar_position()
	axis = axis.rotated(signf(game.prop_turn_rates[wielder]) * 0.85)
	victim.position = wielder.position + Vector3(axis.x, 0, axis.y)
	game.models[1].sync(DT, victim)
	var damage := 0.
	for i in 28:
		frame()
		if victim.mass < before - 0.001:
			damage = before - victim.mass
			break
	var result := {"damage":damage, "broken":weapon.broken, "hp":weapon.hp}
	print("SPIN ",result)
	return result

func thrown(initial_hp: float, kind := "pillar") -> Dictionary:
	if not await setup(kind, initial_hp):
		return {"obtained":false}
	victim.position = Vector3(8, 0, -7)
	game.models[1].sync(DT, victim)
	point(wielder.position + Vector3.RIGHT * 4.)
	mouse(MOUSE_BUTTON_RIGHT, true)
	for i in 120: frame()
	mouse(MOUSE_BUTTON_RIGHT, false)
	frame()
	var is_rock: bool = weapon == game.field.rock
	if (not is_rock and game.flying_props.size() != 1) or game.held_prop != null:
		return {"obtained":true, "released":false}
	# Observe relative impact speed on a breathing dinosaur, forwarding the
	# real collision unchanged so the same normal can be compared across runs.
	var observed := {"closing":0.}
	var original: Callable = game.field.weapon_body_hit
	if kind == "hunt_rock":
		game.field.weapon_body_hit = func(actor, item, hit, speed, reference_speed):
			if hit.fighter == victim: observed.closing = speed
			return original.call(actor, item, hit, speed, reference_speed)
	var velocity: Vector3 = game.field.momentum if is_rock else game.flying_props[0].velocity
	var heading := Vector2(velocity.x, velocity.z).normalized()
	# Stage a stationary target in the path of the actual released projectile.
	var wanted: Vector3 = center() + Vector3(heading.x, 0., heading.y) * 2.
	if kind == "hunt_rock":
		var chest: Vector3 = victim.joint_sample("chest").center
		wanted -= chest - victim.position
	victim.position = Vector3(wanted.x, 0, wanted.z)
	game.models[1].sync(DT, victim)
	var before: float = victim.mass
	var damage := 0.
	for i in 35:
		frame()
		if victim.mass < before - 0.001:
			damage = before - victim.mass
			break
	game.field.weapon_body_hit = original
	var result := {"kind":kind,"obtained":true,"released":true,"speed":velocity.length(),"closing":observed.closing,"damage":damage,"hp":game.rock_hp if is_rock else weapon.hp,"broken":not weapon.visible if is_rock else weapon.broken,"flights":game.flying_props.size()}
	print("THROWN ",result)
	return result

func run():
	game = load("res://arena.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var reach := 2.25
	var durable := await melee("rock", 24., reach)
	expect(durable.get("obtained", false) and durable.get("damage", 0.) > 0., "actual R pickup and LMB swing hit a giant with the arena boulder")
	expect(durable.get("hp", 0.) == 24. and durable.get("carried", false), "duel boulder stays intact in hand after hitting")
	var normal := await melee("pillar", HEALTHY_DURABILITY, reach)
	var broken := await melee("pillar", 0.01, reach)
	expect(normal.get("damage", 0.) > 0. and normal.get("hp", HEALTHY_DURABILITY) < HEALTHY_DURABILITY and normal.get("carried", false), "held masonry wears on an actual hit")
	expect(broken.get("broken", false) and not broken.get("carried", true) and broken.get("layers", 5) == 0, "broken weapon leaves hand and collision world")
	expect(normal.get("damage", 0.) > 0. and is_equal_approx(broken.get("damage", -1.), normal.get("damage", 0.) * 3.), "breaking blow deals triple damage to its opponent")
	expect(broken.get("technical", false) and not normal.get("technical", false), "shattering weapon grades the blow TECHNICAL")
	var miss := await melee("pillar", 0.01, 8.)
	expect(miss.get("damage", -1.) == 0. and not miss.get("broken", true) and miss.get("carried", false) and is_equal_approx(miss.get("hp", 0.), 0.01), "LMB miss preserves fragile weapon and opponent health")
	expect(miss.get("motion", 0.) > .16, "empty swing still physically moves the held object")
	var flying := await thrown(HEALTHY_DURABILITY)
	var shattered := await thrown(0.01)
	expect(flying.get("released", false) and flying.get("damage", 0.) > 0. and flying.get("hp", HEALTHY_DURABILITY) < HEALTHY_DURABILITY, "actual spin release makes projectile wear against a giant")
	expect(shattered.get("broken", false) and shattered.get("flights", -1) == 0, "shattered thrown weapon leaves flight immediately")
	expect(flying.get("damage", 0.) > 0. and is_equal_approx(shattered.get("damage", -1.), flying.get("damage", 0.) * 3.), "shattering projectile deals triple damage")
	var flying_rock := await thrown(24., "rock")
	expect(flying_rock.get("released", false) and flying_rock.get("damage", 0.) > 0. and flying_rock.get("hp", 0.) == 24., "thrown duel boulder can hit without breaking")
	var volcanic := await thrown(HEALTHY_DURABILITY, "hunt_rock")
	var burst := await thrown(0.01, "hunt_rock")
	var normal_blow: float = volcanic.get("damage", 0.) / maxf(0.001, volcanic.get("closing", 0.))
	var breaking_blow: float = burst.get("damage", 0.) / maxf(0.001, burst.get("closing", 0.))
	expect(normal_blow > 0. and burst.get("broken", false) and is_equal_approx(breaking_blow, 3. * normal_blow), "free-flying hunt boulder shatters against a dinosaur for triple damage at matched normal speed")
	var spin := await spinning(HEALTHY_DURABILITY)
	var spin_break := await spinning(0.01)
	expect(spin.get("damage", 0.) > 0. and spin_break.get("broken", false) and is_equal_approx(spin_break.get("damage", -1.), 3. * spin.get("damage", 0.)), "holding RMB spins into the opponent, with triple damage on shatter before throwing")
	await wall()
	game.queue_free()
	for i in 4: await physics_frame
	print("WEAPON HITS 24 ",checks," checks / ",failures," failures")
	quit(failures)
