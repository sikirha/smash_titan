extends "res://scripts/medieval/medieval.gd"
# The Egyptian era: the giant wakes as a slave on a chain at the foot of a pyramid,
# steals bread behind the overseer's back, snaps the chain and grows to 12 m while the
# building site, the city and the temple come down, until the sphinx itself gets up.
# Town, crowd and alarm rules come from the Medieval script, the course of a run from
# the Jurassic one.
#   godot --path giant-demo res://egypt.tscn

const Nile := preload("res://scripts/egypt/nile.gd")
const Workers := preload("res://scripts/egypt/workers.gd")
const SandBeast := preload("res://scripts/egypt/sand_beast.gd")
const SandBot := preload("res://scripts/egypt/sand_bot.gd")
const SandRig := preload("res://scripts/egypt/sand_rig.gd")
const ChariotRig := preload("res://scripts/egypt/chariot_rig.gd")
const ScorpionRig := preload("res://scripts/egypt/scorpion_rig.gd")
const CobraRig := preload("res://scripts/egypt/cobra_rig.gd")
const SphinxRig := preload("res://scripts/egypt/sphinx_rig.gd")
const Colossus := preload("res://scripts/egypt/colossus.gd")
const ColossusBot := preload("res://scripts/egypt/colossus_bot.gd")
const ColossusRig := preload("res://scripts/egypt/colossus_rig.gd")
const SandMatch := preload("res://scripts/egypt/egypt_match.gd")
const NilePilot := preload("res://scripts/egypt/nile_pilot.gd")
const Mesher := preload("res://scripts/paleo_mesh.gd")

const FULL_GROWN := 168000.     # 12.3 m
const LEASH := 8.4              # metres of chain
const POST := Vector2(0,0)
const BEAT := [Vector2(-7.5,-9.5),Vector2(7.5,-9.5)]    # the overseer walks from one to the other
const GAZE := .52               # half the angle he watches, in radians
const GAZE_FAR := 19.

const SAND_CHAPTERS := [
	{"id":"wake","name":"노예","floor":1300.,"ready":0.},
	{"id":"guards","name":"감독관","goal":"감독관과 병사 쓰러뜨리기","kind":"guard","floor":1500.,"ready":2500.,"count":3,
		"line":"채찍 든 감독관이 병사를 불렀다. 돌 썰매와 바구니를 부수고 먹어서 몸집을 키우자.","go":"이제 저들이 나를 올려다본다. 받은 만큼 돌려주자! R로 집어 던지자.","won":"감독관이 모래에 얼굴을 묻었다. 노예들이 흩어져 달아난다."},
	{"id":"chariots","name":"전차 부대","goal":"전차 부수기","kind":"chariot","floor":2400.,"ready":5600.,"count":3,
		"line":"파라오의 전차가 오고 있다. 그 전에 일꾼들의 집과 도시를 삼켜 커지자.","go":"먼지구름! 전차가 달려온다. 옆으로 비키고, 지나친 뒤를 덮치자.","won":"바퀴가 굴러간다. 3.4 m만 넘으면 피라미드의 돌도 뽑아 들 수 있다. 돌 앞에서 R!"},
	{"id":"scorpion","name":"거대 전갈","goal":"거대 전갈 쓰러뜨리기","kind":"scorpion","floor":5200.,"ready":11500.,"count":1,
		"line":"모래 폭풍이 분다. 남쪽 바위 사이에서 무언가 땅을 긁는다. 피라미드를 허물어 배를 채우자.","go":"전갈이다! 붉은 원을 비키면 독침이 모래에 박힌다. 그때 꼬리를 잡자.","won":"껍데기가 갈라졌다. 폭풍이 잦아든다."},
	{"id":"cobra","name":"코브라 아포피스","goal":"아포피스 쓰러뜨리기","kind":"cobra","floor":10500.,"ready":20500.,"count":1,
		"line":"무덤 사이로 밤의 뱀 아포피스가 기어 나온다. 도시를 더 부수고 커지자.","go":"꼬리를 가리키고 R! 우클릭을 누르면 뱀을 통째로 휘두른다. 집들이 쓸려 나간다!","won":"아포피스가 늘어졌다. 신전의 나팔이 울린다."},
	{"id":"temple","name":"신전","goal":"탑문과 오벨리스크 무너뜨리기","floor":19000.,"ready":42000.,"count":6,
		"line":"사람들이 신전으로 달아난다. 왕궁과 피라미드를 삼키고, 탑문만큼 커지자.","go":"탑문 둘, 오벨리스크 넷. 오벨리스크는 R로 뽑으면 몽둥이가 된다!","won":"탑문이 무너졌다. 횃불이 하나둘 켜진다. 석상의 눈도."},
	{"id":"gods","name":"움직이는 석상","goal":"아누비스와 호루스 쓰러뜨리기","kind":"anubis","floor":40000.,"ready":60000.,"count":2,
		"line":"신전 마당의 석상이 이쪽을 본다. 신전의 돌까지 먹어 치우자.","go":"아누비스가 걸어 나온다! 모래 기둥을 비키고, 돌을 던져 황금 장식을 벗기자.","won":"두 신이 돌무더기가 되었다. 땅속에서 더 큰 숨소리가 들린다."},
	{"id":"boss","name":"스핑크스","goal":"스핑크스 쓰러뜨리기","kind":"sphinx","floor":60000.,"ready":112000.,"count":1,
		"line":"해가 검게 가려진다. 북쪽의 스핑크스가 눈을 뜨기 전에, 남은 것을 모두 삼키자.","go":"스핑크스가 일어섰다! 이마의 보석이 돌 몸을 지킨다. 머리에 매달려 때리거나 돌을 던져 깨자!","won":"스핑크스가 모래로 돌아갔다. 파라오의 시대가 끝났다."},
]

