extends "res://scripts/jurassic/jurassic.gd"
# The Ice Age: the second era. The giant wakes under the snow, worn down to 70 cm by
# a long sleep, and grows to 3 m past wolves, a smilodon, a woolly rhinoceros and an
# elasmotherium up to a 4.5 m mammoth. The course of a run is that of the Jurassic
# script; here are its chapters, its opening and what only this era has: birds that
# drop stones, people with spears, fire and pits, drums, and contests of strength.
#   godot --path giant-demo res://iceage.tscn

const IceBeast := preload("res://scripts/iceage/ice_beast.gd")
const IceBot := preload("res://scripts/iceage/ice_bot.gd")
const MammalRig := preload("res://scripts/iceage/mammal_rig.gd")
const HunterRig := preload("res://scripts/iceage/hunter_rig.gd")
const Tundra := preload("res://scripts/iceage/tundra.gd")
const IcePilot := preload("res://scripts/iceage/ice_pilot.gd")
const Birds := preload("res://scripts/iceage/terror_birds.gd")

const WOKEN := 130.             # kilograms left after the sleep: 70 cm

const ICE_CHAPTERS := [
	{"id":"wake","name":"긴 잠","floor":110.,"ready":0.},
	{"id":"wolf","name":"다이어울프 무리","goal":"늑대 무리 물리치기","kind":"wolf","floor":110.,"ready":165.,"count":3,
		"line":"눈보라 속에서 눈빛이 번뜩인다. 얼어붙은 고기를 깨 먹고 몸을 키우자.","go":"무리는 등 뒤를 노린다. 하나를 잡아 던져 나머지를 흩어 놓자.","won":"늑대들이 꼬리를 내렸다. 눈보라가 잦아든다."},
	{"id":"smilodon","name":"스밀로돈","goal":"스밀로돈 쓰러뜨리기","kind":"smilodon","floor":160.,"ready":400.,"count":1,
		"line":"칼처럼 긴 송곳니. 뛰어올라 매달리는 녀석이다. 조금 더 커지자.","go":"웅크리면 Q로 막아라. 매달리면 Q로 털거나 E로 깔아뭉개자.","won":"긴 송곳니가 눈밭에 꽂혔다."},
	{"id":"rhino","name":"털코뿔소","goal":"털코뿔소 쓰러뜨리기","kind":"rhino","floor":380.,"ready":1150.,"count":1,
		"line":"하늘에 큰 새가 돈다. 돌이 떨어진다! 사냥꾼의 모닥불도 보인다. 덤불 덮인 땅은 함정이다.","go":"코뿔소는 달리기 시작하면 못 꺾는다. 바위 앞에 서 있다가 옆으로 피해 박게 하자!","won":"털코뿔소가 제 힘에 무너졌다."},
	{"id":"elasmotherium","name":"엘라스모테리움","goal":"엘라스모테리움 쓰러뜨리기","kind":"elasmotherium","floor":1050.,"ready":2600.,"count":1,
		"line":"이마에 사람 키만 한 뿔. 힘으로 겨루려면 몸집이 비슷해야 한다.","go":"발을 긁으면 곧 돌진한다. 코앞까지 왔을 때 R! 머리를 잡고 밀면서 좌클릭 연타!","won":"뿔을 꺾었다. 북소리가 들려온다."},
	{"id":"boss","name":"맘모스","goal":"맘모스 쓰러뜨리기","kind":"mammoth","floor":2400.,"ready":4300.,"count":1,
		"line":"주술사가 북을 울려 짐승들을 몰아온다. 북을 멈추게 하면 잠잠해진다.","go":"코 휘두르기는 뒤로, 돌진은 옆으로. 뒤로 돌아 등에 매달리자!","won":"빙하기의 왕이 무너졌다."},
]

