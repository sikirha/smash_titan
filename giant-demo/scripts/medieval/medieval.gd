extends "res://scripts/jurassic/jurassic.gd"
# The Medieval era: worn down to the size of a man, the giant wakes among market
# stalls, steals fruit, throws guards about and grows to 50 m, tearing houses out of
# the ground on the way to the castle and the armoured giant behind it. The course of
# a run is that of the Jurassic script; the town, its people and its alarm are here.
#   godot --path giant-demo res://medieval.tscn

const Town := preload("res://scripts/medieval/town.gd")
const People := preload("res://scripts/medieval/people.gd")
const Soldier := preload("res://scripts/medieval/soldier.gd")
const SoldierBot := preload("res://scripts/medieval/soldier_bot.gd")
const SoldierRig := preload("res://scripts/medieval/soldier_rig.gd")
const RiderRig := preload("res://scripts/medieval/rider_rig.gd")
const ArmourGiant := preload("res://scripts/medieval/armour_giant.gd")
const ArmourBot := preload("res://scripts/medieval/armour_bot.gd")
const ArmourRig := preload("res://scripts/medieval/armour_rig.gd")
const TownMatch := preload("res://scripts/medieval/medieval_match.gd")
const TownPilot := preload("res://scripts/medieval/town_pilot.gd")

const WOKEN := 1375.            # 1.8 m on the size law
const LAST := 5590000.          # 50 m
const STAND := Vector2(0,-246)  # where the guardian has stood for centuries

# A building that has to come down, with the face a rival shows to the HUD.
class Landmark extends RefCounted:
	var thing:Dictionary
	var h := 10.
	var position := Vector3.ZERO
	func at() -> Vector2: return thing.at
	func alive() -> bool: return thing.fall<0.

const TOWN_CHAPTERS := [
	{"id":"wake","name":"시장","floor":1300.,"ready":0.},
	{"id":"guards","name":"경비병","goal":"경비병 쓰러뜨리기","kind":"guard","floor":1300.,"ready":2300.,"count":3,
		"line":"도둑이라고 소리친다. 경비병이 온다! 노점과 통을 부수고 먹어서 몸집을 키우자.","go":"이제 붙어 볼 만하다. R로 집어 들어 다른 녀석에게 던지자!","won":"경비병들이 창을 버리고 달아난다. 지붕이 조금 낮아 보인다."},
	{"id":"knights","name":"말 탄 기사","goal":"기사 쓰러뜨리기","kind":"knight","floor":2100.,"ready":5400.,"count":3,
		"line":"살아남은 병사가 기사단을 부르러 갔다. 기사들이 오기 전에 부수고 먹어서 커지자.","go":"성에서 기사들이 달려온다! 말이 달려들면 옆으로 피하고, 지나친 등 뒤를 노리자.","won":"기사단이 무너졌다. 이제 집도 뽑아 들 수 있다. 집 앞에서 R!"},
	{"id":"siege","name":"투석기","goal":"투석기 부수기","floor":8000.,"ready":32000.,"count":3,
		"line":"성 앞에 투석기가 늘어섰다. 붉은 원이 보이면 비켜라. 집을 뽑아 던져 버리자!","go":"투석기까지 달려가 밟아 버리자. 던진 집이 닿아도 부서진다.","won":"투석기가 장작이 되었다. 종이 울린다. 온 마을이 성으로 달아난다."},
	{"id":"castle","name":"성 함락","goal":"성탑과 성문 무너뜨리기","floor":52000.,"ready":190000.,"count":5,
		"line":"성벽 위에서 쇠뇌가 겨눈다. 남은 집을 쓸어 담고, 성탑만큼 커지자.","go":"성탑 넷과 성문. 어깨로 들이받고, 주먹으로 무너뜨리자!","won":"성이 무너졌다. 그런데… 성 뒤의 거대한 석상이 숨을 쉰다."},
	{"id":"boss","name":"성을 지키는 갑옷 거인","goal":"갑옷 거인 쓰러뜨리기","kind":"giant","floor":420000.,"ready":1450000.,"count":1,
		"line":"나와 같은 거인이다. 사람들이 씌운 갑옷 속에서 잠들어 있다. 아성과 남은 마을을 모두 삼키자.","go":"갑옷 거인이 깨어났다! 집을 던져 맞히거나 같은 곳을 거듭 때리면 갑옷이 떨어진다!","won":"갑옷이 땅에 쏟아졌다. 이제 이 땅에 나보다 큰 것은 없다."},
]