const SAND_BEASTS := [
	{"kind":"overseer","mass":900.,"at":Vector2(-7.5,-9.5),"role":"guards","title":"감독관","ignore":0.},
	{"kind":"guard","mass":640.,"at":Vector2(-17.,-15.),"role":"guards","title":"창병","ignore":0.},
	{"kind":"guard","mass":600.,"at":Vector2(17.,-16.),"role":"guards","title":"창병","ignore":0.},
	{"kind":"chariot","mass":5000.,"at":Vector2(196.,8.),"role":"chariots","title":"전차","ignore":0.},
	{"kind":"chariot","mass":5200.,"at":Vector2(203.,2.),"role":"chariots","title":"전차","ignore":0.},
	{"kind":"chariot","mass":5900.,"at":Vector2(210.,9.),"role":"chariots","title":"전차대장","ignore":0.},
	{"kind":"scorpion","mass":14000.,"at":Vector2(-22,118),"role":"scorpion","title":"거대 전갈","ignore":.05},
	{"kind":"cobra","mass":26000.,"at":Vector2(-66,-158),"role":"cobra","title":"코브라 아포피스","ignore":.05},
	{"kind":"anubis","mass":80000.,"at":Vector2(76,-128),"role":"gods","title":"아누비스","ignore":0.},
	{"kind":"horus","mass":85000.,"at":Vector2(114,-128),"role":"gods","title":"호루스","ignore":0.},
	{"kind":"sphinx","mass":255000.,"at":Vector2(0,-236),"role":"boss","title":"스핑크스","ignore":0.},
	# Others that live in the sand and are worth eating.
	{"kind":"scorpion","mass":900.,"at":Vector2(-38,46),"role":"","title":"사막 전갈","ignore":.5},
	{"kind":"scorpion","mass":1300.,"at":Vector2(34,58),"role":"","title":"사막 전갈","ignore":.5},
	{"kind":"cobra","mass":1500.,"at":Vector2(-44,-14),"role":"","title":"사막 코브라","ignore":.5},
	{"kind":"cobra","mass":4200.,"at":Vector2(-92,-86),"role":"","title":"무덤 코브라","ignore":.4},
	{"kind":"scorpion","mass":5200.,"at":Vector2(12,162),"role":"","title":"큰 전갈","ignore":.4},
]

const SAND_LESSONS := [
	{"id":"eat","line":"배가 고프다. 감독관이 등을 돌린 사이에 빵을…","goal":"빵에 다가가 F로 몰래 먹기. 노란 눈길이 비추면 멈춰 서기","keys":["W","A","S","D","F"],"need":7},
	{"id":"snap","line":"힘이 돌아온다. 이 사슬… 끊을 수 있다.","goal":"연달아 눌러 사슬 끊기","keys":["좌클릭"],"need":8},
	{"id":"grab","line":"끊어졌다! 사람들은 이제 겨우 나만 하다. 한 손으로 들리겠다.","goal":"사람에게 다가가 집어 들기","keys":["R"],"need":1},
	{"id":"throw","line":"던지면 맞은 사람도 함께 나뒹군다.","goal":"든 채로 누르고 있다가 떼어 던지기","keys":["우클릭 꾹"],"need":1},
]

const SAND_WORDS := {
	"title":"이집트 시대",
	"bright":true,
	"intro":"피라미드를 짓는 노예로 깨어난 거인이 몰래 먹고, 사슬을 끊고, 12 m가 되어 신들을 무너뜨릴 때까지.",
	"tips":"\n감독관의 노란 눈길이 비추는 동안은 멈춰 서요. 사슬을 끊으면 자유예요.\n피라미드는 돌 하나하나가 쌓인 거예요. 아래 돌을 빼면 위가 무너져요. 돌과 오벨리스크는 R로 뽑아 던지거나 휘둘러요.\n코브라는 꼬리를 R로 잡고 우클릭을 누르면 통째로 휘둘러져요.",
	"end":"이집트 시대를 끝냈다",
	"grown":"사슬에 묶였던 몸이 %s가 되었다.",
	"kills":"쓰러뜨린 상대",
	"stay":"사막에 남기",
	"next":"다음 시대: 중세 시대",
	"next_line":"모래가 거인을 덮는다. 긴 잠이 몸을 다시 깎아 낸다. 연 노드는 남는다.",
	"next_scene":"res://medieval.tscn",
	"short":{"guards":"감독관","chariots":"전차","scorpion":"전갈","cobra":"아포피스","temple":"신전","gods":"석상","boss":"스핑크스"},
}