const ICE_ANIMALS := [
	{"kind":"wolf","mass":65.,"at":Vector2(6.5,-7.5),"role":"wolf","title":"다이어울프","ignore":.2},
	{"kind":"wolf","mass":60.,"at":Vector2(7.6,-6.4),"role":"wolf","title":"다이어울프","ignore":.2},
	{"kind":"wolf","mass":74.,"at":Vector2(8.2,-8.0),"role":"wolf","title":"우두머리 늑대","ignore":.2},
	{"kind":"smilodon","mass":310.,"at":Vector2(-14.,-9.),"role":"smilodon","title":"스밀로돈","ignore":.5},
	{"kind":"rhino","mass":2400.,"at":Vector2(20.,8.),"role":"rhino","title":"털코뿔소","ignore":.28},
	{"kind":"elasmotherium","mass":4300.,"at":Vector2(-32.,14.),"role":"elasmotherium","title":"엘라스모테리움","ignore":.25},
	{"kind":"mammoth","mass":10000.,"at":Vector2(-10.,-48.),"role":"boss","title":"맘모스","ignore":.05},
	# Others on the steppe.
	{"kind":"wolf","mass":52.,"at":Vector2(-9.,10.),"role":"","title":"외톨이 늑대","ignore":.6},
	{"kind":"wolf","mass":62.,"at":Vector2(-24.,-22.),"role":"","title":"다이어울프","ignore":.2},
	{"kind":"wolf","mass":58.,"at":Vector2(-25.5,-21.),"role":"","title":"다이어울프","ignore":.2},
	{"kind":"bear","mass":560.,"at":Vector2(27.,-28.),"role":"","title":"동굴곰","ignore":.55},
	{"kind":"rhino","mass":1300.,"at":Vector2(4.,38.),"role":"","title":"어린 털코뿔소","ignore":.6},
	{"kind":"bear","mass":700.,"at":Vector2(-44.,-12.),"role":"","title":"동굴곰","ignore":.5},
	# People, around their fires.
	{"kind":"hunter","mass":76.,"at":Vector2(15.4,-13.4),"role":"","title":"사냥꾼","ignore":3.},
	{"kind":"hunter","mass":70.,"at":Vector2(18.4,-13.2),"role":"","title":"사냥꾼","ignore":3.},
	{"kind":"hunter","mass":78.,"at":Vector2(-28.,-32.),"role":"","title":"사냥꾼","ignore":3.},
	{"kind":"archer","mass":66.,"at":Vector2(-31.5,-31.6),"role":"","title":"불화살 사냥꾼","ignore":3.},
	{"kind":"archer","mass":68.,"at":Vector2(-27.6,-35.4),"role":"","title":"불화살 사냥꾼","ignore":3.},
	{"kind":"shaman","mass":62.,"at":Vector2(-29.,-34.6),"role":"","title":"주술사","ignore":3.},
]

const ICE_WORDS := {
	"title":"선사 시대",
	"bright":true,               # snow behind the words: give them a backing
	"intro":"긴 잠에 몸이 깎여 70 cm로 깨어난 거인이, 눈보라를 뚫고 4.5 m 맘모스를 무너뜨릴 때까지.",
	"tips":"\n엘라스모테리움이 발을 긁으면 돌진이 와요. 코앞에서 R로 머리를 잡고, 앞으로 밀며 좌클릭을 연타하면 넘어뜨려요. 몸집이 비슷해야 해요.\n새가 떨어뜨린 돌은 주워서 다시 던질 수 있어요. 불이 붙으면 E로 눈에 구르세요.",
	"end":"선사 시대를 끝냈다",
	"grown":"70 cm로 깨어난 몸이 %s가 되었다.",
	"kills":"쓰러뜨린 상대",
	"stay":"설원에 남기",
	"next":"다음 시대: 중세 시대",
	"next_line":"이집트 시대는 준비 중이에요. 먼저 중세로 갈 수 있어요.",
	"next_scene":"res://medieval.tscn",
	"short":{"wolf":"늑대","smilodon":"스밀로돈","rhino":"털코뿔소","elasmotherium":"엘라스모","boss":"맘모스"},
}
const STORMS := [1.,.42,.16,.06,.12,.36]     # by chapter
const FLOCK := [0,0,0,1,1,2]

var birds
var drum_told := false

func _init() -> void:
	era="iceage"
	chapters=ICE_CHAPTERS
	animals=ICE_ANIMALS
	words=ICE_WORDS
	lessons=[]
	ruler=[.55,5.2]
	rich=.62
	feast=.40
	fierce=1.2
	waits=[1.4,1.35,1.2,1.1,1.05,1.]
	save_path="user://iceage.save"

func make_world():
	return Tundra.new()

func make_beast(_kind:String):
	return IceBeast.new()

func make_rig(kind:String):
	return HunterRig.new() if kind in IceBeast.PEOPLE else MammalRig.new()

func make_mind(_kind:String):
	return IceBot.new()

func make_pilot(seed_:int):
	return IcePilot.new(self,seed_)

func stature(kind:String) -> float:
	return IceBeast.ICE[kind].stature

func start_weight() -> float:
	return WOKEN

