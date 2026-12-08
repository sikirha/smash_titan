extends SceneTree
# 영구 성장: 재료 태그, 누적·저장, 노드 개방 조건, 능력 효과, 지면 내려찍기 충격파.

const Growth := preload("res://scripts/growth.gd")
const Duel := preload("res://scripts/duel.gd")
const DT := 1./60.
var g
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func key(code:Key, down:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	root.push_input(e,true)

func fresh_growth() -> Growth:
	var data:=Growth.new()
	data.persist=false
	g.growth=data
	g.hud.growth=data
	return data

func start_hunt() -> void:
	g.start_game(7)
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()

func step(frames:int) -> void:
	for i in frames: g._physics_process(DT)

func data_rules() -> void:
	var data:=Growth.new()
	data.persist=false
	check(not data.can_unlock("reach_1"),"node stays locked without materials")
	data.add("wood",30.)
	check(data.can_unlock("reach_1") and not data.can_unlock("reach_2"),"cost met opens tier 1 only; tier 2 needs its prerequisite")
	check(data.unlock("reach_1") and is_equal_approx(data.totals.wood,0.) and data.has("reach_1"),"unlock spends accumulated wood and records the node")
	check(not data.unlock("reach_1"),"an owned node cannot be bought twice")
	data.add("wood",500.)
	check(data.unlock("reach_2") and is_equal_approx(data.reach_scale(),1.16),"two reach nodes stack to +16%")
	data.add("special",5.)
	data.add("mineral",500.)
	data.add("protein",500.)
	check(not data.can_unlock("quake_plus"),"special node waits for the quake skill")
	check(data.unlock("hide_1") and data.unlock("quake") and data.has_skill("quake"),"ground slam unlocks behind tough hide")
	check(data.unlock("quake_plus") and is_equal_approx(data.totals.special,4.),"special ore buys the amplified shockwave")
	check(not data.can_unlock("eye_laser") and not data.unlock("inhale"),"planned skills are listed but never purchasable")
	data.save_path="user://growth_test.save"
	data.persist=true
	data.save()
	var loaded:=Growth.new()
	loaded.save_path=data.save_path
	loaded.load_saved()
	check(loaded.unlocked==data.unlocked and is_equal_approx(loaded.totals.wood,data.totals.wood) and is_equal_approx(loaded.totals.special,4.),"nodes and totals survive a save and reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(data.save_path))

func materials() -> void:
	await start_hunt()
	var data:=fresh_growth()
	var player=g.fighters[0]
	var wood_prop
	var stone_prop
	for prop in g.arena.structures:
		if prop.broken: continue
		if wood_prop==null and prop.material=="wood": wood_prop=prop
		if stone_prop==null and prop.material=="mineral": stone_prop=prop
	check(wood_prop!=null and stone_prop!=null,"valley props carry wood and mineral tags")
	var before:int=g.field.rubble.size()
	wood_prop.shatter(wood_prop.global_position,player)
	var wood_pieces:=0
	for i in range(before,g.field.rubble.size()):
		if g.field.rubble[i].material=="wood": wood_pieces+=1
	check(wood_pieces>0 and wood_pieces==g.field.rubble.size()-before,"a shattered plant leaves wood rubble")
	for piece in g.field.rubble.slice(before):
		piece.landing=player.position
		piece.age=10.
	g.field.collect_rubble(DT,g.fighters)
	check(data.totals.wood>0. and is_equal_approx(data.totals.mineral,0.),"walking over wood rubble accrues wood only (%.1f)" % data.totals.wood)
	var victim=g.fighters[1]
	g._on_mass_hit(victim,player.position+Vector3(.3,.3,0),6.,Vector2.RIGHT)
	for d in g.drops:
		d.age=1.
		d.node.position=player.position+Vector3.UP*.12
		d.velocity=Vector3.ZERO
	g.step_drops(DT)
	check(data.totals.protein>0.,"picking up flesh shards accrues protein (%.1f)" % data.totals.protein)
	g.gain_growth_material(player,"mineral",4.,1.0)
	check(is_equal_approx(data.totals.special,1.) and is_equal_approx(data.totals.mineral,4.),"mineral pickup can roll special ore")
	g.gain_growth_material(victim,"wood",50.)
	check(data.totals.wood<50.,"materials absorbed by animals are not credited to the player")

func effects() -> void:
	await start_hunt()
	var data:=fresh_growth()
	var player=g.fighters[0]
	check(is_equal_approx(player.reach_scale,1.) and is_equal_approx(player.wear_scale,1.) and is_equal_approx(player.rise_scale,1.),"no nodes keeps the player neutral")
	for m in ["wood","mineral","protein"]: data.add(m,1000.)
	for id in ["reach_1","reach_2","flex_1","hide_1"]: data.unlock(id)
	g.unlock_growth_node("hide_2")
	check(is_equal_approx(player.reach_scale,1.16) and is_equal_approx(player.wear_scale,.8) and is_equal_approx(player.rise_scale,.88),"unlocking applies at once to the hunting giant")
	player.grace=0.
	var lost:float=player.lose_mass(2.)
	check(is_equal_approx(lost,1.6),"tough hide shaves 20%% off mass loss (%.2f)" % lost)
	player.fall(Vector2.RIGHT)
	var flexible_rise:float=player.rise_time
	player.state="idle"
	player.rise_scale=1.
	player.fall(Vector2.RIGHT)
	check(flexible_rise<player.rise_time*.9,"flexible joints shorten the rise (%.2f < %.2f)" % [flexible_rise,player.rise_time])
	player.state="idle"
	# A standing hand covers .50 + .93 body sizes; the same point at 1.5 is only reachable with long arms.
	var target=g.fighters[1]
	player.configure(40.,Vector2.RIGHT)
	target.configure(40.,Vector2.LEFT)
	target.position=player.position+Vector3(2.2*player.size_factor,0,0)
	await physics_frame
	var joint:={"center":player.global_position+Vector3(1.5*player.size_factor,.9*player.size_factor,0),"radius":.05,"id":"test"}
	player.reach_scale=1.
	var neutral:=Duel._grip_surface_in_reach(player,target,joint,false)
	player.reach_scale=1.16
	var long:=Duel._grip_surface_in_reach(player,target,joint,false)
	check(neutral.is_empty() and not long.is_empty(),"long arms reach a grip that was just out of range")
	g.start_game(0)
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	check(is_equal_approx(g.fighters[0].reach_scale,1.),"growth does not leak into the versus arena")

func quake() -> void:
	await start_hunt()
	var data:=fresh_growth()
	var player=g.fighters[0]
	player.configure(60.,Vector2.RIGHT)
	var raptor=g.fighters[1]
	raptor.position=player.position+Vector3(1.6,0,.2)
	raptor.state="idle"
	var prop
	for p in g.arena.structures:
		if not p.broken and p.display_name=="양치식물":
			prop=p
			break
	var prop_was:=Vector3.ZERO
	if prop!=null:
		prop_was=prop.position
		prop.position=player.position+Vector3(-1.3,0,1.)
	check(not g.try_quake(),"F does nothing before the node is unlocked")
	data.add("mineral",200.)
	data.add("protein",100.)
	g.unlock_growth_node("hide_1")
	g.unlock_growth_node("quake")
	key(KEY_F,true)
	key(KEY_F,false)
	check(player.state=="stomp" and g.quake_pending,"real F press starts the stomp")
	var raptor_before:Vector2=raptor.planar_position()
	var fired:=false
	for i in 40:
		step(1)
		if not g.quake_pending: fired=true
	var pushed:float=raptor.planar_position().distance_to(raptor_before)
	var shaken:bool=raptor.state in ["stagger","launched","down"] or raptor.recoil.length()>.5 or pushed>.3
	check(fired and shaken,"the slam pushes a nearby raptor (state %s, moved %.2f)" % [raptor.state,pushed])
	check(prop==null or prop.broken or prop.hp<prop.max_hp,"the shockwave damages a nearby plant")
	check(g.quake_cooldown>0. and not g.try_quake(),"the slam has a cooldown")
	step(roundi(Growth.new().quake_cooldown_scale()*g.QUAKE_COOLDOWN/DT)+5)
	player.state="idle"
	player.slam_target=null
	check(g.quake_ready(),"the slam is ready again after the cooldown")
	var far=g.fighters.back()
	var far_before:Vector2=far.planar_position()
	var result:Dictionary=g.release_quake(player,player.global_position)
	check(far not in result.fighters,"bodies outside the radius are untouched")
	if prop!=null: prop.position=prop_was
	g.hud.show_growth(true)
	await process_frame
	var rows:int=g.hud.growth_list.get_child_count()
	var open_buttons:=0
	for line in g.hud.growth_list.get_children():
		var button:Button=line.get_child(2)
		if not button.disabled: open_buttons+=1
	check(g.hud.growth_view.visible and rows==Growth.NODES.size() and g.hud.growth_totals.text.contains("특수광물"),"menu lists every node with material totals")
	check(open_buttons==data.NODES.filter(func(n): return data.can_unlock(n.id)).size(),"only affordable nodes have an active unlock button")
	g.hud.show_growth(false)

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	data_rules()
	await materials()
	await effects()
	await quake()
	print("GROWTH27 %d checks / %d failures" % [checks,failures])
	quit(failures)
