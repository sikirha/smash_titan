extends "res://scripts/medieval/medieval.gd"
# The Modern era: the giant wakes at 50 m inside an iceberg that a harbour has moored
# as a sight, walks into the city and grows to a kilometre while the army sends
# everything it has, from tanks to a giant robot of its own size. Then comes the one
# thing nobody outgrows, and the story is back in the Jurassic.
#   godot --path giant-demo res://modern.tscn

const Metropolis := preload("res://scripts/modern/metropolis.gd")
const Citizens := preload("res://scripts/modern/citizens.gd")
const Army := preload("res://scripts/modern/army.gd")
const Traffic := preload("res://scripts/modern/traffic.gd")
const Robot := preload("res://scripts/modern/robot.gd")
const RobotBot := preload("res://scripts/modern/robot_bot.gd")
const RobotRig := preload("res://scripts/modern/robot_rig.gd")
const CityMatch := preload("res://scripts/modern/modern_match.gd")
const CityPilot := preload("res://scripts/modern/modern_pilot.gd")
const Mesher := preload("res://scripts/paleo_mesh.gd")

const FIFTY := 5590000.         # 50 m on the size law
const KILOMETRE := 1e10
const BOMB_FROM := Vector3(-2600,5200,-3400)

const CITY_CHAPTERS := [
	{"id":"wake","name":"빙하","floor":5.3e6,"ready":0.},
	{"id":"tanks","name":"전차 부대","goal":"전차 부수기","floor":5.4e6,"ready":1.3e7,"count":8,
		"line":"사이렌이 울린다. 전차가 거리를 막기 전에 항구와 집들을 부수고 먹어 커지자.","go":"전차 부대다! 밟거나 차 버리자. R로 집어 들면 던질 수 있다.","won":"전차가 고철이 되었다. 하늘에서 바람 소리가 난다."},
	{"id":"helis","name":"헬기 편대","goal":"헬기 떨어뜨리기","floor":1.1e7,"ready":4.0e7,"count":6,
		"line":"헬기가 줄을 쏘아 나를 묶으려 한다. 아파트를 무너뜨리며 헬기 높이까지 자라자.","go":"이제 헬기가 가슴 높이다! 주먹으로 치거나, 줄이 걸리면 Q를 누르고 있어라.","won":"헬기가 모두 떨어졌다. 이제 빌딩이 어깨 아래다."},
	{"id":"jets","name":"전투기와 미사일","goal":"전투기와 발사대 부수기","floor":3.2e7,"ready":1.37e8,"count":7,
		"line":"더 빠른 것이 온다. 도심의 빌딩을 삼키자. 붉은 원이 보이면 비켜라.","go":"낮게 날아드는 전투기는 때맞춰 주먹! 발사대는 달려가 밟아 버리자.","won":"하늘이 조용해졌다. 도시의 불빛만 남았다."},
	{"id":"towers","name":"마천루","goal":"이름난 마천루 무너뜨리기","floor":1.0e8,"ready":4.8e8,"count":5,
		"line":"도심 한가운데 바늘 같은 탑이 섰다. 555 m. 아직은 올려다본다. 더 먹자.","go":"가장 높은 다섯. 어깨로 들이받고, 무너지는 탑으로 옆 건물까지 쓸어 버리자!","won":"도시에서 가장 높은 것은 이제 나다. 그런데 북쪽에서… 무언가 켜진다."},
	{"id":"boss","name":"거대 로봇","goal":"거대 로봇 쓰러뜨리기","kind":"robot","floor":5.0e8,"ready":1.9e9,"count":1,
		"line":"북쪽 조선소의 비계 속에 나만 한 쇳덩이가 서 있다. 저것이 움직이기 전에 커지자.","go":"로봇이 깨어났다! 건물을 뽑아 던지거나 같은 곳을 거듭 때리면 장갑이 떨어진다!","won":"로봇이 멈췄다. 이제 1 km까지 한 걸음이다."},
	{"id":"end","name":"1 km","goal":"1 km까지 커지기","floor":2.6e9,"ready":9.95e9,"count":1,
		"line":"남은 도시와 로봇의 잔해까지 모두 삼키자. 1 km가 눈앞이다.","go":"1 km. 구름이 발밑에 있다.","won":"빛."},
]
# How much of a meal stays on the body, by chapter: what is left of the city looks small
# to a giant of half a kilometre, so each bite has to count for more.
const RICH := [.45,.34,.34,.36,.55,1.2,2.2]
# Seconds the growing in each chapter should take someone who keeps eating. Whoever is
# behind gets more out of a meal, whoever is ahead less (pace): a downtown that is
# already gone must not leave the giant hungry for a quarter of an hour.
const PAR := [30.,60.,55.,60.,120.,120.,110.]
const FIERCE := [.9,.9,.9,.9,.85,.66,.4]   # and what the army does to it; the last walk is a triumph
# What has to be shot down in a chapter, in the order it is sent, and how many at once.
const QUOTAS := {
	"tanks":{"send":["tank","tank","tank","tank","tank","tank","tank","tank"],"at_once":4},
	"helis":{"send":["heli","heli","heli","heli","heli","heli"],"at_once":3},
	"jets":{"send":["jet","launcher","jet","jet","launcher","jet","jet"],"at_once":4},
}
const CITY_BEASTS := [
	{"kind":"robot","mass":2.7e9,"at":Metropolis.YARD,"role":"boss","title":"거대 로봇","ignore":0.},
]
const CITY_LESSONS := [
	{"id":"ice","line":"차갑다. 얼음 속이다. 그런데 이번에는… 몸이 그대로다. 50 m!","goal":"연달아 눌러 얼음 깨기","keys":["좌클릭"],"need":8},
	{"id":"eat","line":"배가 고프다. 저 부두의 창고와 컨테이너면 한입거리다.","goal":"부두로 걸어가 밟고 부수고 먹기","keys":["W","A","S","D","좌클릭"],"need":5},
	{"id":"grab","line":"무엇이든 뽑아 들 수 있다. 배도, 기중기도, 건물도.","goal":"배나 건물 앞에서 뽑아 들기","keys":["R"],"need":1},
	{"id":"throw","line":"도시 한가운데로 던져 주자.","goal":"든 채로 누르고 있다가 떼어 던지기","keys":["우클릭 꾹"],"need":1},
]
const CITY_WORDS := {
	"title":"현대 시대",
	"bright":true,
	"intro":"빙하 속에서 50 m 그대로 깨어난 거인이 도시를 삼키며 1 km가 될 때까지. 군대가 가진 모든 것이 막아선다.",
	"tips":"\n건물, 배, 기중기, 달리는 열차 앞에서 R로 뽑아 들어요. 긴 것을 들고 우클릭을 누르고 있으면 한 바퀴를 쓸어 버려요.\n전차와 헬기도 R로 잡아요. 몸에 줄이 걸리면 Q를 누르고 있어 줄째로 낚아채요. 붉은 원은 미사일이 떨어질 자리예요.",
	"end":"현대 시대를 끝냈다",
	"grown":"50 m로 깨어난 몸이 %s가 되었다.",
	"kills":"부순 병기",
	"stay":"1 km로 도시에 남기",
	"next":"다시 처음으로: 쥬라기 시대",
	"next_line":"핵의 빛이 거인을 흩어 시간을 거슬러 던진다. 1억 5천만 년 전, 10 cm. 연 노드는 남는다.",
	"next_scene":"res://jurassic.tscn",
	"short":{"tanks":"전차","helis":"헬기","jets":"전투기","towers":"마천루","boss":"거대 로봇","end":"1 km"},
}

