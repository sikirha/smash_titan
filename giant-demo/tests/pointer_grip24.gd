extends SceneTree

const DT := 1.0 / 60.0
var game
var player
var host
var rig
var failures := 0
var checks := 0

func _initialize():
	run.call_deferred()

func expect(ok: bool, description: String) -> void:
	checks += 1
	failures += int(not ok)
	print("PASS " if ok else "FAIL ", description)

func tick(count := 1) -> void:
	for i in count:
		game._process(DT)
		game._physics_process(DT)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event, true)

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)

func point(world: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	event.position = game.camera.unproject_position(world)
	event.global_position = event.position
	event.relative = event.position - game.aim_screen
	root.push_input(event, true)

func click() -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = game.aim_screen
		event.global_position = event.position
		event.pressed = down
		root.push_input(event, true)

func setup(dino := false, player_kg := 12.0, host_kg := 900.0) -> void:
	if dino:
		game.start_tail_practice()
	else:
		game.start_game(1)
	await physics_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.clear_input()
	player = game.fighters[0]
	var slot := 5 if dino else 1
	host = game.fighters[slot]
	rig = game.models[slot]
	if dino:
		game.tail_practice_waiting = false
		for i in range(1, game.fighters.size()):
			if i != slot:
				game.fighters[i].enter_action("out")
				game.fighters[i].hide()
		host.stun_left = 9.0
		host.stun_span = 9.0
	else:
		player.configure(player_kg, Vector2.UP)
		host.configure(host_kg, Vector2.UP)
		host.position = Vector3(0, 0, 1)
		player.position = Vector3(0, 0, 4)
	game.field.rock.position = Vector3(-9, 0.48, 6)
	for i in 8:
		game.models[0].sync(DT, player)
		rig.sync(DT, host)
	game.focus_point = host.position + Vector3.UP * 1.15 * host.size_factor
	game.camera.size = 12.0
	game.camera_pose()

func aim_joint(id: String) -> bool:
	var joint: Dictionary = host.joint_sample(id)
	if joint.is_empty():
		return false
	for spread in [0.0, 0.45, 0.83]:
		for a in 12:
			var angle := TAU * float(a) / 12.
			var offset: Vector3 = game.camera.global_basis.x * cos(angle) + game.camera.global_basis.y * sin(angle)
			point(joint.center + offset * joint.radius * spread)
			var hit: Dictionary = game.grab_selection(game.aim_screen)
			if hit.get("target") == host and hit.get("joint") == id:
				return true
			if spread == 0.0:
				break
	return false

func expose(id: String) -> bool:
	for angle in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8]:
		host.facing = Vector2.UP.rotated(TAU * angle / 16.)
		rig.gait_valid = false
		for i in 5:
			rig.sync(DT, host)
		if aim_joint(id):
			return true
	return false

func place_behind(id: String, distance: float) -> void:
	var joint: Dictionary = host.joint_sample(id)
	var f: Vector2 = host.facing
	player.position = Vector3(joint.center.x - f.x * distance, 0, joint.center.z - f.y * distance)
	player.facing = f
	game.models[0].gait_valid = false
	game.models[0].sync(DT, player)
	game.focus_point = host.position.lerp(player.position, 0.30) + Vector3.UP * host.size_factor
	game.camera_pose()

func held_joint() -> String:
	var link = player.link_owner
	if not is_instance_valid(link) or link.partner != host:
		return ""
	return link.ride_joint if link.connection == "ride" else link.grip_joint

func approach(dino: bool) -> void:
	await setup(dino)
	var id := "tail_2" if dino else "left_heel"
	var seen := aim_joint(id) if dino else expose(id)
	expect(seen, "camera points at actual surface of " + id)
	if not seen:
		return
	place_behind(id, 6.5)
	expect(aim_joint(id), "distant " + id + " pick survives player reposition")
	var original: Vector3 = host.joint_sample(id).center
	var original_body: Vector2 = host.planar_position()
	var peak_motion := 0.
	var start: Vector3 = player.position
	tap(KEY_R)
	point(player.position + Vector3(-5, 0, 5))
	var frames := 0
	var towards: Vector2 = host.facing.orthogonal()
	for frame in 360:
		if frame < 100:
			host.position += Vector3(towards.x, 0, towards.y) * DT * 0.75
			peak_motion = maxf(peak_motion, original_body.distance_to(host.planar_position()))
		tick()
		frames = frame + 1
		if player.link_owner != null:
			break
	var family := "moving dinosaur" if dino else "moving arena giant"
	var current: Vector3 = host.joint_sample(id).center
	print("APPROACH ", family, " frames=", frames, " moved=", player.position.distance_to(start), " target motion=", peak_motion, " joint delta=", original.distance_to(current), " state=", player.state, " held=", held_joint(), " at=", player.position, " wanted=", current)
	expect(player.position.distance_to(start) > 3. and peak_motion > 0.45 and held_joint() == id, "one R follows " + family + " and grabs " + id + " with pointer on empty ground")
	if dino or held_joint() != id:
		return
	tick(12)
	var aimed := aim_joint("left_ankle")
	expect(aimed, "adjacent ankle can be pointed at while clinging")
	if aimed:
		tap(KEY_R)
		tick(20)
		expect(held_joint() == "left_ankle", "mounted R transfers grip to adjacent pointed ankle")

