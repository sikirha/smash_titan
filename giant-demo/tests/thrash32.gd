extends SceneTree
# 쓰러진 몹 위에 올라탄 상대: 몹은 몸부림쳐 떨쳐내고 일어난다. 아주 가벼운 상대는 금방,
# 절반 무게라도 파운딩 중에 떨쳐내고, 비슷한 무게(70% 이상)만 계속 눌러 둘 수 있다.

const DT := 1./60.
var g
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

# Mount a downed 128 kg raptor with a giant of rider_mass and watch for `seconds`.
func ride(rider_mass:float, pound:bool, seconds:float) -> Dictionary:
	g.start_prologue()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	g.prologue.phase="ladder"
	for prop in g.arena.structures: prop.collision_layer=0
	var p=g.fighters[0]
	var ri:=5
	var r=g.fighters[ri]
	for i in g.fighters.size():
		if i!=0 and i!=ri: g.fighters[i].position=Vector3(80.-i*14.,0,-55.)
	p.mass=rider_mass
	p.refresh_size()
	r.position=Vector3(-30,0,30)
	r.facing=Vector2.LEFT
	r.fall(Vector2.RIGHT)
	r.down_time=4.
	p.position=r.position-Vector3(r.radius()+p.radius()*.5,0,0)
	p.facing=Vector2.RIGHT
	p.state="idle"
	g.keys[&"brake"]=true
	var duel=null
	for link in g.pairs:
		if (link.i==0 and link.j==ri) or (link.i==ri and link.j==0): duel=link.node
	var mounted:bool=duel._mount_pair(p,r,Vector2.RIGHT)
	var thrown:=-1.
	var stood:=-1.
	var thrashed:=0.
	for i in int(seconds/DT):
		if pound and p.state=="mounted" and i%20==0:
			p.begin_pound()
			duel.pounder=p
		g._physics_process(DT)
		thrashed=maxf(thrashed,g.models[ri].thrash)
		if thrown<0. and r.link_owner==null: thrown=i*DT
		if stood<0. and r.state in ["idle","run","brake"]: stood=i*DT
	return {"mounted":mounted,"thrown":thrown,"stood":stood,"thrash":thrashed}

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	var tiny:Dictionary=await ride(20.,true,3.)
	print("TINY %s" % tiny)
	check(tiny.mounted and tiny.thrown>=0. and tiny.thrown<1.,"a raptor six times the rider's mass throws it off within a second (%.2f s)" % tiny.thrown)
	check(tiny.stood>=0. and tiny.stood<2.5,"then gets back on its feet (%.2f s)" % tiny.stood)
	check(tiny.thrash>.2,"the pinned body visibly thrashes (%.2f)" % tiny.thrash)
	var half:Dictionary=await ride(60.,true,4.)
	print("HALF %s" % half)
	check(half.thrown>=0. and half.thrown<3.,"a rider of half its weight is thrown off even while pounding (%.2f s)" % half.thrown)
	var heavy:Dictionary=await ride(110.,true,3.)
	print("HEAVY %s" % heavy)
	check(heavy.thrown<0.,"a pounding rider of nearly its weight keeps it pinned")
	print("THRASH32 %d checks / %d failures" % [checks,failures])
	quit(failures)