const TOWN_BEASTS := [
	{"kind":"guard","mass":640.,"at":Vector2(6.,-24.),"role":"guards","title":"창 경비병","ignore":0.},
	{"kind":"guard","mass":600.,"at":Vector2(-4.,-26.),"role":"guards","title":"창 경비병","ignore":0.},
	{"kind":"captain","mass":900.,"at":Vector2(1.,-28.),"role":"guards","title":"경비대장","ignore":0.},
	{"kind":"knight","mass":5000.,"at":Vector2(-4.,-97.),"role":"knights","title":"기사","ignore":0.},
	{"kind":"knight","mass":5200.,"at":Vector2(4.,-97.),"role":"knights","title":"기사","ignore":0.},
	{"kind":"knight","mass":5900.,"at":Vector2(0.,-103.),"role":"knights","title":"기사단장","ignore":0.},
	{"kind":"giant","mass":3700000.,"at":STAND,"role":"boss","title":"갑옷 거인","ignore":0.},
]

const TOWN_LESSONS := [
	{"id":"eat","line":"배가 고프다. 저 노점의 과일이면…","goal":"노점에 다가가 F로 과일 훔쳐 먹기","keys":["W","A","S","D","F"],"need":4},
	{"id":"grab","line":"들켰다! 사람들은 이제 겨우 나만 하다. 한 손으로 들리겠다.","goal":"사람에게 다가가 집어 들기","keys":["R"],"need":1},
	{"id":"throw","line":"던지면 맞은 사람도 함께 나뒹군다.","goal":"든 채로 누르고 있다가 떼어 던지기","keys":["우클릭 꾹"],"need":1},
]

const TOWN_WORDS := {
	"title":"중세 시대",
	"bright":true,
	"intro":"사람만 한 1.8 m로 깨어난 거인이 과일을 훔쳐 먹고, 집을 뽑아 던지고, 50 m가 되어 성을 무너뜨릴 때까지.",
	"tips":"\n사람 앞에서 R은 집어 들기, 몸이 커지면 집·나무·투석기 앞에서도 R로 뽑아 들어요. 좌클릭은 휘두르기, 우클릭을 누르고 있으면 돌려 던지기예요.\n종 옆의 별은 마을의 경계예요. 별이 늘면 궁수, 기사, 쇠뇌, 투석기가 차례로 나서요. 붉은 원은 돌이 떨어질 자리예요.",
	"end":"중세 시대를 끝냈다",
	"grown":"사람만 하던 몸이 %s가 되었다.",
	"kills":"쓰러뜨린 상대",
	"stay":"폐허에 남기",
	"next":"다음 시대: 현대",
	"next_line":"거인은 북쪽 바다까지 걸어가 눕는다. 이번에는 몸이 깎이지 않는다. 얼음이 통째로 가두었으니까.",
	"next_scene":"res://modern.tscn",
	"short":{"guards":"경비병","knights":"기사","siege":"투석기","castle":"성탑","boss":"갑옷 거인"},
}

var people = null
var landmarks_ := {}            # role -> [Landmark]
var bell_t := 0.
var told := {}
var stolen := 0
var thrown_far := 0
var last := LAST                # what the final meal makes of the giant

func _init() -> void:
	era="medieval"
	chapters=TOWN_CHAPTERS
	animals=TOWN_BEASTS
	lessons=TOWN_LESSONS
	words=TOWN_WORDS
	ruler=[1.5,56.]
	rich=.58
	feast=.34
	fierce=1.
	waits=[1.4,1.35,1.2,1.1,1.05,1.]
	save_path="user://medieval.save"
	edge=Town.TOWN_EDGE

func make_world():
	return Town.new()

func make_match():
	return TownMatch.new()

