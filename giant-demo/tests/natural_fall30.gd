extends SceneTree
# 강한 공격: 공격하는 몸이 무거울수록 맞은 몸이 크게 휘청이고, 훨씬 무거우면 쓰러진다.
# 휘청임과 쓰러짐은 그려진 몸이 한 프레임에 튀지 않고 이어져야 한다.

const DT := 1./60.
var g
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func index_of_mass(kg:float) -> int:
	for i in g.fighters.size():
		if absf(g.fighters[i].mass-kg)<.5: return i
	return -1

func mesh_pose(model:Node, body:Node3D) -> Dictionary:
	var pose:={}
	for n in model.find_children("*","MeshInstance3D",true,false):
		if n.is_visible_in_tree(): pose[n.get_instance_id()]=(n.global_transform*Vector3.ZERO-body.global_position)
	return pose

# Largest single-frame move of any drawn part, in body sizes, around the moment of falling.
func biggest_jump(frames:Array, body) -> float:
	var worst:=0.
	for k in range(1,frames.size()):
		for id in frames[k]:
			if frames[k-1].has(id): worst=maxf(worst,(frames[k][id]-frames[k-1][id]).length()/body.size_factor)
	return worst

# A raptor (or the rat) bites a giant of the given mass. Returns how far the giant rocked,
# whether it went down, and how smoothly the drawn body moved into the fall.
func bitten(giant_mass:float, attacker:String) -> Dictionary:
	g.start_prologue()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	g.prologue.phase="ladder"
	for prop in g.arena.structures: prop.collision_layer=0
	var player=g.fighters[0]
	var ri:=index_of_mass(3.5 if attacker=="rat" else 128.)
	var raptor=g.fighters[ri]
	for i in g.fighters.size():
		if i!=0 and i!=ri: g.fighters[i].position=Vector3(80.-i*14.,0,-55.)
	player.mass=giant_mass
	player.refresh_size()
	raptor.position=Vector3(-30,0,30)
	raptor.facing=Vector2.LEFT
	raptor.state="idle"
	player.position=raptor.position-Vector3(raptor.radius()+player.radius()+.15*raptor.size_factor,0,0)
	player.facing=Vector2.RIGHT
	player.state="idle"
	g.keys[&"brake"]=true
	var biting:=attacker!="giant"
	var victim=player if biting else raptor
	var hitter=raptor if biting else player
	hitter.aimed_enemy=victim
	if biting:
		# Aim the jaws at the giant's chest, as the hunting AI does.
		for k in 3: g.models[0].sync(DT,player)
		var chest:Dictionary=player.joint_sample("chest")
		raptor.set_meta("bite_height",(float(chest.center.y)-raptor.position.y)/raptor.size_factor)
		raptor.enter_action("punch")
	else:
		player.position=raptor.position-Vector3(raptor.radius()+player.radius()+.15*player.size_factor,0,0)
		player.enter_action("kick")
	var model=g.models[0 if victim==player else ri]
	var peak:=0.
	var down_at:=-1
	var frames:=[]
	for i in 120:
		g._physics_process(DT)
		peak=maxf(peak,victim.lean.length())
		frames.append(mesh_pose(model,victim))
		if victim.state=="down" and down_at<0: down_at=i
	var window:=frames.slice(maxi(0,down_at-4),down_at+10) if down_at>=0 else []
	return {"peak":peak,"down":down_at>=0,"jump":biggest_jump(window,victim) if down_at>=0 else 0.,"lost":giant_mass-player.mass}

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	var even:Dictionary=await bitten(128.,"raptor")
	var heavier:Dictionary=await bitten(70.,"raptor")
	var crushing:Dictionary=await bitten(.58,"rat")
	print("EVEN %s" % even)
	print("HEAVIER %s" % heavier)
	print("CRUSHING %s" % crushing)
	check(even.lost>0. and even.peak>.25 and not even.down,"an even bite jolts the giant (lean %.2f) without felling it" % even.peak)
	check(heavier.peak>even.peak+.1 and heavier.peak>.55,"a bite from a raptor nearly twice the giant's mass rocks it much harder (lean %.2f)" % heavier.peak)
	check(crushing.down,"a bite from the rat six times the giant's mass takes it off its feet")
	check(crushing.jump<.35,"the giant topples without any part of it jumping in one frame (%.2f body sizes)" % crushing.jump)
	var kicked:Dictionary=await bitten(300.,"giant")
	print("KICKED %s" % kicked)
	check(kicked.down and kicked.jump<.3,"a raptor kicked over by a heavier giant goes down without its legs or tail snapping into place (%.2f body sizes)" % kicked.jump)
	print("NATURAL_FALL30 %d checks / %d failures" % [checks,failures])
	quit(failures)