var army := Army.new()
var traffic := Traffic.new()
var iceberg:Node3D
var ice_mat:StandardMaterial3D
var unsent := []
var stand_in:Landmark           # what the pointer shows while nobody of the goal is here
var send_t := 0.
var bomb:MeshInstance3D
var front := 0.                 # how far the last explosion has come, metres
var doomed := []
var doom_i := 0
var zero := Vector2.ZERO
var heard := 0.                 # height the voices were set for
var clouds:MultiMeshInstance3D
var chapter_t := 0.
var chapter_from := FIFTY       # weight at its start
var paper := 0.                 # seconds until there may be news again

func _init() -> void:
	super._init()
	era="modern"
	chapters=CITY_CHAPTERS
	animals=CITY_BEASTS
	lessons=CITY_LESSONS
	words=CITY_WORDS
	ruler=[45.,1150.]
	rich=.55
	feast=.40
	fierce=.9
	waits=[1.4,1.3,1.2,1.1,1.05,1.,1.]
	save_path="user://modern.save"
	edge=Metropolis.CITY_EDGE
	last=0.

func make_world():
	return Metropolis.new()

func make_match():
	return CityMatch.new()

func make_beast(_kind:String):
	return Robot.new()

func make_rig(_kind:String):
	return RobotRig.new()

func make_mind(_kind:String):
	return RobotBot.new()

func make_people():
	return Citizens.new()

func make_pilot(seed_:int):
	return CityPilot.new(self,seed_)

func stature(_kind:String) -> float:
	return 1.

func start_weight() -> float:
	return FIFTY

func landmarks() -> Dictionary:
	return {"tanks":70.,"helis":110.,"jets":180.,"towers":298.,"end":1000.}

func remains(_b) -> Array:
	return ["scrap","mineral"]

func _ready() -> void:
	army.stage=self
	traffic.stage=self
	add_child(army)
	super._ready()
	camera.sight=26000.
	_make_clouds()
	for i in 14:
		var m:MeshInstance3D=marks[0].duplicate()
		m.material_override=marks[0].material_override.duplicate()
		add_child(m)
		marks.append(m)