func make_beast(kind:String):
	return ArmourGiant.new() if kind=="giant" else Soldier.new()

func make_rig(kind:String):
	if kind=="giant": return ArmourRig.new()
	return RiderRig.new() if kind=="knight" else SoldierRig.new()

func make_mind(kind:String):
	return ArmourBot.new() if kind=="giant" else SoldierBot.new()

func make_pilot(seed_:int):
	return TownPilot.new(self,seed_)

func stature(kind:String) -> float:
	return 1. if kind=="giant" else Soldier.RANKS[kind].stature

func start_weight() -> float:
	return WOKEN

func landmarks() -> Dictionary:
	return {"siege":7.4,"castle":19.}

func make_people():
	return People.new()

func _ready() -> void:
	people=make_people()
	people.stage=self
	super._ready()

func _make_sounds() -> void:
	if sound.bank.has("bell"): return
	sound.bank["bell"]=sound.load_or_make("bell",func(t,n,_l): return (sin(TAU*196.*t)*.8+sin(TAU*233.*t)*.5*exp(-t*1.2)+sin(TAU*392.*t)*.45*exp(-t*2.)+sin(TAU*587.*t)*.3*exp(-t*3.4))*exp(-t*1.5)*.7+n*exp(-t*90.)*.2,2.4)
	sound.bank["scream"]=sound.load_or_make("scream",func(t,n,_l): return tanh((sin(TAU*(760.*t+160.*sin(PI*minf(t/.6,1.))+3.*sin(TAU*9.*t)/9.))+.5*sin(TAU*(1500.*t+300.*sin(PI*minf(t/.6,1.))))+n*.10)*1.3)*sin(PI*minf(t/.62,1.))*.28,.62)

func start(c:Dictionary) -> void:
	_make_sounds()
	if people.get_parent()==null:
		add_child(people)
		people.build()
		world.people=people
	super.start(c)

func _animal(a:Dictionary,index:int):
	var f=super._animal(a,index)
	if a.kind=="giant":
		f.facing=Vector2(0,1)
		f.look=f.facing
	return f

func _menu_view() -> void:
	camera.near=.05
	camera.fov=50.
	camera.look_at_from_position(Vector3(5.5,2.6,17.),Vector3(-1.5,6.,-40.))

func _laid_out() -> void:
	told.clear()
	stolen=0
	thrown_far=0
	bell_t=0.
	landmarks_={"siege":[],"castle":[]}
	for t in world.engines: if t.has("siege"): landmarks_.siege.append(_mark(t))
	for t in world.towers: landmarks_.castle.append(_mark(t))
	if chapter>3: for m in landmarks_.siege: world.uproot(m.thing)
	if chapter>4:
		for m in landmarks_.castle: world.uproot(m.thing)
	people.restart()
	people.visible=true
	world.light_the_day(float(chapter),true)
	for m in minds:
		var r:String=m.me.get_meta("role")
		m.calm=_index(r)>chapter or chapter==0 or r=="boss"

func _mark(t:Dictionary) -> Landmark:
	var m:=Landmark.new()
	m.thing=t
	m.h=t.h if t.h<20. else 19.
	m.position=Vector3(t.at.x,0,t.at.y)
	return m

func targets() -> Array:
	if busy_chapter() and landmarks_.has(chapters[chapter].id): return landmarks_[chapters[chapter].id].filter(func(m): return m.alive())
	return super.targets()

func castle_broken() -> bool:
	return landmarks_.has("castle") and landmarks_.castle.any(func(m): return m.thing.has("gate") and not m.alive())

func _open_era(c:Dictionary) -> void:
	if c.get("skip",false): _begin_lessons()
	else: _scene("asleep")

func _begin_lessons() -> void:
	scene=""
	locked=false
	for m in minds: m.calm=true
	hud.title_card("중세 시대","시장")
	_next_lesson(0)

func _next_lesson(i:int) -> void:
	super._next_lesson(i)
	if i>=lessons.size(): people.misdeed(hero.at(),3.)

