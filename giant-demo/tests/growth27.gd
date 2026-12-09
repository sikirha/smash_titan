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
	data.add("wood",25.)
	check(data.can_unlock("reach_1") and not data.can_unlock("reach_2"),"cost met opens tier 1 only; tier 2 needs its prerequisite")
	check(data.unlock("reach_1") and is_equal_approx(data.totals.wood,0.) and data.has("reach_1"),"unlock spends accumulated wood and records the node")
	check(not data.unlock("reach_1"),"an owned node cannot be bought twice")
	data.add("wood",500.)
	check(data.unlock("reach_2") and is_equal_approx(data.reach_scale(),1.16),"two reach nodes stack to +16%")
	data.add("special",5.)
	data.add("mineral",500.)
	data.add("protein",500.)
	check(data.has("quake") and data.has_skill("quake") and not data.can_unlock("quake") and not "quake" in data.unlocked,"ground slam is equipped from the start, never bought or saved")
	check(data.unlock("quake_plus") and is_equal_approx(data.totals.special,4.),"special ore buys the amplified shockwave")
	check(not data.can_unlock("eye_laser"),"eye laser needs special ore after the hide branch opens (%s)" % data.node_state("eye_laser"))
	for id in ["inhale","hide_1","flex_1","headbutt"]: data.unlock(id)
	data.add("special",10.)
	check(data.unlock("eye_laser") and data.has_skill("laser") and data.has_skill("inhale") and data.has_skill("headbutt"),"every skill node can be bought once its branch is open")
	var cells:={}
	for n in Growth.NODES:
		var cell:=Vector2i(n.col,n.tier)
		if cells.has(cell): check(false,"tree cell %s holds one node (%s)" % [cell,n.id])
		cells[cell]=n.id
		for r in n.requires: assert(not Growth.node_by_id(r).is_empty())
	check(cells.size()==Growth.NODES.size(),"every node has its own tree cell")
	data.save_path="user://growth_test.save"
	data.persist=true
	data.save()
	var loaded:=Growth.new()
	loaded.save_path=data.save_path
	loaded.load_saved()
	check(loaded.unlocked==data.unlocked and is_equal_approx(loaded.totals.wood,data.totals.wood) and is_equal_approx(loaded.totals.special,data.totals.special),"nodes and totals survive a save and reload")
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
	check(g.hud.growth_view.visible and g.hud.growth_tree.tiles.size()==Growth.NODES.size() and g.hud.growth_totals.text.contains("특수광물"),"tree shows every node with material totals")
	data.add("wood",30.)
	g.hud.growth_tree.choose("reach_1")
	check(not g.hud.growth_unlock.disabled and g.hud.growth_unlock.text=="개방하기","an affordable node offers its unlock button")
	g.hud.growth_unlock.pressed.emit()
	check(data.has("reach_1") and g.hud.growth_unlock.disabled and g.hud.growth_tree.tiles.reach_1.text.contains("개방됨"),"pressing unlock buys the node and the tile shows it owned")
	g.hud.growth_tree.choose("reach_2")
	check(g.hud.growth_unlock.disabled and g.hud.growth_unlock.text=="재료 부족","a node short of wood stays closed")
	g.hud.show_growth(false)

func skill_setup(ids:Array) -> Array:
	await start_hunt()
	var data:=fresh_growth()
	for m in ["wood","mineral","protein"]: data.add(m,5000.)
	data.add("special",20.)
	for id in ids: data.unlock(id)
	g.growth.apply_to(g.fighters[0])
	var player=g.fighters[0]
	player.configure(60.,Vector2.RIGHT)
	player.grace=0.
	var raptor=g.fighters[1]
	raptor.grace=0.
	raptor.state="idle"
	for f in g.fighters.slice(2): f.position=player.position+Vector3(0,0,30)
	return [data,player,raptor]