func _make_sounds() -> void:
	super._make_sounds()
	if sound.bank.has("siren"): return
	sound.bank["siren"]=sound.load_or_make("siren",func(t,_n,_l): return tanh((sin(TAU*(420.*t+95.*(1.-cos(TAU*t/2.4))*1.2/TAU*2.4))+.35*sin(TAU*(841.*t+190.*(1.-cos(TAU*t/2.4))*1.2/TAU*2.4)))*.8)*smoothstep(0.,.3,t)*(1.-smoothstep(4.2,4.8,t))*.32,4.8)
	sound.bank["whip"]=sound.load_or_make("whip",func(t,n,_l): return n*exp(-absf(t-.13)*55.)*.35*float(t<.13)+(n*.9+sin(TAU*1400.*t)*.3)*exp(-maxf(0.,t-.13)*70.)*float(t>=.13),.3)
	sound.bank["laser"]=sound.bank.get("laser",sound.load_or_make("ray",func(t,n,_l): return (sin(TAU*(180.*t+30.*sin(TAU*23.*t)))+.4*n)*sin(PI*minf(t/2.2,1.))*.4,2.2))

func start(c:Dictionary) -> void:
	army.clear()
	if traffic.get_parent()==null:
		add_child(traffic)
		traffic.build()
	hud.blackout=0.
	super.start(c)

func _hero(weight:float,at:Vector2) -> void:
	super._hero(weight,Metropolis.BERTH if chapter==0 else at)

func _menu_view() -> void:
	_set_out_ice()
	camera.fov=50.
	camera.near=1.
	camera.far=camera.sight
	camera.look_at_from_position(Vector3(120,95,1250),Vector3(-60,75,0))

func _laid_out() -> void:
	told.clear()
	_new_pace()
	unsent.clear()
	send_t=0.
	paper=0.
	heard=0.
	doomed.clear()
	if bomb!=null: bomb.queue_free()
	bomb=null
	landmarks_={"towers":[]}
	for t in world.grand: landmarks_.towers.append(_mark(t))
	if chapter>4:
		for m in landmarks_.towers: world.uproot(m.thing)
	if chapter>5:
		for t in world.things: if t.kind=="scaffold": world.uproot(t)
	stand_in=_mark(world.grand[0])
	people.restart()
	people.visible=true
	traffic.restart()
	world.light_the_day(float(chapter),true)
	for m in minds: m.calm=true
	_set_out_ice()
	iceberg.visible=chapter==0

func _mark(t:Dictionary) -> Landmark:
	var m:=Landmark.new()
	m.thing=t
	m.h=t.h
	m.position=Vector3(t.at.x,0,t.at.y)
	return m

func castle_broken() -> bool:
	return false

func _home_of_size(_height:float) -> Vector2:
	match mini(chapter,6):
		0: return Metropolis.BERTH
		1: return Vector2(0,660)
		2: return Vector2(-55,330)
		3: return Vector2(-55,110)
		4: return Vector2(-55,-55)
		5: return Vector2(-160,-1200)
	return Vector2(-160,-900)

# --- the ice -------------------------------------------------------------------------------

func _set_out_ice() -> void:
	if iceberg!=null: return
	iceberg=Node3D.new()
	add_child(iceberg)
	iceberg.position=Vector3(Metropolis.BERTH.x,-14.,Metropolis.BERTH.y)
	ice_mat=StandardMaterial3D.new()
	ice_mat.vertex_color_use_as_albedo=true
	ice_mat.vertex_color_is_srgb=true
	ice_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.albedo_color=Color(1,1,1,.50)
	ice_mat.roughness=.12
	ice_mat.metallic_specular=.8
	ice_mat.rim_enabled=true
	ice_mat.rim=.7
	ice_mat.cull_mode=BaseMaterial3D.CULL_BACK
	var solid:=StandardMaterial3D.new()
	solid.vertex_color_use_as_albedo=true
	solid.vertex_color_is_srgb=true
	solid.roughness=.35
	var clear_:=Mesher.new()
	clear_.bulb(Vector3(0,33,0),Vector3(27,37,23),Color("#bfe6f2"),9,6,.22)
	clear_.bulb(Vector3(-15,16,4),Vector3(20,24,19),Color("#a8d8ea"),8,5,.25)
	clear_.bulb(Vector3(17,14,-5),Vector3(18,21,18),Color("#cdeef6"),8,5,.25)
	var base:=Mesher.new()
	base.bulb(Vector3(0,6,0),Vector3(54,13,44),Color("#6f909f"),13,4,.2)
	base.bulb(Vector3(-36,8,-10),Vector3(21,24,19),Color("#648797"),8,5,.28)
	base.bulb(Vector3(38,7,8),Vector3(19,19,17),Color("#7697a5"),8,5,.28)
	for pair in [[clear_,ice_mat],[base,solid]]:
		var m:=MeshInstance3D.new()
		m.mesh=pair[0].finish()
		m.material_override=pair[1]
		iceberg.add_child(m)