# Fruit for the first lesson lies on the stalls already.
func _treat(_kind:String,_size:float,_ahead:float,_turn:float) -> void:
	pass

func _open_chapter() -> void:
	super._open_chapter()
	for m in minds:
		var r:String=m.me.get_meta("role")
		if _index(r)==chapter and r!="boss":
			m.calm=false
	if busy_chapter() and chapters[chapter].id=="castle" and not people.evacuating:
		people.evacuate()
		evacuation()

func _chapter_won() -> void:
	super._chapter_won()
	camera.kick(.6)

# Guards of the present chapter know where the giant is; the knights ride out once it
# has grown into a match for them.
func hunted(who) -> bool:
	if lesson>=0 or scene!="" or _index(who.get_meta("role"))!=chapter: return false
	return ready_told if who.kind=="knight" else who.at().distance_to(hero.at())<60.

func _physics_process(dt:float) -> void:
	super._physics_process(dt)
	if not playing: return
	var step:=dt*rate
	# The last meal: what the guardian was goes into the giant that beat it.
	if result=="won" and not free_roam and hero.alive() and hero.prime<last: take_in((last*1.03-hero.prime)*minf(1.,step*.9))
	people.step(step)
	world.light_the_day(float(mini(chapter,chapters.size()-1)))
	_bells(step)

func _revive() -> void:
	super._revive()
	people.stand_down()

# --- the alarm ------------------------------------------------------------------------------

func least_alarm() -> int:
	if lesson>=0 or scene!="" or not busy_chapter(): return 0
	return [0,1,2,3,4,4][chapter]

func alarm(level:int) -> void:
	if told.has(level) or lesson>=0: return
	told[level]=true
	match level:
		2: hud.line("궁수들이 활을 든다.",3.)
		3:
			bell_t=9.
			hud.line("교회 종이 울린다. 마을 전체가 나를 안다.",3.5)
		4: hud.line("쇠뇌가 이쪽을 겨눈다. 굵은 화살은 Q로 막자.",3.5)
		5: hud.line("왕국이 가진 모든 무기가 나를 향한다!",3.5)

func evacuation() -> void:
	bell_t=16.
	hud.line("종소리! 사람들이 모두 성으로 달아난다.",4.)

func _bells(dt:float) -> void:
	if bell_t<=0.: return
	var before:=bell_t
	bell_t-=dt
	for t in world.things:
		if not t.has("bell"): continue
		if t.fall<0. and floorf(before/1.5)!=floorf(bell_t/1.5): sound.play("bell",Vector3(t.at.x,21.,t.at.y),1.,3.)
		return

func may_shoot(t:Dictionary) -> bool:
	if lesson>=0 or scene!="" or not hero.alive(): return false
	var inside:bool=t.at.distance_to(world.keep_at)<60.
	if t.kind=="trebuchet": return chapter>=3 and (not inside or chapter>=4 and people.stars>=5)
	return people.stars>=4 and (not inside or chapter>=4)

func status_text() -> String:
	if scene!="" or lesson>=0: return ""
	var stars:=""
	for i in 5: stars+="★" if i<people.stars else "☆"
	return "경계 %s    마을 파괴 %d%%    사람 %d명" % [stars,roundi(world.ruin()*100.),people.alive_count()]

# --- eating and wrecking --------------------------------------------------------------------------

func _draw_in(dt:float) -> void:
	super._draw_in(dt)
	for p in game.props:
		if p.has_meta("good") and not p.gone and (p.pulled>0. or p.held_by!=null): taken(p)

# Off a stall with F, or carried away: either is theft.
func taken(p) -> void:
	if not p.has_meta("good"): return
	p.remove_meta("good")
	stolen+=1
	_stole(p)

func _stole(p) -> void:
	if chapter==0 and stolen<3: return
	if stolen==3 or stolen%6==0: _cry("도둑이야!",p.position)
	people.misdeed(hero.at(),1.)

func _cry(text:String,at:Vector3) -> void:
	hero.say(text,"bad")
	sound.play("scream",at,.8,.8)