func inhale() -> void:
	var setup:Array=await skill_setup(["inhale"])
	var player=setup[1]
	var raptor=setup[2]
	raptor.configure(15.,Vector2.LEFT)
	raptor.position=player.position+Vector3(4.5*player.size_factor,0,0)
	var gap_before:float=raptor.planar_position().distance_to(player.planar_position())
	g.field.spawn_rubble(player.position+Vector3(3.5*player.size_factor,0,0),6.,3,"wood")
	for piece in g.field.rubble: piece.age=5.
	var rubble_before:Array=g.field.rubble.map(func(p): return p.landing.distance_to(player.position))
	key(KEY_V,true)
	check(g.skills.inhaling,"V starts inhaling once the node is open")
	step(50)
	var gap_mid:float=raptor.planar_position().distance_to(player.planar_position())
	check(gap_mid<gap_before-.3,"inhaling drags a lighter raptor toward the giant (%.2f -> %.2f)" % [gap_before,gap_mid])
	var drawn:bool=g.field.rubble.size()<rubble_before.size()
	for i in g.field.rubble.size(): drawn=drawn or g.field.rubble[i].landing.distance_to(player.position)<rubble_before[i]-.3
	check(drawn,"loose rubble streams into the mouth")
	key(KEY_V,false)
	check(player.state=="stomp" and g.skills.inhale_slam,"letting go of V turns the breath into a slam")
	var hit:=false
	for i in 40:
		step(1)
		if not g.skills.inhale_slam: hit=true
	check(hit and (raptor.state in ["stagger","launched","down"] or raptor.recoil.length()>.5),"the slam lands on what was pulled in (%s)" % raptor.state)
	check(g.skills.inhale_cd>0. and not g.skills.begin_inhale(),"inhale has a cooldown")

func headbutt() -> void:
	var setup:Array=await skill_setup(["flex_1","headbutt"])
	var player=setup[1]
	var raptor=setup[2]
	raptor.configure(30.,Vector2.LEFT)
	raptor.position=player.position+Vector3(1.2*player.size_factor,0,0)
	await physics_frame
	var link
	for pair in g.pairs:
		if g.fighters[pair.i]==player and g.fighters[pair.j]==raptor: link=pair.node
	link._catch(player,raptor,Vector2.RIGHT)
	check(player.state=="holding","test hold is set up (%s)" % player.state)
	var before:float=raptor.mass
	key(KEY_F,true)
	key(KEY_F,false)
	step(4)
	check(player.held_strike=="head","F while holding starts a headbutt, not the stomp (%s)" % player.held_strike)
	var landed:=false
	for i in 50:
		step(1)
		if raptor.mass<before: landed=true
	check(landed,"the forehead meets the captive and takes mass (%.2f -> %.2f)" % [before,raptor.mass])
	check(raptor.stun_left>0. or raptor.state in ["stagger","launched","down"] or raptor.link_owner!=null,"the captive is left reeling")

func laser() -> void:
	var setup:Array=await skill_setup(["hide_1","eye_laser","laser_plus"])
	var player=setup[1]
	var raptor=setup[2]
	raptor.configure(40.,Vector2.LEFT)
	raptor.position=player.position+Vector3(4.*player.size_factor,0,0)
	await physics_frame
	g.has_pointer_aim=true
	g.aim_world=raptor.position+Vector3(.5,0,0)
	var before:float=raptor.mass
	key(KEY_C,true)
	key(KEY_C,false)
	check(g.skills.laser_left>0.,"C fires the eye laser")
	var touched:=false
	for i in 30:
		step(1)
		if str(g.skills.laser_hit.get("kind",""))=="fighter": touched=true
	check(touched,"the beam stops on the raptor's joints")
	check(raptor.mass<before,"the beam burns mass off the raptor (%.2f -> %.2f)" % [before,raptor.mass])
	check(g.skills.beam.visible,"the beam is drawn while firing")
	step(60)
	check(not g.skills.beam.visible and g.skills.laser_cd>0.,"the beam stops and the laser cools down")
	raptor.position=player.position+Vector3(0,0,25)
	var prop
	for p in g.arena.structures:
		if not p.broken and p.size_box.y>.5:
			prop=p
			break
	if prop!=null:
		prop.position=player.position+Vector3(4.*player.size_factor,0,0)
		g.skills.laser_cd=0.
		g.aim_world=prop.position
		var hp:float=prop.hp
		g.skills.fire_laser()
		for i in 70: step(1)
		check(prop.broken or prop.hp<hp,"the beam wears down a prop in its path")
	g.has_pointer_aim=false
	var slots:Array=g.skills.slots()
	check(slots.map(func(s): return s.key)==["F","C"],"the skill bar lists only owned skills in key order")

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	# These checks drive bodies with the old auto-run steering at full speed.
	g.click_controls_allowed=false
	g.tutorial_pace_allowed=false
	root.add_child(g)
	current_scene=g
	data_rules()
	await materials()
	await effects()
	await quake()
	await inhale()
	await headbutt()
	await laser()
	print("GROWTH27 %d checks / %d failures" % [checks,failures])
	quit(failures)