func _keep_reference() -> void:
	super._keep_reference()
	if not army.ropes.is_empty(): hero.intent.move*=army.drag()
	if not frozen(): return
	hero.intent.move=Vector2.ZERO
	var hit:bool=hero.intent.hits.has("punch")
	hero.intent.hits.clear()
	hero.intent.down.clear()
	hero.position=Vector3(Metropolis.BERTH.x,hero.position.y,Metropolis.BERTH.y)
	hero.vel=Vector2.ZERO
	if not hit or lesson<0: return
	did+=1
	camera.kick(.25+.06*did)
	ice_mat.albedo_color.a=.50+.05*did
	iceberg.rotation=Vector3(randf_range(-1,1),0,randf_range(-1,1))*.012*did
	game.note("block",hero,.5+.1*did,hero.chest_point())
	world.chips(hero.chest_point()+Vector3(0,0,18),.05*hero.h,Color("#dff3fa"),4+did*2,Vector2(0,1))

func frozen() -> bool:
	return iceberg!=null and iceberg.visible and chapter==0

func _break_ice() -> void:
	iceberg.hide()
	ice_mat.albedo_color.a=.50
	slow=maxf(slow,.8)
	camera.kick(1.)
	sound.play("crack",hero.position,3.,2.5)
	sound.play("roar",hero.head_point(),4.,3.)
	for k in 9: world.dust(hero.position+Vector3(cos(k*.7)*26.,8.+5.*(k%4),sin(k*.7)*24.),17.,Color("#e9f6fa"))
	for k in 4: world.chips(hero.position+Vector3(0,14.+12.*k,0),.12*hero.h,Color("#d8f0f8"),16,Vector2.ZERO)
	hero.say("깨졌다!","good")
	people.misdeed(hero.at(),10.)

func _begin_lessons() -> void:
	scene=""
	locked=false
	hud.title_card("현대 시대","빙하에서 깨어난 거인")
	_next_lesson(0)

func _next_lesson(i:int) -> void:
	if i==1: _break_ice()
	super._next_lesson(i)
	if i>=lessons.size(): sound.play("siren",hero.position+Vector3(0,60,-300),1.,3.)

func _new_pace() -> void:
	rich=RICH[mini(chapter,6)]
	chapter_t=0.
	chapter_from=hero.prime

func pace() -> float:
	if chapter==0 or not busy_chapter() or ready_told: return 1.
	var way:float=log(maxf(1.05,chapters[chapter].ready/chapter_from))
	var done:=log(maxf(.5,hero.prime/chapter_from))/way
	return clampf(exp(3.2*(chapter_t/PAR[chapter]-done)),.4,5.)

func absorb(worth:float,material:String,special:float,by_hand:bool,own:=false) -> void:
	rich=RICH[mini(chapter,6)]*pace()
	super.absorb(worth,material,special,by_hand,own)

func _apply_growth() -> void:
	fierce=FIERCE[mini(chapter,6)]
	super._apply_growth()

# --- chapters ----------------------------------------------------------------------------------

func _open_chapter() -> void:
	super._open_chapter()
	_new_pace()
	for m in minds: m.calm=true
	unsent.clear()
	if not busy_chapter(): return
	var id:String=chapters[chapter].id
	if QUOTAS.has(id): unsent=QUOTAS[id].send.duplicate()

func targets() -> Array:
	if not busy_chapter(): return []
	var id:String=chapters[chapter].id
	if QUOTAS.has(id):
		var out:=army.goals()
		for i in unsent.size(): out.append(stand_in)
		return out
	if id=="end":
		if not stand_in.alive(): stand_in=_next_standing()
		return [stand_in]
	if stand_in!=null and landmarks_.has(id): return landmarks_[id].filter(func(m): return m.alive())
	return super.targets()

# Something still upright and near, for the pointer.
func _next_standing() -> Landmark:
	var best:Dictionary=world.things[0]
	var near:=INF
	for i in range(0,world.things.size(),3):
		var t:Dictionary=world.things[i]
		if t.down or t.fall>=0. or t.tough<20.: continue
		var d:float=t.at.distance_to(hero.at())
		if d<near:
			near=d
			best=t
	return _mark(best)

func hunted(_who) -> bool:
	return false

func _chapter_step(dt:float) -> void:
	paper=maxf(0.,paper-dt)
	chapter_t+=dt
	var id:String=chapters[chapter].id if busy_chapter() else ""
	if id=="end" and lesson<0 and result=="" and hero.prime>=chapters[chapter].ready and hero.alive() and hero.on_feet():
		_scene("nuke")
		return
	super._chapter_step(dt)
	if not busy_chapter() or result!="" or scene!="": return
	id=chapters[chapter].id
	if not QUOTAS.has(id): return
	if not stand_in.alive(): stand_in=_next_standing()
	if not ready_told or unsent.is_empty(): return
	send_t-=dt
	if send_t>0. or army.goals().size()>=QUOTAS[id].at_once: return
	send_t=.9
	army.send(unsent.pop_front(),true)

func wrecked(u) -> void:
	kills+=1
	people.misdeed(hero.at(),4.)
	world.won+={"tank":8e9,"heli":4e10,"jet":1.2e11,"launcher":3e10}[u.kind]
	if kills%10==0: _news("군 병기 %d대째 손실" % kills)

func tied() -> void:
	if told.has("tied"): return
	told["tied"]=true
	hud.line("줄이 몸을 당긴다. Q를 누르고 버티면 헬기째 낚아챈다. R로 끌어와 잡아도 된다.",4.5)