# A building went down by the giant's doing.
func razed(t:Dictionary) -> void:
	var weight:=1.5 if t.tough<2.5 else (8. if t.tough<9. else 16.)
	if t.has("tree"): weight=.4
	people.misdeed(t.at,weight)
	if t.has("home") and t.at.distance_to(hero.at())<40.*hero.h: camera.kick(clampf(t.tough/hero.h*.8,.1,.8))
	if t.has("gate"):
		people.break_out()
		hud.line("성문이 열렸다! 숨어 있던 사람들이 쏟아져 나온다.",3.5)
	if t.has("bell"): bell_t=0.
	if t.has("keep"): hud.line("아성이 무너졌다!",3.)

func plate_off(part:String) -> void:
	slow=maxf(slow,.5)
	camera.kick(.7)
	if not told.has(part):
		told[part]=true
		hud.line(ArmourGiant.NAMES[part]+"이 떨어져 나갔다. 맨살이 드러났다!",2.6)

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
	# What stands around counts as food as well.
	for t in world.near(hero.at(),5.*h):
		if t.fall<0. and t.tough>.22*h and t.tough<1.1*h and not t.has("tree"): n+=1
	for k in maxi(0,(6 if h<6. else 4)-n):
		var at:Vector2=hero.at()+Vector2.from_angle(world.rng.randf()*TAU)*world.rng.randf_range(4.5,9.)*h
		if at.length()>edge-6. or not world.free_spot(at,minf(2.,.25*h)): continue
		world._morsel_for(at,h*world.rng.randf_range(.75,1.1),hero.prime)
	for p in game.props:
		if p.bit and p.age>25. or p.has_meta("late") and p.age>30. and p.position.distance_to(hero.position)>22.*h+40.:
			p.gone=true
			p.hide()

func _home_of_size(height:float) -> Vector2:
	match mini(chapter,5):
		0,1,2: return Vector2(0,10.+height)
		3: return Vector2(0,40)
		4: return Vector2(0,-60)
	return Vector2(0,-60.-height)

func root_name(t:Dictionary) -> String:
	return "나무" if t.has("tree") else ("투석기" if t.kind=="trebuchet" else ("집" if t.has("home") else "통째로"))

func _show_reach() -> void:
	super._show_reach()
	if reach_part!="" or not hero.free_to_act() or scene!="": return
	var what:Dictionary=game.grab_choice(hero)
	if what.is_empty() or what.who is Node and what.who.has_method("guards"): return
	if what.has("root"):
		var t:Dictionary=what.who
		reach_part="R  %s 뽑아 들기" % root_name(t)
		reach_mark.show()
		reach_mark.position=Vector3(t.at.x,minf(t.h,1.2*hero.h),t.at.y)
		reach_mark.scale=Vector3.ONE*.055*hero.h*(1.+.15*sin(stats.time*9.))
		reach_mark.material_override.albedo_color=Color(.35,1.,.85,.85)
	elif what.kind=="take" and "who" in what.who: reach_part="R 사람 집어 들기   F 먹기"

func hint() -> String:
	if not hero.alive() or result!="": return ""
	if hero.state in ["move","brace"] and lesson<0:
		for m in game.stomp_marks:
			if Vector2(m.at.x,m.at.z).distance_to(hero.at())<m.r+.2*hero.h: return "돌이 떨어진다!  붉은 원 밖으로"
		for b in rivals:
			if b.state in ["windup","charge"] and (b.planned=="charge" if "planned" in b else false) and b.facing.dot((hero.at()-b.at()).normalized())>.7: return "창이 온다!  옆으로 피하거나 Q로 막기"
			if "plate" in b and b.covered()>0 and b.alive() and b.on_feet() and hero.climbers.is_empty() and reach_part=="": return "집을 뽑아 던지거나 같은 곳을 거듭 때려 갑옷 벗기기"
	if hero.state=="hold" and hero.carry!=null and "wide" in hero.carry: return "좌클릭 휘둘러 치기   R 던지기   우클릭 누르면 돌려 던지기   C 내려놓기"
	return super.hint().replace("이빨에","창과 방패에").replace("물고 난 틈에","찌르고 난 틈에")