func attack() -> void:
	await setup(true)
	var initial: float = host.mass
	expect(aim_joint("tail_2"), "visible dinosaur tail is also a valid attack target")
	game._process(DT)
	expect(rig.hover_mesh != null and rig.hover_mesh.material_override == rig.hover_skin, "hover tints the dinosaur tail mesh")
	key(KEY_SPACE, true)
	click()
	var attacked := false
	for i in 30:
		tick()
		attacked = attacked or player.state in ["punch", "shove", "pound"]
	print("CLICK action=", attacked, " mass=", initial, " -> ", host.mass, " state=", player.state)
	expect(attacked or host.mass < initial, "first short left click at body immediately attacks")
	point(player.position + Vector3(-5, 0, 4))
	tick(8)
	expect(rig.hover_mesh == null and not game.hud.prop_hint.text.contains("선택"), "cursor leaving skin clears the grip hover and selection prompt")

func fallback() -> void:
	await setup(false, 8., 1000.)
	if not expose("neck"):
		expect(false, "neck is visible to test high aim")
		return
	var foot: Dictionary = host.joint_sample("left_heel")
	place_behind("left_heel", foot.radius + 0.38 * player.size_factor)
	key(KEY_SPACE, true)
	expect(aim_joint("neck"), "tiny player can point at the giant's high neck while by the heel")
	tap(KEY_R)
	for i in 64:
		tick()
		if player.link_owner != null: break
	var part: String = "" if player.link_owner == null else player.link_owner.ride_part
	print("FALLBACK aimed=neck held=", held_joint(), " part=", part)
	expect(part == "legs", "R on unreachable neck takes reachable leg on same giant")

func jump(use_r: bool, gap: float) -> Dictionary:
	await setup(false, 12., 1000.)
	var id := "left_thigh"
	if not expose(id): return {}
	place_behind(id, gap)
	if not aim_joint(id): return {}
	if not use_r:
		click()
		key(KEY_SPACE, true)
		tick(55)
		key(KEY_SPACE, false)
		place_behind(id, gap)
	player.move_speed = 6.6
	player.drive = player.facing * 6.6
	player.enter_action("run")
	var bearing: Vector2 = player.facing
	point(player.position + Vector3(bearing.x, 0, bearing.y) * 24.)
	tap(KEY_E)
	var in_air := false
	var presses := 0
	for i in 76:
		if player.state == "jump":
			in_air = true
			if use_r and i % 4 == 2 and aim_joint(id):
				tap(KEY_R)
				presses += 1
		tick()
		if player.link_owner != null:
			break
	return {"jump":in_air, "joint":held_joint(), "linked":player.link_owner != null, "presses":presses}

func default_targets() -> void:
	await setup(false, 100., 100.)
	player.position = Vector3(0, 0, 2.25)
	player.facing = Vector2.UP
	game.models[0].sync(DT, player)
	key(KEY_SPACE, true)
	point(host.joint_sample("chest").center)
	var body: Dictionary = game.grab_selection(game.aim_screen)
	expect(body.get("target") == host and not body.has("joint"), "ordinary same-size giant is a whole-body target")
	tap(KEY_R)
	for i in 45:
		tick()
		if player.link_owner != null: break
	expect(player.link_owner != null, "R still grabs an ordinary opponent")
	await setup(false, 100., 100.)
	game.move_prop(game.field.rock, player.position + Vector3(1.1, 0.48, 0))
	await physics_frame
	key(KEY_SPACE, true)
	point(game.field.rock.position)
	var rock: Dictionary = game.grab_selection(game.aim_screen)
	expect(rock.get("item") == game.field.rock, "real pointer finds movable rock surface")
	tap(KEY_R)
	tick(12)
	expect(game.held_prop == game.field.rock, "R picks up pointed rock")

func run():
	game = load("res://arena.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await approach(false)
	await approach(true)
	await fallback()
	await attack()
	var free: Dictionary = await jump(false, 3.55)
	print("FREE JUMP ", free)
	expect(free.get("jump", false) and not free.get("linked", true), "clicking an exposed part then jumping alone never auto-grabs")
	var air: Dictionary = {}
	for gap in [3.55, 2.5, 4.5, 1.65, 5.6]:
		air = await jump(true, gap)
		if air.get("joint") == "left_thigh": break
	print("AIR R ", air)
	expect(air.get("jump", false) and air.get("presses", 0) > 0 and air.get("joint") == "left_thigh", "airborne R physically catches pointed thigh")
	await default_targets()
	game.queue_free()
	for frame in 3: await physics_frame
	print("POINTER GRIP 24 ", checks, " checks / ", failures, " failures")
	quit(failures)