func crushed_car(_at:Vector2) -> void:
	people.misdeed(_at,.3)
	if traffic.crushed%6==1: sound.play("crunch",hero.position,.5,.35)

# A small building trodden flat on the way.
func trodden(t:Dictionary) -> void:
	people.misdeed(t.at,.5)
	if t.has("train"): _news("도시 철도 전 구간 운행 중단")

func swallow(kilos:float) -> void:
	if hero.alive(): absorb(kilos,"mineral",0.,false)

func blast_off(t:Dictionary) -> void:
	army.burst(Vector3(t.at.x,.2*t.h,t.at.y),t.blast,8.,true)
	camera.kick(.8)
	sound.play("boom",Vector3(t.at.x,20,t.at.y),2.,3.)
	if t.kind=="reactor": _news("북서 발전소 폭발… 도시 절반 정전")

# --- the alarm ---------------------------------------------------------------------------------------

func least_alarm() -> int:
	if lesson>=0 or scene!="" or not busy_chapter(): return 0
	return [0,1,2,3,3,4,5][chapter]

func alarm(level:int) -> void:
	if told.has(level) or lesson>=0: return
	told[level]=true
	if level>1: sound.play("siren",hero.position+Vector3(0,hero.h,-3.*hero.h),1.,2.5)
	match level:
		1: _news("항구 빙산에서 거대 생명체 출현",true)
		2: _news("시 전역 대피령, 기갑 부대 출동",true)
		3: _news("공군 출격… 국가 비상사태 선포",true)
		4: _news("거인 키 300 m 돌파, 비밀 병기 가동 승인",true)
		5: _news("모든 병력, 거인을 향해 집결",true)

func _news(text:String,now:=false) -> void:
	if scene!="" or not now and paper>0.: return
	paper=14.
	hud.line("[속보] "+text,3.6)

func evacuation() -> void:
	pass

func may_shoot(_t:Dictionary) -> bool:
	return false

static func money(won:float) -> String:
	if won>=1e16: return "%.1f경 원" % (won/1e16)
	return "%.1f조 원" % (won/1e12) if won>=1e12 else "%d억 원" % roundi(won/1e8)

func status_text() -> String:
	if scene!="" or lesson>=0: return ""
	var stars:=""
	for i in 5: stars+="★" if i<people.stars else "☆"
	return "군 대응 %s    도시 파괴 %d%%    피해액 %s" % [stars,mini(100,roundi(world.ruin()*100.)),money(world.won)]

const FAMOUS := {"needle":"555 m 바늘탑 붕괴","stadium":"올림픽 경기장 붕괴","mast":"남산 전파탑 붕괴, 방송 중단","wheel":"해변 대관람차 쓰러져","cooling":"발전소 냉각탑 붕괴","bridge":"강을 잇는 다리 끊겨","ship":"부두의 화물선 침몰","lab":"빙하 연구소 전파"}

func razed(t:Dictionary) -> void:
	people.misdeed(t.at,3. if t.tough<30. else 9.)
	if t.tough>.24*hero.h and t.at.distance_to(hero.at())<12.*hero.h: camera.kick(clampf(t.tough/hero.h*.8,.1,.8))
	if FAMOUS.has(t.kind) and not told.has(t.kind):
		told[t.kind]=true
		_news(FAMOUS[t.kind],true)
	elif t.has("train"): _news("달리던 열차, 거인 손에 들려")

func plate_off(part:String) -> void:
	slow=maxf(slow,.5)
	camera.kick(.7)
	if told.has(part): return
	told[part]=true
	hud.line(Robot.SHELL_NAMES[part]+"이 떨어져 나갔다. 속이 드러났다!",2.6)

# --- food --------------------------------------------------------------------------------------------------

func _feed_the_land(dt:float) -> void:
	if lesson>=0 or scene!="": return
	food_timer-=dt
	if food_timer>0.: return
	food_timer=.8
	var h:float=hero.h
	var n:=0
	for p in game.props:
		if p.gone or p.lost or p.bit: continue
		if p.worth>.018*hero.prime and p.position.distance_to(hero.position)<11.*h: n+=1
	for t in world.near(hero.at(),minf(4.*h,520.)):
		if t.fall<0. and t.tough>.12*h and t.tough<1.1*h: n+=1
		if n>=5: break
	for k in maxi(0,4-n):
		var at:Vector2=hero.at()+Vector2.from_angle(world.rng.randf()*TAU)*world.rng.randf_range(4.,8.)*h
		if at.length()>edge-.3*h or world.dry(at)<8.: continue
		world._morsel_for(at,h*world.rng.randf_range(.75,1.1),hero.prime)
	for p in game.props:
		if p.bit and p.age>25. or p.has_meta("late") and p.age>30. and p.position.distance_to(hero.position)>14.*h+40.:
			p.gone=true
			p.hide()

func root_name(t:Dictionary) -> String:
	if t.has("name"): return t.name
	return {"ship":"화물선","gantry":"항만 크레인","containers":"컨테이너","homes":"집","bridge":"다리","gasball":"가스 탱크","rail":"고가 철로","grove":"숲","train":"열차","mast":"전파탑"}.get(t.kind,"건물")