var watch_t := 0.               # the overseer's round: walking, stopping, looking
var watch_leg := 0
var gazing := 0.                # 0 looks away, 1 looks at the slaves
var seen_t := 0.
var caught := 0
var chained := false
var strain := 0.                # shown pull on the chain
var cone:MeshInstance3D
var cone_mat:StandardMaterial3D
var chain_mm:MultiMeshInstance3D
var post:MeshInstance3D
var pharaoh:Node3D

func _init() -> void:
	super._init()
	era="egypt"
	chapters=SAND_CHAPTERS
	animals=SAND_BEASTS
	lessons=SAND_LESSONS
	words=SAND_WORDS
	ruler=[1.5,22.]
	rich=.50
	feast=.32
	fierce=1.
	waits=[1.4,1.4,1.3,1.2,1.15,1.1,1.1,1.]
	save_path="user://egypt.save"
	edge=Nile.TOWN_EDGE
	last=FULL_GROWN

func make_world():
	return Nile.new()

func make_match():
	return SandMatch.new()

func make_people():
	return Workers.new()

func _statue(kind:String) -> bool:
	return kind in ["anubis","horus"]

func make_beast(kind:String):
	return Colossus.new() if _statue(kind) else SandBeast.new()

func make_rig(kind:String):
	match kind:
		"anubis","horus": return ColossusRig.new()
		"chariot": return ChariotRig.new()
		"scorpion": return ScorpionRig.new()
		"cobra": return CobraRig.new()
		"sphinx": return SphinxRig.new()
	return SandRig.new()

func make_mind(kind:String):
	return ColossusBot.new() if _statue(kind) else SandBot.new()

func make_pilot(seed_:int):
	return NilePilot.new(self,seed_)

func stature(kind:String) -> float:
	return 1. if _statue(kind) else SandBeast.SANDS[kind].stature

func landmarks() -> Dictionary:
	return {"temple":12.4}

func remains(b) -> Array:
	return ["pebble","mineral"] if b.kind in ["anubis","horus","sphinx"] else ["meat","protein"]

func _ready() -> void:
	super._ready()
	for i in 6:
		var m:MeshInstance3D=marks[0].duplicate()
		m.material_override=marks[0].material_override.duplicate()
		add_child(m)
		marks.append(m)

func _make_sounds() -> void:
	super._make_sounds()
	if sound.bank.has("whip"): return
	sound.bank["whip"]=sound.load_or_make("whip",func(t,n,_l): return n*exp(-absf(t-.13)*55.)*.35*float(t<.13)+(n*.9+sin(TAU*1400.*t)*.3)*exp(-maxf(0.,t-.13)*70.)*float(t>=.13),.3)
	sound.bank["horn"]=sound.load_or_make("horn",func(t,_n,_l): return tanh((sin(TAU*147.*t)+.6*sin(TAU*294.*t)+.4*sin(TAU*441.*t)+.2*sin(TAU*588.*t))*.9)*smoothstep(0.,.12,t)*(1.-smoothstep(1.3,1.8,t))*.45,1.8)

func _animal(a:Dictionary,index:int):
	var f=super._animal(a,index)
	if _statue(a.kind) or a.kind=="sphinx":
		f.facing=Vector2(0,1)
		f.look=f.facing
		mind_of(f).calm=true
	return f

func _menu_view() -> void:
	camera.near=.05
	camera.fov=50.
	camera.look_at_from_position(Vector3(9.,3.2,17.),Vector3(-6.,9.,-50.))

func _laid_out() -> void:
	told.clear()
	stolen=0
	thrown_far=0
	bell_t=0.
	watch_t=0.
	watch_leg=0
	gazing=0.
	caught=0
	chained=chapter==0
	landmarks_={"temple":[]}
	for t in world.gates: landmarks_.temple.append(_mark(t))
	if chapter>5: for m in landmarks_.temple: world.uproot(m.thing)
	people.restart()
	people.visible=true
	world.light_the_day(float(chapter),true)
	for m in minds:
		var r:String=m.me.get_meta("role")
		if r!="": m.calm=_index(r)>chapter or chapter==0 or r in ["boss","gods"]
	_make_chain()
	chain_mm.visible=chained
	post.visible=true
	cone.hide()
	if pharaoh!=null: pharaoh.queue_free()
	pharaoh=null

func castle_broken() -> bool:
	return landmarks_.has("temple") and landmarks_.temple.any(func(m): return m.thing.kind=="pylon" and not m.alive())