func _ready() -> void:
	birds=Birds.new()
	birds.stage=self
	super._ready()
	add_child(birds)
	sound.bank["drum"]=sound.load_or_make("drum",func(t,n,l): return sin(TAU*(62.*t+5.*(1.-exp(-t*30.))))*exp(-t*6.5)+n*exp(-t*90.)*.3+l*exp(-t*20.)*.5,.7)
	sound.bank["howl"]=sound.load_or_make("howl",func(t,_n,l): return (sin(TAU*(330.*t+70.*(1.-exp(-t*4.))/4.+1.1*sin(TAU*4.6*t)))+.35*sin(TAU*(660.*t+35.*(1.-exp(-t*4.)))))*sin(PI*minf(t/1.7,1.))*.32+l*.05,1.7)

func _menu_view() -> void:
	world.storm=.35
	if hero!=null: world._weather(0.)
	camera.near=.03
	camera.fov=52.
	camera.look_at_from_position(Vector3(2.4,.85,4.2),Vector3(-1.2,1.5,-6.))

func _laid_out() -> void:
	birds.clear()
	drum_told=false
	_set_the_scene()
	world.storm=world.storm_goal
	for m in minds:
		if m.me.get_meta("role") in ["rhino","elasmotherium"]: m.calm=_index(m.me.get_meta("role"))>chapter

# Weather and birds of the current chapter.
func _set_the_scene() -> void:
	world.storm_goal=STORMS[mini(chapter,STORMS.size()-1)]
	birds.wanted=FLOCK[mini(chapter,FLOCK.size()-1)] if busy_chapter() else 1

func _open_chapter() -> void:
	super._open_chapter()
	_set_the_scene()

func _open_era(c:Dictionary) -> void:
	if c.get("skip",false): _awake()
	else: _scene("sleep")

func _awake() -> void:
	scene=""
	locked=false
	chapter=1
	_apply_growth()
	_save()
	_open_chapter()

func _physics_process(dt:float) -> void:
	super._physics_process(dt)
	if playing: birds.step(dt*rate)

# How hard an animal pushes back in a contest of strength.
func contest() -> float:
	return 1./(1.+.30*tries)

# --- drums ---------------------------------------------------------------------------------

# Nothing supernatural: the noise drives whatever lives nearby at the giant.
func drums(who) -> void:
	for k in 3: get_tree().create_timer(k*.8).timeout.connect(func(): if is_instance_valid(who) and who.state=="drum": sound.play("drum",who.position,1.,1.4))
	who.say("둥! 둥! 둥!","hit")
	if not drum_told:
		drum_told=true
		hud.line("주술사의 북소리에 짐승들이 이쪽으로 몰려온다. 북을 멈추게 하자!",5.)
	var near:=minds.filter(func(m): return not m.me.person() and not m.calm and m.me.alive() and m.me.at().distance_to(who.at())<34.)
	near.sort_custom(func(a,b): return a.me.at().distance_to(hero.at())<b.me.at().distance_to(hero.at()))
	for m in near.slice(0,3):
		m.driven=8.
		m.rest*=.5
		m.home=m.home.lerp(hero.at(),.5)

# --- things that happen --------------------------------------------------------------------------

func _happened(kind:String,who,at:Vector3,force:float) -> void:
	super._happened(kind,who,at,force)
	if kind=="step" and who.has_method("feet") and who.at().distance_to(hero.at())<16.*hero.h:
		var best:=Vector3.ZERO
		var low:=INF
		for f in who.feet():
			var p:Vector3=who.rig.point(f)
			var score:float=p.y-.3*(p-who.position).dot(who.dir3(who.facing))
			if score<low:
				low=score
				best=p
		world.footprint(best,who.facing,(.072 if who==hero else .05)*who.h)
	if kind=="throw" and who==hero: _lead_throw()

# A stone thrown toward a bird goes up to it.
func _lead_throw() -> void:
	for p in game.props:
		if p.thrower!=hero or p.resting or p.vel==Vector3.ZERO or p.has_meta("led"): continue
		var b=birds.in_the_way(hero.position,hero.aim_dir(),9.*hero.h+4.)
		if b==null: return
		var to:Vector3=b.node.position+b.vel*.3-p.position
		var time:=clampf(to.length()/(7.*hero.h*hero.tempo),.18,.8)
		p.vel=to/time+Vector3.UP*.5*30.*p.unit*time
		p.set_meta("led",true)
		return