func _show_reach() -> void:
	super._show_reach()
	if reach_part!="" or not hero.free_to_act() or scene!="": return
	var u:Dictionary=army.reach_choice(hero)
	if u.is_empty(): return
	reach_part="R  %s %s" % [Army.NAMES[u.unit.kind],"줄째 끌어오기" if u.unit.cable!="" else "잡기"]
	reach_mark.show()
	reach_mark.position=u.unit.position+Vector3.UP*u.unit.r
	reach_mark.scale=Vector3.ONE*.05*hero.h
	reach_mark.material_override.albedo_color=Color(.35,1.,.85,.85)

func hint() -> String:
	if not hero.alive() or result!="": return ""
	if lesson<0:
		for m in game.stomp_marks:
			if Vector2(m.at.x,m.at.z).distance_to(hero.at())<m.r+.2*hero.h: return "붉은 원 밖으로!  못 피하면 Q로 막기"
		for b in rivals:
			if b.state=="ray": return "광선이 쫓아온다!  옆으로 계속 달리기"
		if not army.ropes.is_empty(): return "Q 누르고 있기: 줄째로 낚아채기   R 헬기 끌어오기"
		for u in army.units:
			if u.kind=="jet" and u.low and not u.done and u.state!="away" and u.alive() and u.at().distance_to(hero.at())<5.*hero.h: return "전투기가 정면으로 온다!  때맞춰 좌클릭, 아니면 Q"
		if hero.state=="move" and reach_part=="":
			for b in rivals:
				if "plate" in b and b.covered()>0 and b.alive() and b.on_feet(): return "건물을 뽑아 던지거나 같은 곳을 거듭 때려 장갑 벗기기"
	if hero.state=="hold" and hero.carry!=null and "tall" in hero.carry and hero.carry.tree and not "kind" in hero.carry: return "우클릭 누르고 있기: 한 바퀴 쓸어 버리기   떼면 던지기   좌클릭 휘두르기"
	return super.hint()

# --- one tick --------------------------------------------------------------------------------------------------

func _physics_process(dt:float) -> void:
	super._physics_process(dt)
	if not playing: return
	var step:=dt*rate
	army.step(step)
	_drift(step)
	traffic.step(step)
	if not hero.rig.visible:
		for r in rings: r[0].hide()
	if absf(hero.h-heard)>.05*hero.h: _tune_voices()

# A blow of a giant of a kilometre is heard as near as one of a giant of ten metres.
func _tune_voices() -> void:
	heard=hero.h
	var k:=maxf(1.,heard/30.)
	for v in sound.voices:
		v.unit_size=30.*k
		v.max_distance=500.*k

func _happened(kind:String,who,at:Vector3,force:float) -> void:
	super._happened(kind,who,at,force)
	if kind=="throw" and who==hero: _lead_throw()

# What is thrown toward a machine finds it.
func _lead_throw() -> void:
	for p in game.props:
		if p.thrower!=hero or p.resting or p.vel==Vector3.ZERO or p.has_meta("led"): continue
		var u=army.in_the_way(hero.position,hero.aim_dir(),8.*hero.h)
		if u==null: return
		var to:Vector3=u.position+Vector3(u.vel.x,0,u.vel.z)*.3-p.position
		var time:=clampf(to.length()/(7.*hero.h*hero.tempo),.18,.9)
		p.vel=to/time+Vector3.UP*.5*30.*p.unit*time
		p.set_meta("led",true)
		return

func _revive() -> void:
	super._revive()
	army.shells.clear()
	for f in army.falls: f.node.queue_free()
	army.falls.clear()
	for u in army.units:
		if u.alive():
			u.cable=""
			army._place(u)
			u.wait=4.

# --- scenes --------------------------------------------------------------------------------------------------------

func _film(eye:Vector3,look:Vector3,angle:float,dt:float,speed:=4.) -> void:
	super._film(eye,look,angle,dt,speed)
	camera.near=2.
	camera.far=camera.sight
	var amp:float=camera.shake*camera.shake*.03*camera.position.distance_to(camera.look)
	camera.position+=Vector3(sin(camera.shake_t*1.1),sin(camera.shake_t*1.37+1.),0)*amp