func _happened(kind:String,who,at:Vector3,force:float) -> void:
	if kind=="throw_burst":
		camera.kick(.55)
		return
	super._happened(kind,who,at,force)
	if kind=="step" and who.h>4. and at.distance_to(hero.position)<30.*hero.h: world.dust(who.position+Vector3(0,.02*who.h,0),.07*who.h,Color("#bba985"))

# --- the opening, and the statue that breathes -------------------------------------------------------

func _build_meteor() -> void:
	pass

func _scene(name:String) -> void:
	scene=name
	scene_t=0.
	locked=true
	match name:
		"asleep":
			hero.position=Vector3(1.0,0,7.6)
			hero.facing=Vector2(.1,1).normalized()
			hero.look=hero.facing
			hero.lie_down(Vector2(-1,.25).normalized(),99.)
			for m in minds: m.calm=true
			camera.eye=Vector3(30.,44.,64.)
			camera.look=Vector3(0,16.,-90.)
			camera.fov=46.
			hud.line("또 한 번 긴 잠. 숲은 밭이 되고, 밭 옆에는 마을이 섰다.",3.8)
		"market":
			hud.line("깎이고 깎여, 이제 사람만 하다. 1.8 m.",3.4)
		"up":
			hero.down_left=.05
			world.dust(hero.position+Vector3.UP*.2,.6,Color("#d9c48e"))
			world.chips(hero.position+Vector3.UP*.3,.06,Color("#d9b451"),14,Vector2.ZERO)
		"awake":
			var boss=role("boss")
			camera.kick(.8)
			sound.play("boom",boss.position,3.,3.)
			for k in 7: world.dust(boss.position+Vector3(sin(k*.9)*.3,.12*k,cos(k*.9)*.3)*boss.h*.9,.16*boss.h,Color("#b9ae98"))

func skip_scene() -> void:
	hud.clear_lines()
	if scene=="awake":
		_boss_up()
		return
	if hero.state!="move": hero.enter("rise")
	hero.position=Vector3(1.,0,7.6)
	_begin_lessons()

func _boss_up() -> void:
	scene=""
	locked=false
	camera.started=false
	var boss=role("boss")
	if boss!=null: mind_of(boss).calm=false

func _chapter_step(dt:float) -> void:
	var before:=ready_told
	super._chapter_step(dt)
	if ready_told and not before and busy_chapter() and chapters[chapter].id=="boss" and role("boss")!=null:
		mind_of(role("boss")).calm=true
		_scene("awake")

func _play_scene(step:float,dt:float) -> void:
	scene_t+=step
	var at:Vector3=hero.position
	match scene:
		"asleep":
			var k:=smoothstep(0.,1.,scene_t/6.)
			_film(Vector3(30.,44.,64.).lerp(Vector3(9.,9.,26.),k),Vector3(0,16.,-90.).lerp(Vector3(0,1.5,0.),k),46.,dt,2.2)
			if scene_t>5.6: _scene("market")
		"market":
			_film(at+Vector3(-.2,2.7-.1*scene_t,2.9),at+Vector3(-.35,.2,0),44.,dt,1.7)
			if scene_t>3.: _scene("up")
		"up":
			_film(at+Vector3(1.6,1.5,4.4),at+Vector3(-.3,1.2,-3.),48.,dt,1.8)
			if scene_t>2.6 and hero.state=="move": _begin_lessons()
		"awake":
			var boss=role("boss")
			if boss==null: return _boss_up()
			var to:Vector2=(hero.at()-boss.at()).normalized()
			boss.facing=boss.facing.rotated(clampf(boss.facing.angle_to(to),-step*.8,step*.8))
			boss.look=boss.facing
			var side:Vector3=boss.dir3(to.orthogonal())
			_film(boss.position+boss.dir3(to)*1.5*boss.h+side*.6*boss.h+Vector3.UP*.30*boss.h,boss.position+Vector3.UP*.66*boss.h,50.,dt,1.9)
			if scene_t>2.4 and scene_t-step<=2.4:
				sound.play("roar",boss.head_point(),6.,4.)
				camera.kick(1.)
			if scene_t>4.6: _boss_up()