func hint() -> String:
	if not hero.alive() or result!="": return ""
	if hero.state=="lock": return "앞으로 밀면서 좌클릭 연타!  머리를 비틀어 넘어뜨리기"
	if world.burn_left>0. and hero.state in ["move","brace"]: return "E  눈에 굴러 불 끄기!"
	if hero.state in ["move","brace"] and hero.climbers.is_empty():
		for b in rivals:
			if b.dazed: return "머리를 박고 멍해졌다!  지금 때리기   R 매달리기"
			if b.state in ["windup","charge"] and (b.planned=="charge" or b.state=="charge") and b.facing.dot((hero.at()-b.at()).normalized())>.7:
				if b.wrestles(hero): return "코앞에 왔을 때 R  머리 잡기!" if b.even_with(hero) else "아직 작아서 튕겨 나가요.  옆으로 피하기!"
				return "옆으로 피하기!  바위에 박게 하면 멍해져요"
			if b.state=="windup" and b.planned=="pounce": return "Q  막기!"
	return super.hint()

# --- the opening -----------------------------------------------------------------------------------------

func _build_meteor() -> void:
	pass

func _scene(name:String) -> void:
	scene=name
	scene_t=0.
	locked=true
	var h:float=hero.h
	match name:
		"sleep":
			world.storm=1.
			hero.facing=Vector2(.35,1).normalized()
			hero.look=hero.facing
			hero.lie_down(Vector2(1,.15).normalized(),99.)
			for m in minds: m.calm=true
			camera.eye=Vector3(1.1,1.5,3.4)
			camera.look=Vector3(.3,.1,0)
			camera.fov=44.
			sound.play("whoosh",hero.position,6.,1.)
			hud.line("거대한 것들의 시대가 끝나고, 거인은 오래 잠들었다.",3.6)
			hud.line("얼음이 몸을 깎아 냈다. 남은 키는 70 cm.",3.4)
		"rise":
			hero.down_left=.05
			for k in 5: world.dust(hero.position+Vector3(.15*k,.1,0),.35*h,Color("#f4f8fc"))
			world.chips(hero.position+Vector3(.3,.2,0),.05,Color("#cfe4ef"),18,Vector2.ZERO)
			sound.play("crumble",hero.position,.8,.7)
		"howl":
			var i:=0
			for b in beasts:
				if b.get_meta("role")!="wolf": continue
				b.position=Vector3(-3.4+1.15*i,0,-5.4-.6*(i%2))
				b.facing=Vector2(.15,1).normalized()
				b.enter("move")
				i+=1
			sound.play("howl",Vector3(-2,0,-6),1.,1.3)
			hud.line("…먹잇감을 보는 눈이다.",3.)

func skip_scene() -> void:
	hud.clear_lines()
	_wolves_home()
	if hero.state!="move": hero.enter("rise")
	for m in minds: _wake(m)
	_awake()

func _wake(m) -> void:
	var r:String=m.me.get_meta("role")
	m.calm=r in ["boss","rhino","elasmotherium"]

func _wolves_home() -> void:
	for b in beasts:
		if b.get_meta("role")!="wolf": continue
		for a in animals:
			if a.role=="wolf" and a.mass==b.prime: b.position=Vector3(a.at.x,0,a.at.y)
		b.enter("move")
		b.vel=Vector2.ZERO
		mind_of(b).home=b.at()
		mind_of(b).target=b.at()

func _play_scene(step:float,dt:float) -> void:
	scene_t+=step
	var at:Vector3=hero.position
	match scene:
		"sleep":
			_film(at+Vector3(.9,.75,2.3),at+Vector3(.25,.08,0),42.,dt,.8)
			if scene_t>5.4: _scene("rise")
		"rise":
			_film(at+Vector3(.8,.62,2.1),at+Vector3(.0,.38,0),42.,dt,1.6)
			world.storm_goal=.55
			if scene_t>3. and hero.state=="move": _scene("howl")
		"howl":
			hero.intent.aim=Vector3(-2.2,.5,-5.4)
			_film(at+Vector3(.75,.80,1.75),Vector3(-1.4,.45,-4.),50.,dt,2.6)
			for b in beasts:
				if b.get_meta("role")=="wolf":
					var m=mind_of(b)
					m.target=b.at()+Vector2(.3,1.)*.7
					m.pause=0. if scene_t>1.4 and scene_t<2.6 else 1.
			if scene_t>3.8:
				_wolves_home()
				for m in minds: _wake(m)
				_awake()