func _scene(name:String) -> void:
	if name=="awake":
		hud.clear_lines()
		super._scene(name)
		for t in world.things: if t.kind=="scaffold" and t.fall<0.: world.fell(t,Vector2(.3,1.).normalized(),null)
		sound.play("siren",role("boss").position,1.,4.)
		hud.line("비계가 무너진다. 쇳덩이의 눈에 불이 켜진다.",3.4)
		return
	scene=name
	scene_t=0.
	locked=true
	match name:
		"asleep":
			hero.position=Vector3(Metropolis.BERTH.x,0,Metropolis.BERTH.y)
			hero.facing=Vector2(0,1)
			hero.look=hero.facing
			camera.eye=Vector3(-950,520,-1500)
			camera.look=Vector3(-100,120,-200)
			camera.fov=50.
			hud.line("눈이 쌓이고, 얼음이 되고, 천 년이 흘렀다.",3.6)
		"moored":
			hud.line("사람들은 빙하 속의 거인을 끌어다 항구에 세워 두었다. 구경거리로.",4.)
		"nuke":
			hud.clear_lines()
			army.clear()
			game.stomp_marks.clear()
			if hero.carry!=null: hero._drop()
			hero.enter("move")
			hero.vel=Vector2.ZERO
			hero.hp=hero.max_hp
			sound.play("siren",hero.position+Vector3(0,.5*hero.h,0),1.,4.)
			hud.line("1 km. 구름이 허리를 스친다. 이제 막아서는 것이 없다.",3.4)
		"bomb":
			hud.line("아니, 하나가 남아 있었다.",3.)
			bomb=MeshInstance3D.new()
			bomb.mesh=army.meshes.missile
			bomb.material_override=army.mat
			bomb.scale=Vector3.ONE*22.
			add_child(bomb)
		"blast": _go_off()
		"gone":
			hud.black_card="1억 5천만 년 전 · 쥬라기"

func skip_scene() -> void:
	match scene:
		"awake":
			hud.clear_lines()
			_boss_up()
		"nuke","bomb","blast","gone": _finish()
		_:
			hud.clear_lines()
			camera.started=false
			_begin_lessons()

func _go_off() -> void:
	if bomb!=null: bomb.queue_free()
	bomb=null
	hud.clear_lines()
	zero=hero.at()+Vector2(0,-.4*hero.h)
	front=0.
	doom_i=0
	doomed=world.things.filter(func(t): return not t.down)
	var from:=zero
	doomed.sort_custom(func(a,b): return a.at.distance_squared_to(from)<b.at.distance_squared_to(from))
	hud.flash_white=1.
	camera.kick(1.4)
	sound.play("boom",Vector3(zero.x,200,zero.y),6.,5.)
	army.fx.fireball(Vector3(zero.x,480.,zero.y),430.)
	hero.start_fall(Vector2(0,1))

func _finish() -> void:
	for t in world.things: world.sweep_away(t)
	if bomb!=null: bomb.queue_free()
	bomb=null
	hero.rig.hide()
	_clear_ground()
	scene=""
	locked=false
	hud.blackout=0.
	hud.flash_white=0.
	hud.clear_lines()
	hero.prime=maxf(hero.prime,KILOMETRE)
	hero.weigh()
	_chapter_won()
	hud.clear_lines()

func _play_scene(step:float,dt:float) -> void:
	if scene=="awake":
		super._play_scene(step,dt)
		return
	scene_t+=step
	var at:Vector3=hero.position
	var h:float=hero.h
	match scene:
		"asleep":
			var k:=smoothstep(0.,1.,scene_t/5.)
			_film(Vector3(-950,520,-1500).lerp(Vector3(-330,210,250),k),Vector3(-100,120,-200).lerp(Vector3(0,20,985),k),50.,dt,2.6)
			if scene_t>4.6: _scene("moored")
		"moored":
			var k:=smoothstep(0.,1.,scene_t/4.5)
			_film(at+Vector3(-75,18,105).lerp(Vector3(20,34,82),k),at+Vector3(0,26,0),46.,dt,2.4)
			if scene_t>4.6:
				camera.started=false
				_begin_lessons()
		"nuke":
			var a:=.5+.16*scene_t
			_film(at+Vector3(sin(a)*2.0,.55,cos(a)*2.0)*h,at+Vector3.UP*.55*h,50.,dt,2.)
			if scene_t>4.2: _scene("bomb")
		"bomb":
			var k:=clampf(scene_t/3.4,0.,1.)
			var goal:=at+Vector3(0,.62*h,-.12*h)
			var p:=BOMB_FROM.lerp(goal,k*k)
			var way:=(goal-BOMB_FROM).normalized()
			bomb.position=p
			bomb.look_at(p-way,Vector3.UP)
			for i in 2: army.fx.smoke(p-way*(90.+120.*i),60.,Color("#e8e2da"))
			army.fx.spark(p-way*110.,Vector3.ZERO,70.,Color("#ffb45a"),.08)
			hero.look=Vector2(way.x,way.z).normalized()*-1.
			_film(at+Vector3(.95,.42,1.35)*h,at.lerp(p,.35)+Vector3.UP*.45*h,56.,dt,2.6)
			if fposmod(scene_t,1.1)<step: sound.play("siren",at,1.,3.)
			if k>=1.: _scene("blast")
		"blast":
			hud.flash_white=clampf(1.4-scene_t*.75,0.,1.)
			front+=(500.+420.*scene_t)*step
			while doom_i<doomed.size() and doomed[doom_i].at.distance_to(zero)<front:
				var t:Dictionary=doomed[doom_i]
				world.sweep_away(t)
				if doom_i%23==0: world.dust(Vector3(t.at.x,t.h*.4,t.at.y),90.,Color("#c9a888"))
				doom_i+=1
			var rise:=minf(2400.,420.+560.*scene_t)
			if fposmod(scene_t,.10)<step: _cloud(rise,scene_t)
			# Under the light the body comes apart.
			if scene_t>1.2 and hero.rig.visible:
				hero.rig.hide()
				_clear_ground()
				for i in 5: world.chips(at+Vector3(0,.15*h*i,0),.05*h,Color("#8fd8c8"),14,Vector2.ZERO)
			_film(at+Vector3(2300.,1250.,5200.),at+Vector3.UP*1050.,54.,dt,.9)
			if scene_t>7.: _scene("gone")
		"gone":
			hud.flash_white=0.
			hud.blackout=smoothstep(0.,1.4,scene_t)
			if fposmod(scene_t,.10)<step: _cloud(2600.,7.+scene_t)
			_film(at+Vector3(2300.,1250.,5200.),at+Vector3.UP*1050.,54.,dt,.9)
			if scene_t>4.6: _finish()