# --- the slave --------------------------------------------------------------------------------

func _make_chain() -> void:
	if chain_mm!=null: return
	var g:=Mesher.new()
	for i in 10:
		var a:=TAU*i/10.
		var b:=TAU*(i+1)/10.
		g.tube(Vector3(cos(a)*.045,0,sin(a)*.10),Vector3(cos(b)*.045,0,sin(b)*.10),.017,.017,Color("#6d5c48"),5)
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=g.finish()
	mm.instance_count=70
	chain_mm=MultiMeshInstance3D.new()
	chain_mm.multimesh=mm
	chain_mm.custom_aabb=AABB(Vector3(-20,-2,-20),Vector3(40,8,40))
	add_child(chain_mm)
	var p:=Mesher.new()
	p.tube(Vector3(0,-.2,0),Vector3(0,.75,0),.20,.17,Color("#6b4a2c"),9)
	p.tube(Vector3(0,.55,0),Vector3(0,.66,0),.21,.21,Color("#8a6a3a"),9)
	post=MeshInstance3D.new()
	post.mesh=p.finish()
	post.position=Vector3(POST.x,0,POST.y)
	add_child(post)
	# What the overseer sees, drawn on the ground.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var a:=lerpf(-GAZE,GAZE,i/18.)
		var b:=lerpf(-GAZE,GAZE,(i+1)/18.)
		for v in [[Vector3.ZERO,.55],[Vector3(sin(a),0,cos(a)),.08],[Vector3(sin(b),0,cos(b)),.08]]:
			st.set_color(Color(1,1,1,v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	cone=MeshInstance3D.new()
	cone.mesh=st.commit()
	cone_mat=StandardMaterial3D.new()
	cone_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	cone_mat.vertex_color_use_as_albedo=true
	cone_mat.albedo_color=Color(1.,.85,.25)
	cone.material_override=cone_mat
	cone.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cone)
	cone.hide()

# Hangs between the post and the ankle, tighter the further the giant goes.
func _draw_chain() -> void:
	if not chain_mm.visible: return
	var a:=Vector3(POST.x,.6,POST.y)
	var b:Vector3=hero.rig.point("foot_r")+Vector3.UP*.10*hero.h if hero.rig!=null else hero.position
	var n:=chain_mm.multimesh.instance_count
	var gap:=a.distance_to(b)
	var slack:=clampf(1.-gap/LEASH,0.,1.)
	var pts:=[]
	for i in n+1:
		var k:=float(i)/n
		var p:=a.lerp(b,k)
		p+=Vector3(sin(k*9.),0,cos(k*7.))*slack*1.1*sin(PI*k)
		p.y=maxf(.03,p.y-(.25+1.4*slack)*sin(PI*k)+strain*.10*sin(k*40.+stats.time*60.))
		pts.append(p)
	for i in n:
		var way:Vector3=(pts[i+1]-pts[i]).normalized()
		var up_:=Vector3.UP if i%2 else Vector3.RIGHT
		if absf(way.dot(up_))>.95: up_=Vector3.BACK
		chain_mm.multimesh.set_instance_transform(i,Transform3D(Basis.looking_at(way,up_).scaled_local(Vector3(1,1,minf(1.8,pts[i].distance_to(pts[i+1])/.13))),(pts[i]+pts[i+1])*.5))

func overseer():
	for b in beasts: if b.kind=="overseer" and b.alive(): return b
	return null

# Seen right now: he looks this way and the slave is not standing still.
func in_sight() -> bool:
	var o=overseer()
	if o==null or gazing<.5: return false
	var to:Vector2=hero.at()-o.at()
	return to.length()<GAZE_FAR and absf(o.facing.angle_to(to))<GAZE+.03

# Walks along the line, stops, turns round and looks for a while.
func _watch(dt:float) -> void:
	var o=overseer()
	if o==null: return
	var mind=mind_of(o)
	mind.calm=true
	mind.pause=99.
	watch_t+=dt
	var goal:Vector2=BEAT[1-watch_leg]
	var to:Vector2=goal-o.at()
	if gazing<=0. and to.length()>.5:
		mind.target=goal
		mind.pause=0.
		mind.forced=.2
		o.intent.move=to.normalized()*.5
		watch_t=0.
	else:
		o.intent.move=Vector2.ZERO
		o.vel=o.vel.move_toward(Vector2.ZERO,dt*9.)
		mind.target=o.at()
		mind.forced=0.
		# Half a second of warning, then the look, then on with the round.
		var look_:Vector2=(POST+Vector2(0,1.)-o.at()).normalized()
		if watch_t>.25: o.facing=o.facing.rotated(clampf(o.facing.angle_to(look_),-5.*dt,5.*dt)).normalized()
		o.look=o.facing
		gazing=1. if watch_t>.85 and watch_t<3.0 else .2
		if watch_t>3.3:
			gazing=0.
			watch_leg=1-watch_leg
			watch_t=0.
	cone.visible=gazing>0.
	cone.position=o.position+Vector3.UP*.06
	cone.rotation=Vector3(0,atan2(o.facing.x,o.facing.y),0)
	cone.scale=Vector3(GAZE_FAR,1.,GAZE_FAR)*(1. if gazing>=1. else .5)
	cone_mat.albedo_color=Color(1.,.25,.12) if seen_t>0. else Color(1.,.85,.25,1. if gazing>=1. else .5)
	if in_sight() and hero.vel.length()>.45*hero.h and hero.state=="move": seen_t+=dt
	else: seen_t=maxf(0.,seen_t-dt*2.)
	if seen_t>.30: _whipped(o)

func _whipped(o) -> void:
	seen_t=0.
	watch_t=2.2
	caught+=1
	did=maxi(0,did-1)
	var dir:Vector2=(hero.at()-o.at()).normalized()
	o.enter("punch","jab_spear")
	o.spent=true
	o.struck={hero.get_instance_id():true}
	sound.play("whip",hero.position,1.2,1.2)
	hero.enter("hurt")
	hero.stun=.45
	hero.vel=dir*1.4*hero.h
	hero.take_blow("chest",dir,.8,hero.chest_point())
	hero.hurt_by(null,3.,dir)
	hero.say(["찰싹!","또 들켰다!","아야!"][caught%3],"bad")
	camera.kick(.35)
	hud.line("감독관이 볼 때는 움직이지 말자." if caught<3 else "눈길이 노랗게 비추는 동안만 멈추면 된다.",2.5)

func _hold_back() -> void:
	if not chained: return
	var off:Vector2=hero.at()-POST
	if off.length()>LEASH:
		var out:=off.normalized()
		hero.position.x=POST.x+out.x*LEASH
		hero.position.z=POST.y+out.y*LEASH
		hero.vel-=out*maxf(0.,hero.vel.dot(out))
		strain=maxf(strain,.6)
	strain=maxf(0.,strain-.05)

func _keep_reference() -> void:
	super._keep_reference()
	# The button is read before the fists get it.
	if lesson<0 or scene!="" or lessons[lesson].id!="snap": return
	if hero.intent.hits.has("punch"):
		hero.intent.hits.erase("punch")
		hero.punch_held=true
		did+=1
		strain=1.
		camera.kick(.18+.05*did)
		game.note("knock",hero,.5+.08*did,Vector3(POST.x,.6,POST.y))
		world.chips(hero.rig.point("foot_r")+Vector3.UP*.1,.05,Color("#8d7a60"),3+did,Vector2.ZERO)
		hero.unbalance(Vector2.from_angle(did*2.4)*.5)
		if did==3: hero.say("으으…","plain")
		if did==6: hero.say("으아아!","plain")

func _break_chain() -> void:
	chained=false
	chain_mm.hide()
	cone.hide()
	gazing=0.
	take_in(2050.-hero.prime)
	hero.hp=hero.max_hp
	hero_hp=hero.hp
	slow=maxf(slow,.8)
	camera.kick(1.)
	sound.play("roar",hero.head_point(),1.6,2.)
	sound.play("crack",hero.position,1.2,1.5)
	for k in 6: world.dust(hero.position+Vector3(cos(k)*.6,.2,sin(k)*.6),.8,Color("#dcc79c"))
	world.chips(hero.position+Vector3.UP*.4,.10,Color("#8d7a60"),22,Vector2.ZERO)
	hero.say("끊었다!","good")
	people.misdeed(hero.at(),8.)

func _begin_lessons() -> void:
	scene=""
	locked=false
	for m in minds: if m.me.get_meta("role")!="": m.calm=true
	hud.title_card("이집트 시대","피라미드의 노예")
	_next_lesson(0)

func _next_lesson(i:int) -> void:
	if i==2: _break_chain()
	super._next_lesson(i)
	if i>=lessons.size(): people.misdeed(hero.at(),6.)

func _teach(dt:float) -> void:
	if lessons[lesson].id=="eat": _watch(dt)
	super._teach(dt)

# --- chapters ---------------------------------------------------------------------------------

func _open_chapter() -> void:
	super._open_chapter()
	for m in minds: if m.me.get_meta("role") in ["gods","boss"]: m.calm=true
	if not busy_chapter(): return
	match chapters[chapter].id:
		"temple":
			if not people.evacuating:
				people.evacuate()
				evacuation()
		"scorpion": hud.line("바람이 거세진다.",2.)

func hunted(who) -> bool:
	if lesson>=0 or scene!="" or _index(who.get_meta("role"))!=chapter: return false
	return ready_told if who.kind!="overseer" and who.kind!="guard" else who.at().distance_to(hero.at())<70.

func least_alarm() -> int:
	if lesson>=0 or scene!="" or not busy_chapter(): return 0
	return [0,1,2,2,3,4,4,4][chapter]

func alarm(level:int) -> void:
	if told.has(level) or lesson>=0: return
	told[level]=true
	match level:
		2: hud.line("궁수들이 활을 든다.",3.)
		3:
			sound.play("horn",hero.position+Vector3(20,10,-40),2.,2.)
			hud.line("나팔 소리! 온 도시가 나를 안다.",3.5)
		4: hud.line("근위대가 신전에서 쏟아져 나온다.",3.5)
		5: hud.line("파라오의 군대 전부가 나를 향한다!",3.5)

func evacuation() -> void:
	sound.play("horn",hero.position+Vector3(0,20,-60),2.,3.)
	hud.line("나팔이 길게 울린다. 사람들이 모두 신전으로 달아난다.",4.)

func may_shoot(_t:Dictionary) -> bool:
	return false

func status_text() -> String:
	if scene!="" or lesson>=0: return ""
	var stars:=""
	for i in 5: stars+="★" if i<people.stars else "☆"
	return "경계 %s    문명 파괴 %d%%    사람 %d명" % [stars,roundi(world.ruin()*100.),people.alive_count()]

func _stole(p) -> void:
	if lesson>=0: return
	super._stole(p)

func razed(t:Dictionary) -> void:
	var weight:=1.5 if t.tough<2.5 else (6. if t.tough<7. else 14.)
	if t.has("tree") and not t.has("obelisk"): weight=.4
	if t.has("grid"): weight=2.
	people.misdeed(t.at,weight)
	if t.has("home") and t.at.distance_to(hero.at())<40.*hero.h: camera.kick(clampf(t.tough/hero.h*.8,.1,.8))
	if t.has("grid"):
		camera.kick(.25)
		if not told.has("stones") and world.dropping.size()>4:
			told["stones"]=true
			hud.line("피라미드가 무너져 내린다!",3.)
	if t.kind=="pylon" and not told.has("pylon"):
		told["pylon"]=true
		people.break_out()
		hud.line("탑문이 무너졌다! 숨어 있던 사람들이 쏟아져 나온다.",3.5)
	if t.kind=="palace": hud.line("파라오의 궁전이 무너졌다!",3.)
	if t.kind=="shrine": hud.line("신전이 무너졌다!",3.)
	if t.kind=="coffin": hud.line("파라오의 황금 관이다. 무덤까지 삼켰다.",3.5)

func plate_off(part:String) -> void:
	slow=maxf(slow,.5)
	camera.kick(.7)
	if part=="gem":
		sound.play("crack",hero.position,2.5,2.5)
		hud.line("보석이 깨졌다! 돌 몸이 물러졌다. 지금 몰아치자!",3.)
		return
	if not told.has(part):
		told[part]=true
		hud.line({"head":"가면","chest":"가슴 장식","belly":"허리띠","arms":"팔 장식","legs":"다리 돌판"}[part]+"이 떨어져 나갔다. 돌 속살이 드러났다!",2.6)

func _home_of_size(height:float) -> Vector2:
	match mini(chapter,7):
		0,1: return Vector2(0,5.)
		2: return Vector2(18.,8.)
		3: return Vector2(6,34)
		4: return Vector2(-34,-10)
		5: return Vector2(95,-46)
		6: return Vector2(95,-84)
	return Vector2(0,-150.-height)

func root_name(t:Dictionary) -> String:
	if t.has("obelisk"): return "오벨리스크"
	if t.has("stone"): return "돌"
	if t.kind=="ram": return "양 석상"
	if t.kind=="king": return "왕 석상"
	if t.kind=="column": return "기둥"
	if t.kind=="boat": return "배"
	if t.kind=="sled": return "돌 썰매"
	return "나무" if t.has("tree") else ("집" if t.kind in ["hut","house","house_b","villa","tenement"] else "통째로")

const GUARDED := {"guard":"창과 방패에","overseer":"채찍에","chariot":"말발굽에","scorpion":"집게에","cobra":"독니에","sphinx":"앞발에"}

func _show_reach() -> void:
	super._show_reach()
	if reach_part.begins_with("정면은"):
		var near=null
		for b in rivals: if near==null or b.at().distance_to(hero.at())<near.at().distance_to(hero.at()): near=b
		if near!=null and "kind" in near: reach_part=reach_part.replace("이빨에",GUARDED.get(near.kind,"이빨에"))

func hint() -> String:
	if not hero.alive() or result!="": return ""
	if lesson<0 and hero.state in ["move","brace"]:
		for m in game.stomp_marks:
			if Vector2(m.at.x,m.at.z).distance_to(hero.at())<m.r+.2*hero.h: return "붉은 원 밖으로!  못 피하면 Q로 막기"
		for b in rivals:
			if b.kind=="sphinx" and b.state in ["windup","beam"] and b.planned=="beam": return "빛줄기가 쫓아온다!  옆으로 계속 달리기"
			if "stuck" in b and b.stuck: return "독침이 박혔다!  꼬리를 가리키고 R"
			if b.kind in ["chariot","sphinx","scorpion","cobra"] and b.state in ["windup","charge"] and b.planned=="charge" and b.facing.dot((hero.at()-b.at()).normalized())>.7: return "달려든다!  옆으로 피하거나 Q로 막기"
			if reach_part=="" and hero.climbers.is_empty():
				if b.kind=="sphinx" and b.alive() and b.gem>0.: return "이마의 보석을 깨자: 머리에 매달려 때리기, 돌 뽑아 던지기"
				if "plate" in b and b.covered()>0 and b.alive() and b.on_feet(): return "돌을 뽑아 던지거나 같은 곳을 거듭 때려 황금 장식 벗기기"
	if hero.state=="hold" and hero.carry!=null and "kind" in hero.carry and hero.carry.kind=="cobra": return "우클릭 누르고 있기: 뱀을 통째로 휘두르기   떼면 던지기"
	if hero.state=="tug" and hero.tail_of!=null and hero.tail_of.kind=="cobra" and hero.tail_of.mass<=Brawler.SWING_LIMIT*hero.mass: return "우클릭 누르고 있기: 뱀을 통째로 휘두르기   Q 버티기"
	return super.hint()

# --- one tick -----------------------------------------------------------------------------------

func _physics_process(dt:float) -> void:
	super._physics_process(dt)
	if not playing: return
	_hold_back()
	_draw_chain()

func _chapter_step(dt:float) -> void:
	var before:=ready_told
	super._chapter_step(dt)       # wakes the boss by itself
	if result!="" or not busy_chapter() or scene!="": return
	var id:String=chapters[chapter].id
	if id=="gods" and ready_told:
		if not before:
			for b in beasts: if b.get_meta("role")=="gods": mind_of(b).calm=true
			_scene("gods")
			return
		# The second one leaves its place once the first is badly hurt.
		var a=_god("anubis")
		var h_=_god("horus")
		if h_!=null and mind_of(h_).calm and (a==null or a.hp<.22*a.max_hp):
			mind_of(h_).calm=false
			sound.play("roar",h_.head_point(),5.,3.)
			camera.kick(.7)
			hud.line("호루스가 날개를 편다! 붉은 원이 따라오면 멈추지 말고 달리자.",4.)
	if id=="boss":
		var s=role("boss")
		if s!=null and not s.merged and s.alive() and s.hp<.45*s.max_hp and s.on_feet() and hero.alive(): _scene("merge")

func _god(kind:String):
	for b in beasts: if b.kind==kind and b.alive(): return b
	return null

# --- scenes -----------------------------------------------------------------------------------------

func _scene(name:String) -> void:
	if name=="awake":
		hud.clear_lines()
		super._scene(name)
		hud.line("모래가 쏟아진다. 스핑크스가 일어선다.",3.4)
		return
	hud.clear_lines()
	scene=name
	scene_t=0.
	locked=true
	match name:
		"asleep":
			hero.position=Vector3(1.4,0,2.4)
			hero.facing=Vector2(-.2,-1).normalized()
			hero.look=hero.facing
			for m in minds: if m.me.get_meta("role")!="": m.calm=true
			camera.eye=Vector3(46.,34.,-6.)
			camera.look=Vector3(0,10.,-70.)
			camera.fov=46.
			hud.line("긴 잠에서 깨니, 사람들이 산을 쌓고 있었다.",3.6)
		"haul":
			camera.eye=Vector3(-52.,2.2,26.)
			camera.look=Vector3(-60.,1.6,16.)
			hud.line("돌 하나에 열네 명. 채찍 소리에 맞춰.",3.)
		"whip":
			var o=overseer()
			if o!=null:
				o.position=Vector3(4.1,0,3.1)
				o.facing=(hero.at()-o.at()).normalized()
				o.look=o.facing
			hud.line("깎이고 깎여, 이제 사람만 하다. 1.8 m. 발목에는 사슬.",3.6)
		"gods":
			var a=_god("anubis")
			if a==null: return _gods_up()
			camera.kick(.8)
			sound.play("boom",a.position,3.,3.)
			for k in 6: world.dust(a.position+Vector3(sin(k*1.1)*.3,.14*k,cos(k*1.1)*.3)*a.h,.16*a.h,Color("#b9a98a"))
			hud.line("아누비스의 눈에 불이 켜진다.",3.)
		"merge":
			var s=role("boss")
			s.enter("hurt")
			s.stun=99.
			s.dazed=true
			if hero.climb_on!=null: hero._let_go()
			_raise_pharaoh(s)
			hud.line("파라오: “돌이여, 나를 삼켜라!”",3.4)
			sound.play("horn",s.position,3.,3.)

func _raise_pharaoh(s) -> void:
	pharaoh=SandRig.new()
	add_child(pharaoh)
	pharaoh.setup("overseer")
	pharaoh.tool.hide()
	pharaoh.scale=Vector3.ONE*2.6
	pharaoh.position=s.position+s.dir3(s.facing.orthogonal())*.9*s.h
	pharaoh.position.y=.6*s.h

func skip_scene() -> void:
	hud.clear_lines()
	match scene:
		"awake": _boss_up()
		"gods": _gods_up()
		"merge": _merged()
		_:
			hero.position=Vector3(1.4,0,2.4)
			_set_out()

# From the pictures to the first lesson.
func _set_out() -> void:
	var o=overseer()
	if o!=null:
		o.position=Vector3(BEAT[0].x,0,BEAT[0].y)
		o.enter("move")
	watch_leg=0
	watch_t=0.
	camera.started=false
	_begin_lessons()

func _gods_up() -> void:
	scene=""
	locked=false
	camera.started=false
	var a=_god("anubis")
	if a!=null: mind_of(a).calm=false

func _merged() -> void:
	scene=""
	locked=false
	camera.started=false
	if pharaoh!=null: pharaoh.queue_free()
	pharaoh=null
	var s=role("boss")
	if s==null: return
	if not s.merged: s.merge()
	s.enter("move")
	hud.line("스핑크스가 왕관을 썼다. 새 보석도 깨야 한다!",4.)

func _play_scene(step:float,dt:float) -> void:
	if scene=="awake":
		super._play_scene(step,dt)
		return
	scene_t+=step
	var at:Vector3=hero.position
	match scene:
		"asleep":
			var k:=smoothstep(0.,1.,scene_t/4.6)
			_film(Vector3(46.,34.,-6.).lerp(Vector3(26.,12.,8.),k),Vector3(0,10.,-70.).lerp(Vector3(-6.,7.,-60.),k),46.,dt,2.2)
			if scene_t>4.4: _scene("haul")
		"haul":
			var s:Dictionary=world.sleds[0]
			var p:=Vector3(s.thing.at.x,0,s.thing.at.y)
			_film(p+Vector3(13.,2.6,8.5),p+Vector3(5.,1.4,0),46.,dt,3.)
			if scene_t>3.2: _scene("whip")
		"whip":
			_film(at+Vector3(-2.4,1.5,3.4),at+Vector3(.5,1.0,-.4),46.,dt,3.4)
			var o=overseer()
			if o!=null and scene_t>1.1 and scene_t-step<=1.1:
				o.enter("punch","jab_spear")
				o.struck={hero.get_instance_id():true}
			if scene_t>1.45 and scene_t-step<=1.45:
				var dir:Vector2=(hero.at()-(o.at() if o!=null else Vector2(9,0))).normalized()
				sound.play("whip",at,1.4,1.4)
				camera.kick(.5)
				hero.enter("hurt")
				hero.stun=.8
				hero.take_blow("chest",dir,1.,hero.chest_point())
			if scene_t>3.4: _set_out()
		"gods":
			var a=_god("anubis")
			if a==null: return _gods_up()
			var to:Vector2=(hero.at()-a.at()).normalized()
			a.facing=a.facing.rotated(clampf(a.facing.angle_to(to),-step*.9,step*.9))
			a.look=a.facing
			_film(a.position+a.dir3(to)*1.5*a.h+a.dir3(to.orthogonal())*.7*a.h+Vector3.UP*.35*a.h,a.position+Vector3.UP*.62*a.h,50.,dt,2.2)
			if scene_t>1.8 and scene_t-step<=1.8:
				sound.play("roar",a.head_point(),5.,3.)
				camera.kick(.9)
			if scene_t>3.6: _gods_up()
		"merge":
			var s=role("boss")
			if s==null: return _merged()
			s.stun=99.
			var out:Vector3=s.dir3(s.facing)
			var side:Vector3=s.dir3(s.facing.orthogonal())
			_film(s.position+out*1.75*s.h+side*.8*s.h+Vector3.UP*.55*s.h,s.position+Vector3.UP*.72*s.h,54.,dt,2.4)
			var head:Vector3=s.rig.point("head")
			if pharaoh!=null:
				var k:=smoothstep(.6,2.2,scene_t)
				var from:Vector3=s.position+side*.9*s.h+Vector3.UP*.6*s.h
				pharaoh.position=from.lerp(head,k)+Vector3.UP*sin(PI*k)*.25*s.h
				pharaoh.rotation=Vector3(0,scene_t*5.,0)
				pharaoh.scale=Vector3.ONE*2.6*(1.-.75*smoothstep(1.7,2.2,scene_t))
				if fposmod(scene_t,.12)<step: world.chips(pharaoh.position+Vector3.UP*1.5,.12,Color("#ffd24a"),4,Vector2.ZERO)
			if scene_t>2.2 and scene_t-step<=2.2:
				s.merge()
				if pharaoh!=null: pharaoh.queue_free()
				pharaoh=null
				hud.flash_white=.7
				camera.kick(1.2)
				sound.play("roar",head,7.,4.)
				for k in 8: world.dust(s.position+Vector3(cos(k*.8)*.5,.1*k,sin(k*.8)*.5)*s.h,.2*s.h,Color("#e2c48c"))
			if scene_t>4.2: _merged()