func _clear_ground() -> void:
	for r in rings: r[0].hide()
	for p in game.props:
		if p.held_by==null:
			p.gone=true
			p.hide()

# One pulse of the mushroom: a stem from the ground up, a cap that rolls outward and
# cools from fire to ash.
func _cloud(rise:float,age:float) -> void:
	var r:=army.rng
	var foot:=Vector3(zero.x,0,zero.y)
	var hot:=clampf(1.-age/6.,0.,1.)
	for i in 5:
		var y:=rise*(i+r.randf())/5.*.92
		var wide:=150.+130.*pow(absf(y/rise-.45)*1.6,2.)
		var u:=Vector3.RIGHT.rotated(Vector3.UP,r.randf()*TAU)
		army.fx._add(foot+u*wide*r.randf()+Vector3.UP*y,Vector3.UP*170.,wide*1.1,90.,r.randf_range(2.6,3.6),Color("#6a4a3e").lerp(Color("#9a7460"),r.randf()),false,0.,.3)
	var cap:=300.+95.*age
	for i in 8:
		var u:=Vector3.RIGHT.rotated(Vector3.UP,r.randf()*TAU)
		var k:=r.randf()
		var burning:=r.randf()<.55*hot
		army.fx._add(foot+u*cap*(.35+.65*k)+Vector3.UP*(rise+cap*.42*(1.-k*k)-cap*.10),u*cap*.16+Vector3.DOWN*k*30.,cap*.55,cap*.35,1.1 if burning else r.randf_range(2.8,4.),Color("#ffb45a").lerp(Color("#ff5a1e"),r.randf()) if burning else Color("#5a4038").lerp(Color("#a87e66"),r.randf()),burning,0.,.4)
	# A skirt of dust that keeps running along the ground.
	for i in 5:
		var u:=Vector3.RIGHT.rotated(Vector3.UP,r.randf()*TAU)
		army.fx._add(foot+u*minf(front,2600.)*r.randf_range(.8,1.),u*260.+Vector3.UP*40.,170.,240.,2.4,Color("#7d5f4e").lerp(Color("#a98a72"),r.randf()),false,0.,.5)

# --- clouds -------------------------------------------------------------------------------------------------------

# Seen once the giant is tall enough to walk through them.
func _make_clouds() -> void:
	var r:=RandomNumberGenerator.new()
	r.seed=404
	var ball:=SphereMesh.new()
	ball.radial_segments=16
	ball.rings=8
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
void fragment() {
	// Thick in the middle, nothing at the rim.
	float k = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(0.92, 0.90, 0.92);
	ALPHA = 0.36 * k * k;
}
"""
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=ball
	mm.instance_count=30*7
	for i in 30:
		var at:=Vector3(r.randf_range(-3600,3600),r.randf_range(330,470),r.randf_range(-3600,2600))
		var size:=r.randf_range(130.,260.)
		for k in 7:
			var off:=Vector3(r.randf_range(-1.6,1.6),r.randf_range(-.12,.18),r.randf_range(-.7,.7))*size
			mm.set_instance_transform(i*7+k,Transform3D(Basis.from_scale(Vector3(1.6,.42,1.1)*size*r.randf_range(.7,1.25)),at+off))
	clouds=MultiMeshInstance3D.new()
	clouds.multimesh=mm
	clouds.material_override=mat
	clouds.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.hide()
	add_child(clouds)

func _drift(dt:float) -> void:
	clouds.visible=hero.h>560. and not scene in ["blast","gone"] and result!="won"
	clouds.position.x=fposmod(clouds.position.x+14.*dt+900.,1800.)-900.

# The light has taken the giant: the card comes at once, over the empty plain.
func _judge(dt:float) -> void:
	if result!="won":
		super._judge(dt)
		return
	over+=dt
	if over>.5 and not hud.card_open and not free_roam: hud.victory()

# A kilometre tall in a city that never heard of it.
func roam_on() -> void:
	super.roam_on()
	if result!="won": return
	world.restore()
	hero.rig.show()
	hero.position=Vector3(-160,0,-1200)
	hero.lift=0.
	hero.vel=Vector2.ZERO
	hero.hp=hero.max_hp
	hero.weigh()
	army.clear()
	camera.started=false
