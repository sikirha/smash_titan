extends "res://scripts/brawl/dojo.gd"
# The Jurassic era as one continuous run on the new controls: crash, beaten up by
# a rat, eat and grow, get even, then bigger and bigger dinosaurs up to the
# Brachiosaurus. Fighting comes from scripts/brawl, animals and forest from here.
# Later eras extend this script (scripts/iceage): they fill in the variables under
# "what makes an era" and override the hooks, the course of a run stays the same.
#   godot --path giant-demo res://jurassic.tscn

const Beast := preload("res://scripts/jurassic/beast.gd")
const Colossal := preload("res://scripts/jurassic/colossal.gd")
const BeastBot := preload("res://scripts/jurassic/beast_bot.gd")
const DinoRig := preload("res://scripts/jurassic/dino_rig.gd")
const SauropodRig := preload("res://scripts/jurassic/sauropod_rig.gd")
const Forest := preload("res://scripts/jurassic/forest.gd")
const StageHud := preload("res://scripts/jurassic/stage_hud.gd")
const Moves := preload("res://scripts/brawl/brawl_moves.gd")
const Growth := preload("res://scripts/growth.gd")
const Pilot := preload("res://scripts/jurassic/pilot.gd")

const LAW := [.1,1.,.4]         # drawn height = 0.1 m x kg^0.4, for every body
const START := 1.               # kilograms at the crash
const BEATEN := .40             # what the rat leaves
const SAVE := "user://jurassic.save"
const MATERIAL_RATE := 32.      # growth material for doubling-sized meals

# ready: weight at which the fight is fair. floor: weight kept after a defeat.
const CHAPTERS := [
	{"id":"wake","name":"추락","floor":.38,"ready":0.},
	{"id":"rat","name":"쥐에게 복수","goal":"쥐 쓰러뜨리기","kind":"repenomamus","floor":.38,"ready":3.1,"count":1,
		"line":"아까 그 녀석보다 커져야 한다. 열매를 먹고, 버섯과 돌을 부수자.","go":"이제 비슷한 크기다. 정면은 이빨이다. 옆으로 돌아 꼬리를 잡자!","won":"쥐는 이제 내 상대가 아니다."},
	{"id":"compy","name":"콤프소그나투스 무리","goal":"콤프 무리 사냥","kind":"compsognathus","floor":3.4,"ready":9.5,"count":3,
		"line":"풀숲에서 세 마리가 몰려다닌다. 하나씩 떼어 놓아야 한다.","go":"무리 사냥을 시작하자. 하나를 집어 던지면 나머지도 맞는다.","won":"무리가 흩어졌다."},
	{"id":"raptor","name":"랩터 한 쌍","goal":"랩터 한 쌍 쓰러뜨리기","kind":"raptor","floor":13.,"ready":72.,"count":2,
		"line":"저 둘은 뛰어올라 덮친다. 나무만큼 커진 다음에 만나자.","go":"한 마리가 앞에서 약 올리면 다른 하나는 뒤에 있다. 돌아서서 Q로 막자.","won":"이제 숲이 허리 아래로 보인다."},
	{"id":"dilophosaurus","name":"딜로포사우루스","goal":"볏공룡 쓰러뜨리기","kind":"dilophosaurus","floor":90.,"ready":520.,"count":1,
		"line":"볏 달린 사냥꾼은 멀리서 독침을 뱉는다. 소철과 통나무를 부수며 커지자.","go":"독침은 옆으로 피하고, 꼬리를 잡아 Q로 버티며 당기자.","won":"볏공룡이 쓰러졌다."},
	{"id":"rex","name":"티라노사우루스","goal":"티라노 쓰러뜨리기","kind":"rex","floor":640.,"ready":4600.,"count":1,
		"line":"땅이 울린다. 이 숲의 왕이다. 둥지와 큰 바위까지 먹어 치우자.","go":"달려들면 큰 나무나 바위 앞에서 비켜라. 머리를 박으면 그때가 기회다.","won":"숲의 왕이 바뀌었다."},
	{"id":"boss","name":"브라키오사우루스","goal":"브라키오에 매달려 무너뜨리기","kind":"brachiosaurus","floor":5200.,"ready":6200.,"count":1,
		"line":"처음 눈떴을 때 나를 넘어간 그 발. 이제 올려다볼 만하다.","go":"빛나는 앞다리를 가리키고 R. 때리거나, 걸을 때 Q로 버티면 꺾인다.","won":"가장 큰 것이 무너졌다."},
]

# Who lives where, in metres from the crater. role: the chapter it answers for.
const ANIMALS := [
	{"kind":"repenomamus","mass":3.5,"at":Vector2(1.1,-2.0),"role":"rat","title":"레페노마무스","ignore":.55},
	{"kind":"compsognathus","mass":15.,"at":Vector2(-3.4,-3.5),"role":"compy","title":"콤프소그나투스","ignore":.35},
	{"kind":"compsognathus","mass":14.,"at":Vector2(-3.9,-3.1),"role":"compy","title":"콤프소그나투스","ignore":.35},
	{"kind":"compsognathus","mass":17.,"at":Vector2(-3.7,-4.0),"role":"compy","title":"큰 콤프소그나투스","ignore":.35},
	{"kind":"raptor","mass":130.,"at":Vector2(7.4,-6.6),"role":"raptor","title":"랩터","ignore":.30},
	{"kind":"raptor","mass":110.,"at":Vector2(8.6,-5.9),"role":"raptor","title":"어린 랩터","ignore":.30},
	{"kind":"dilophosaurus","mass":870.,"at":Vector2(-16.,-14.),"role":"dilophosaurus","title":"딜로포사우루스","ignore":.28},
	{"kind":"rex","mass":8000.,"at":Vector2(29.,-34.),"role":"rex","title":"티라노사우루스","ignore":.24},
	{"kind":"brachiosaurus","mass":60000.,"at":Vector2(-46.,-56.),"role":"boss","title":"브라키오사우루스","ignore":.05},
	# Others that just live here and are worth eating.
	{"kind":"repenomamus","mass":2.2,"at":Vector2(-1.9,1.5),"role":"","title":"어린 레페노마무스","ignore":.8},
	{"kind":"compsognathus","mass":8.,"at":Vector2(3.4,2.6),"role":"","title":"어린 콤프소그나투스","ignore":.6},
	{"kind":"compsognathus","mass":20.,"at":Vector2(-6.4,3.0),"role":"","title":"콤프소그나투스","ignore":.5},
	{"kind":"raptor","mass":55.,"at":Vector2(-7.4,-8.6),"role":"","title":"어린 랩터","ignore":.45},
	{"kind":"dilophosaurus","mass":280.,"at":Vector2(15.,4.),"role":"","title":"어린 딜로포사우루스","ignore":.5},
	{"kind":"rex","mass":2100.,"at":Vector2(-30.,6.),"role":"","title":"어린 티라노사우루스","ignore":.5},
]

const LESSONS := [
	{"id":"move","line":"몸이 부서졌다. 손바닥만 해졌다. 일단 걸어 보자.","goal":"WASD로 걷기","keys":["W","A","S","D"],"need":1},
	{"id":"eat","line":"저 열매, 먹으면 몸이 돌아올 것 같다.","goal":"작은 열매 위로 지나가 먹기","keys":["W","A","S","D"],"need":3},
	{"id":"hit","line":"나보다 큰 건 쪼개면 된다.","goal":"나만 한 열매에 다가가 때려 쪼개기","keys":["좌클릭"],"need":1},
	{"id":"kick","line":"발도 쓸 수 있다.","goal":"발차기","keys":["우클릭"],"need":1},
	{"id":"grab","line":"손에 쥘 수도 있다.","goal":"돌에 다가가 집기","keys":["R"],"need":1},
	{"id":"throw","line":"무거운 건 돌려서 던진다.","goal":"든 채로 누르고 있다가 떼어 돌려 던지기","keys":["우클릭 꾹"],"need":1},
	{"id":"dive","line":"몸을 날려 덮칠 수도 있다.","goal":"겨눈 쪽으로 덮치기 (꾹 누르면 높이)","keys":["E"],"need":1},
	{"id":"brace","line":"아까는 버티지 못해서 날아갔다. 발에 힘을 주자.","goal":"제자리에서 잠깐 막기","keys":["Q 꾹"],"need":1},
	{"id":"slam","line":"힘을 모아 땅을 친다.","goal":"땅 내려찍기","keys":["1"],"need":1},
]

const WORDS := {
	"title":"쥬라기 시대",
	"intro":"10 cm로 떨어진 거인이 먹고 부수며 자라, 12 m 공룡을 무너뜨릴 때까지.",
	"tips":"",
	"end":"쥬라기 시대를 끝냈다",
	"grown":"10 cm로 떨어진 몸이 %s가 되었다.",
	"kills":"쓰러뜨린 공룡",
	"stay":"숲에 남기",
	"next":"다음 시대: 선사 시대",
	"next_line":"긴 잠이 몸을 다시 깎아 낸다. 연 노드는 남는다.",
	"next_scene":"res://iceage.tscn",
	"short":{"rat":"쥐","compy":"콤프","raptor":"랩터","dilophosaurus":"볏공룡","rex":"티라노","boss":"브라키오"},
}
# Eras that can be played, in the order of the story.
const ERAS := [
	{"id":"jurassic","name":"쥬라기 시대","scene":"res://jurassic.tscn"},
	{"id":"iceage","name":"선사 시대","scene":"res://iceage.tscn"},
	{"id":"egypt","name":"이집트 시대","scene":"res://egypt.tscn"},
	{"id":"medieval","name":"중세 시대","scene":"res://medieval.tscn"},
	{"id":"modern","name":"현대 시대","scene":"res://modern.tscn"},
]

# --- what makes an era
var era := "jurassic"
var chapters:Array=CHAPTERS
var animals:Array=ANIMALS
var lessons:Array=LESSONS
var words:Dictionary=WORDS
var ruler := [.07,14.]          # shortest and tallest on the ruler, in metres
var waits := [1.4,1.4,1.25,1.15,1.1,1.05,1.]   # how much longer animals rest between attacks, by chapter

var chapter := 0
var scene := ""                 # running cutscene step, "" while playing
var scene_t := 0.
var lesson := -1
var did := 0
var walked := 0.
var beasts := []
var minds := []                 # one BeastBot per beast
var growth := Growth.new()
var locked := false
var hero_hp := 100.
var calm_time := 0.
var gained := 0.
var gain_shown := 0.
var last_slow := -9.
var ready_told := false
var food_timer := 0.
var meteor:Node3D
var trail:CPUParticles3D
var reach_mark:MeshInstance3D
var reach_part := ""
var pilot = null
var save_path := SAVE
var kills := 0
var eaten := 0
var defeats := 0
var rich := 1.                  # how much of a meal turns into growth in this era
var feast := .55                # a beaten animal feeds at most this share of the giant
var fierce := 1.                # how hard this era hits the giant
var tries := 0                  # defeats in this chapter: each one makes the next try a little easier
var brace_t := 0.
var free_roam := false
var far_tick := 0
var feuds := false              # animals hunt one another as well
var quiet := 0.                 # seconds without anything going on
var hunts := 0                  # chases seen so far
var weak_marks := []
var edge := Forest.EDGE         # how far from the middle the world goes

func _ready() -> void:
	world=make_world()
	world.stage=self
	add_child(world)
	game=make_match()
	game.full=true
	add_child(game)
	game.world=world
	world.arena=game
	world.build()
	camera=Cam.new()
	add_child(camera)
	camera.current=true
	sound=Sound.new()
	add_child(sound)
	growth.load_saved()
	hud=StageHud.new()
	hud.stage=self
	hud.growth=growth
	add_child(hud)
	hud.camera=camera
	hud.start_requested.connect(start)
	hud.resume_requested.connect(resume)
	hud.leave_requested.connect(func(): get_tree().change_scene_to_file("res://arena.tscn"))
	hud.node_bought.connect(_buy)
	game.happened.connect(_happened)
	game.worded.connect(hud.say)
	for i in 4:
		var m:=MeshInstance3D.new()
		var disc:=CylinderMesh.new()
		disc.top_radius=1.
		disc.bottom_radius=1.
		disc.height=.01
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color=Color(1.,.25,.12,.4)
		m.mesh=disc
		m.material_override=mat
		m.hide()
		add_child(m)
		marks.append(m)
	reach_mark=MeshInstance3D.new()
	var dot:=SphereMesh.new()
	dot.radial_segments=16
	dot.rings=8
	reach_mark.mesh=dot
	var lit:=StandardMaterial3D.new()
	lit.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	lit.no_depth_test=true
	reach_mark.material_override=lit
	reach_mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reach_mark.hide()
	add_child(reach_mark)
	_build_meteor()
	start({"fresh":true})
	playing=false
	# Behind the menu: the view the giant will wake up to.
	hero.rig.show()
	_menu_view()
	hud.open(words.title,false)

# --- what another era answers its own way ----------------------------------------------

func make_world():
	return Forest.new()

func make_match():
	return Match.new()

func make_beast(kind:String):
	return Colossal.new() if kind=="brachiosaurus" else Beast.new()

func make_rig(kind:String):
	return SauropodRig.new() if kind=="brachiosaurus" else DinoRig.new()

func make_mind(_kind:String):
	return BeastBot.new()

func make_pilot(seed_:int):
	return Pilot.new(self,seed_)

func _menu_view() -> void:
	camera.near=.02
	camera.fov=58.
	camera.look_at_from_position(Vector3(.9,.24,2.3),Vector3(-.6,.62,-3.))

func start_weight() -> float:
	return START

func _open_era(c:Dictionary) -> void:
	if c.get("skip",false): _begin_lessons()
	else: _scene("fall")

# Goals on the ruler that are not animals: role -> height in metres.
func landmarks() -> Dictionary:
	return {}

# One more line under the goal, or nothing.
func status_text() -> String:
	return ""

# Called with a new run laid out, before the first tick.
func _laid_out() -> void:
	pass

# --- setting up a run -----------------------------------------------------------------

func saved() -> Dictionary:
	if save_path=="" or not FileAccess.file_exists(save_path): return {}
	var data=JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary: return {}
	return data if int(data.get("chapter",0))>0 else {}

func _save() -> void:
	if save_path=="": return
	var file:=FileAccess.open(save_path,FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify({"chapter":chapter,"mass":hero.prime,"time":stats.time,"kills":kills,"eaten":eaten,"defeats":defeats}))
	growth.save()

func start(c:Dictionary) -> void:
	clear()
	feuds=era=="jurassic"
	quiet=0.
	hunts=0
	minds.clear()
	beasts.clear()
	choice=c
	world.restore()
	result=""
	over=0.
	slow=0.
	rate=1.
	free_roam=false
	var old:Dictionary={} if c.get("fresh",false) else saved()
	stats={"time":float(old.get("time",0.))}
	kills=int(old.get("kills",0))
	eaten=int(old.get("eaten",0))
	defeats=int(old.get("defeats",0))
	chapter=int(c.get("chapter",old.get("chapter",0)))
	var weight:float=float(c.get("mass",old.get("mass",start_weight())))
	_hero(weight,Vector2.ZERO)
	world.lay_food()
	for i in animals.size():
		var a:Dictionary=animals[i]
		if a.role!="" and _index(a.role)<chapter: continue
		_animal(a,i)
	_link_packs()
	hud.hero=hero
	hud.rivals=rivals
	hud.banner=""
	hud.clear_lines()
	tries=0
	_apply_growth()
	camera.hero=hero
	camera.started=false
	lesson=-1
	ready_told=false
	hero_hp=hero.hp
	locked=false
	scene=""
	_laid_out()
	if chapter==0: _open_era(c)
	else:
		var spot:Vector2=_home_of_size(hero.h)
		hero.position=Vector3(spot.x,0,spot.y)
		_open_chapter()
	if auto_play: pilot=make_pilot(int(c.get("seed",5)))
	camera.follow(0.)
	hud.close()
	playing=true

func _hero(weight:float,at:Vector2) -> void:
	var f:=Brawler.new()
	add_child(f)
	f.law=LAW
	f.own_scale=true
	f.taker=take_in
	f.setup(weight,reference(.1*pow(weight,.4)))
	f.title="나"
	f.team=0
	f.keen=true
	f.position=Vector3(at.x,0,at.y)
	f.facing=Vector2(0,-1)
	f.look=f.facing
	f.intent.aim=f.position+Vector3(0,0,-1.)
	var rig:=Rig.new()
	add_child(rig)
	var l:Dictionary=LOOKS.hero
	rig.setup(l.tint,l.glow,l.hair,l.color)
	f.rig=rig
	game.add_fighter(f)
	rig.sync(f,0.)
	var ring:=Ring.new()
	add_child(ring)
	ring.tint(l.tint)
	rings.append([ring,f])
	hero=f
	_apply_growth()

func _animal(a:Dictionary,index:int):
	var f=make_beast(a.kind)
	add_child(f)
	f.law=LAW
	f.set_kind(a.kind)
	f.setup(a.mass,hero.ref_height)
	f.title=a.title
	f.team=1 if not feuds else 1+Beast.KINDS.keys().find(a.kind)
	if feuds and a.role!="" and "kept" in f: f.kept=.35
	f.set_meta("role",a.role)
	f.position=Vector3(a.at.x,0,a.at.y)
	f.facing=Vector2.from_angle(index*1.7)
	f.look=f.facing
	var rig=make_rig(a.kind)
	add_child(rig)
	rig.setup(a.kind)
	f.rig=rig
	game.add_fighter(f)
	rig.sync(f,0.)
	var ring:=Ring.new()
	add_child(ring)
	ring.tint(Color("#ffb59a"))
	rings.append([ring,f])
	var mind=make_mind(a.kind)
	mind.setup(f,hero,self,index*31+7)
	mind.ignore=a.ignore
	mind.calm=a.role=="boss" and chapter<chapters.size()-1
	if a.role=="boss":
		mind.roam=1.
		mind.see=4.
		mind.leash=5.
	beasts.append(f)
	minds.append(mind)
	return f

func _link_packs() -> void:
	for m in minds:
		var role:String=m.me.get_meta("role")
		m.pack=minds.filter(func(o): return role!="" and o.me.get_meta("role")==role)

# The body whose steps count as normal speed grows a little slower than the hero.
func reference(height:float) -> float:
	return .1*pow(height/.1,.85)

func _index(role:String) -> int:
	for i in chapters.size():
		if chapters[i].id==role: return i
	return 99

func _home_of_size(height:float) -> Vector2:
	var goal:=targets()
	var away:Vector2=goal[0].at().normalized() if not goal.is_empty() else Vector2(0,1)
	return away.rotated(1.)*maxf(1.2,Forest.SPREAD*.8*height)

func targets() -> Array:
	return beasts.filter(func(b): return b.alive() and _index(b.get_meta("role"))==chapter)

# Drawn height of a kind against the shared size law.
func stature(kind:String) -> float:
	return Beast.KINDS[kind].stature

func patience() -> float:
	return waits[clampi(chapter,0,waits.size()-1)]

func busy_chapter() -> bool:
	return chapter<chapters.size()

# --- one tick -----------------------------------------------------------------------------

func _physics_process(dt:float) -> void:
	if not playing: return
	slow=maxf(0.,slow-dt)
	rate=lerpf(rate,.35 if slow>0. else 1.,1.-exp(-14.*dt))
	var step:=dt*rate
	if pilot!=null: pilot.step(step)
	else: pad.poll(hero.intent,camera,hero,get_viewport().get_mouse_position())
	if locked: hero.intent.clear()
	_keep_reference()
	for b in beasts: b.prey_speed=hero.top_speed()
	for m in minds: m.step(step)
	_far_away()
	game.step(step)
	world.step(step)
	world.watch(hero)
	stats.time+=step
	_wear()
	_draw_in(step)
	_harvest(step)
	_feed_the_land(step)
	_engaged()
	if feuds: _stir(step)
	if scene!="": _play_scene(step,dt)
	else:
		camera.follow(dt)
		_chapter_step(step)
	camera.clear_view(game.fighters,dt)
	for b in beasts: b.rig.set_outline(game.threat_band(hero,b) if b in rivals and b.alive() and hero.alive() else -1)
	for r in rings:
		r[0].show_for(r[1])
		if r[1]!=hero and not r[1] in rivals: r[0].hide()
	_show_marks()
	_show_reach()
	_show_weak()
	hud.hint_text="" if locked or scene!="" else hint()
	hud.refresh(dt)
	_judge(dt)

func _keep_reference() -> void:
	var now:=reference(hero.usual_height())
	if absf(now-hero.ref_height)<.004*now: return
	ref=now
	for f in game.fighters: f.set_reference(now)

# Animals too far off to matter are drawn now and then, not every tick.
func _far_away() -> void:
	for b in beasts:
		if "far" in b.rig: b.rig.far=b.at().distance_to(hero.at())>maxf(9.*b.h,30.*hero.h) and b.state=="move"

# Being hit is losing weight (Brawler.weigh); here only what it looks like.
func _wear() -> void:
	if hero.hp<hero_hp-.01 and scene=="":
		calm_time=0.
		world.chips(hero.chest_point(),.05*hero.h,Color("#8fd8c8"),clampi(int((hero_hp-hero.hp)*.6),2,8),-hero.facing)
	hero_hp=hero.hp

func _floor() -> float:
	return float(chapters[mini(chapter,chapters.size()-1)].floor)

# Weight at full health, with all of it on the body.
func _set_weight(kilos:float) -> void:
	hero.prime=kilos
	hero.hp=hero.max_hp
	hero.weigh()
	hero_hp=hero.hp

# New weight first fills what was knocked off, then makes the giant bigger.
func take_in(kilos:float) -> void:
	# Crumbs that reach a beaten giant must not half wake it: _revive does that.
	if not hero.alive(): return
	var flesh:float=hero.prime*(1.-Moves.FLESH_FLOOR)
	var heal:=minf(kilos,(1.-hero.hp/hero.max_hp)*flesh)
	hero.hp=minf(hero.max_hp,hero.hp+heal/flesh*hero.max_hp)
	hero.prime+=kilos-heal
	hero.weigh()

func _chapter_step(dt:float) -> void:
	calm_time+=dt
	if calm_time>4. and rivals.is_empty() and hero.alive(): hero.hp=minf(hero.max_hp,hero.hp+4.*dt)
	hero_hp=hero.hp
	if lesson>=0:
		_teach(dt)
		return
	if not busy_chapter() or result!="": return
	var c:Dictionary=chapters[chapter]
	if chapter==0: return
	if not ready_told and hero.mass>=c.ready:
		ready_told=true
		hud.line(c.go,6.)
		sound.play("chime",hero.position,1.,.8)
		for m in minds:
			if m.me.get_meta("role")==c.id: m.calm=false
	if targets().is_empty(): _chapter_won()

func _open_chapter() -> void:
	ready_told=false
	if not busy_chapter(): return
	hud.title_card("%d장" % chapter,chapters[chapter].name)
	hud.line(chapters[chapter].line,6.5)

func _chapter_won() -> void:
	hud.line(chapters[chapter].won,4.5)
	chapter+=1
	tries=0
	_apply_growth()
	sound.play("chime",hero.position,1.,1.2)
	hero.hp=minf(hero.max_hp,hero.hp+35.)
	if busy_chapter():
		_save()
		_open_chapter()
		return
	# The last one is down.
	result="won"
	over=0.
	slow=1.4
	_save_finished()

func _save_finished() -> void:
	growth.save()
	_mark_cleared()
	if save_path!="" and FileAccess.file_exists(save_path): DirAccess.remove_absolute(save_path)

const CLEARED := "user://eras.save"

static func cleared() -> Array:
	if not FileAccess.file_exists(CLEARED): return []
	var data=JSON.parse_string(FileAccess.get_file_as_string(CLEARED))
	return data if data is Array else []

func _mark_cleared() -> void:
	if save_path=="" or era in cleared(): return
	var all:=cleared()+[era]
	var file:=FileAccess.open(CLEARED,FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(all))

func goal_text() -> String:
	if scene!="": return ""
	if lesson>=0:
		var l:Dictionary=lessons[lesson]
		return l.goal+("   %d / %d" % [did,l.need] if int(l.need)>1 else "")
	if not busy_chapter() or chapter==0: return ""
	var c:Dictionary=chapters[chapter]
	var left:=targets().size()
	if not ready_told: return "먹고 부수며 커지기   %s / %s" % [hud.weight(hero.mass),hud.weight(c.ready)]
	if c.id=="boss" and feuds: return _stage_text()
	if int(c.count)>1: return "%s   %d / %d" % [c.goal,int(c.count)-left,int(c.count)]
	return c.goal

func goal_keys() -> Array:
	return lessons[lesson].keys if lesson>=0 and scene=="" else []

func goal_share() -> float:
	if lesson>=0 or not busy_chapter() or chapter==0: return -1.
	var c:Dictionary=chapters[chapter]
	return clampf(log(hero.mass/c.floor)/log(c.ready/c.floor),0.,1.) if not ready_told else -1.

# --- lessons ---------------------------------------------------------------------------------

func _begin_lessons() -> void:
	scene=""
	locked=false
	_set_weight(BEATEN)
	for m in minds: m.calm=true
	hud.title_card("쥬라기 시대","추락한 거인")
	_next_lesson(0)

func _next_lesson(i:int) -> void:
	if i>=lessons.size():
		lesson=-1
		chapter=1
		for m in minds: m.calm=m.me.get_meta("role") in ["boss","rat"]
		_save()
		_open_chapter()
		return
	lesson=i
	did=0
	walked=0.
	brace_t=0.
	hud.clear_lines(false)
	hud.line(lessons[i].line,5.)
	match lessons[i].id:
		"eat":
			for k in 6: _treat("berry",.07,(.9+.35*k),k*.9-2.)
		"hit":
			_treat("gourd",.56,2.2,.5)
			_treat("fruit",.54,2.5,-.7)
		"grab","throw":
			_treat("stone",.21,1.4,.4)
			_treat("stone",.22,1.7,-.5)

func _treat(kind:String,size:float,ahead:float,turn:float) -> void:
	var at:Vector2=hero.at()+Vector2(0,-1).rotated(turn)*ahead*hero.h
	var p=world.spawn_morsel(kind,Vector3(at.x,1.2*hero.h,at.y),size*hero.h,hero.mass*(.05 if kind=="berry" else .09))
	p.wake()

func _teach(dt:float) -> void:
	var l:Dictionary=lessons[lesson]
	match l.id:
		"move":
			walked+=hero.vel.length()*dt
			if walked>4.*hero.h: did=1
		"kick": if hero.state=="kick": did=1
		"grab": if hero.state=="hold": did=1
		"dive": if hero.state=="dive": did=1
		"slam": if hero.state=="slam" and hero.t>.44: did=1
		"brace":
			brace_t=brace_t+dt if hero.state=="brace" else 0.
			if brace_t>.45: did=1
	# Never leave a lesson without the thing it talks about.
	food_timer-=dt
	if food_timer<=0. and did<int(l.need):
		food_timer=2.
		if l.id=="hit" and _near_food(4.,1.,1.4)==0: _treat("fruit",.55,2.,.3)
		if l.id in ["grab","throw"] and _near_food(3.5,.38,.7,true)==0 and hero.carry==null: _treat("stone",.22,1.5,.3)
		if l.id=="eat" and _near_food(3.,.0,.38)<2:
			for k in 3: _treat("berry",.07,1.+.3*k,k-1.)
	if did>=int(l.need):
		sound.play("chime",hero.position,1.4,.5)
		_next_lesson(lesson+1)

func _near_food(reach:float,low:float,high:float,rocks:=false) -> int:
	var n:=0
	for p in game.props:
		if p.gone or p.bit or p.lost or p.rock!=rocks: continue
		var size:float=2.*p.r/hero.h
		if size>=low and size<=high and Vector2(p.position.x,p.position.z).distance_to(hero.at())<reach*hero.h: n+=1
	return n

func cracked() -> void:
	if lesson>=0 and lessons[lesson].id=="hit": did+=1

# --- eating ------------------------------------------------------------------------------------

func absorb(worth:float,material:String,special:float,by_hand:bool,own:=false) -> void:
	if own:
		# Its own flesh, gathered up again.
		take_in(worth)
		hero.say("되찾았다","good")
		sound.play("pop",hero.position,1.,.5)
		return
	var share:=minf(worth/hero.prime,.22)*rich
	# Being much heavier than the next rival slows growth instead of ending the challenge.
	if busy_chapter() and chapter>0:
		var fair:float=chapters[chapter].ready*2.2
		if hero.prime>fair: share*=pow(fair/hero.prime,2.)
	take_in(share*hero.prime)
	hero_hp=maxf(hero_hp,hero.hp)
	# Stones are rarer than fruit, so each counts for more.
	growth.add(material,share*MATERIAL_RATE*(4. if material=="mineral" else 1.))
	if special>0.:
		growth.add("special",special)
		hero.say("특수광물!","good")
	gained+=share*hero.prime
	eaten+=1
	if lesson>=0 and lessons[lesson].id=="eat": did+=1
	sound.play("bite" if by_hand else "pop",hero.position,1.,.5)

# Told when something is eaten by hand; eras with owners mind.
func taken(_p) -> void:
	pass

# Everything smaller than the giant flies to it from a step away.
func _draw_in(dt:float) -> void:
	if not hero.alive(): return
	var here:Vector2=hero.at()
	var h:float=hero.h
	for p in game.props:
		if p.gone or p.held_by!=null: continue
		p.food=1. if 2.*p.r<h and not p.lost and not p.rock else 0.
		if p.has_method("stays") and p.stays(hero): continue
		if p.pulled>0. or p.lost or 2.*p.r>=h or p.thrower!=null: continue
		if p.bit and p.age<p.wait: continue
		var gap:float=Vector2(p.position.x,p.position.z).distance_to(here)-p.r-hero.radius()
		if gap<(.60 if p.own else (.95 if p.bit else .20))*h*hero.arm: p.pulled=.001
	gain_shown-=dt
	if gained>0. and gain_shown<=0.:
		hero.say("+"+hud.weight(gained),"good")
		gained=0.
		gain_shown=.7

# What a beaten body falls apart into: [food, growth material].
func remains(_b) -> Array:
	return ["meat","protein"]

# Beaten animals break up into meat.
func _harvest(_dt:float) -> void:
	for i in range(beasts.size()-1,-1,-1):
		var b=beasts[i]
		if b.state!="ko": continue
		var swallowed:bool=not b.visible
		if not swallowed and b.t<(1.6 if b.get_meta("role")!="boss" else 4.): continue
		if not swallowed:
			var total:float=minf(.5*b.prime,feast*hero.prime)*(.6 if b.get("slain") else 1.)
			var line:Array=b.lying_line()
			var leaves:=remains(b)
			for k in 7:
				var q:Vector2=line[0].lerp(line[1],(k+.5)/7.)
				var p=world.spawn_morsel(leaves[0],Vector3(q.x,.12*b.h,q.y),.10*hero.h,total/7.)
				p.material=leaves[1]
				p.kick(Vector2.from_angle(k*2.4)*.7*hero.h,1.6*hero.h)
			world.dust(b.position+Vector3.UP*.1*b.h,.5*b.h,Color("#e8d3a8"))
		if b.get_meta("role")=="boss" and not swallowed: growth.add("special",2.)
		if not b.get("slain"): kills+=1
		_remove(b)

func _remove(b) -> void:
	for c in b.climbers.duplicate(): c.fling(b,.2)
	if b.holder!=null and b.holder.carry==b: b.holder.carry=null
	if b.pinned_by!=null: b.pinned_by._unpin()
	if hero.pinning==b: hero.pinning=null
	if hero.tail_of==b: hero.enter("move")
	var i:=beasts.find(b)
	beasts.remove_at(i)
	minds.remove_at(i)
	for m in minds:
		m.pack=m.pack.filter(func(o): return o.me!=b)
		if "feared" in m and m.feared==b: m.feared=null
		if m.foe==b:
			if not b.alive(): m._won(b)
			else: m.foe=hero
	game.fighters.erase(b)
	rivals.erase(b)
	for r in rings.duplicate():
		if r[1]==b:
			r[0].queue_free()
			rings.erase(r)
	hud.words=hud.words.filter(func(w): return w.who!=b)
	b.rig.queue_free()
	b.queue_free()

# There is always something to eat for the size the giant has right now.
func _feed_the_land(dt:float) -> void:
	if lesson>=0 or scene!="": return
	food_timer-=dt
	if food_timer>0.: return
	food_timer=.7
	var n:=0
	var h:float=hero.h
	for p in game.props:
		if p.gone or p.lost or p.bit: continue
		if 2.*p.r<h and p.worth>.02*hero.prime and Vector2(p.position.x,p.position.z).distance_to(hero.at())<11.*h: n+=1
	for k in maxi(0,7-n):
		var at:Vector2=hero.at()+Vector2.from_angle(world.rng.randf()*TAU)*world.rng.randf_range(5.,10.)*h
		if at.length()>Forest.EDGE-2. or not world.free_spot(at,.2*h): continue
		world._morsel_for(at,h*world.rng.randf_range(.75,1.1),hero.prime)
	# Crumbs nobody picked up and fruit left far behind.
	for p in game.props:
		if p.bit and p.age>25. or p.position.distance_to(hero.position)>400.*p.r+30.*h and p.age>30. and p.has_meta("late"):
			p.gone=true
			p.hide()

# --- who is fighting -----------------------------------------------------------------------------

func _engaged() -> void:
	rivals.clear()
	if scene!="": return
	var near:=[]
	for i in beasts.size():
		var b=beasts[i]
		if b.state=="ko" and b.t>1.: continue
		var d:float=b.at().distance_to(hero.at())
		var on:bool=minds[i].hunting() and minds[i].foe==hero and d<maxf(7.*b.h,8.*hero.h) or hero.climb_on==b or hero.carry==b or b.carry==hero or hero.tail_of==b
		on=on or b.hp<b.max_hp and d<3.*maxf(b.h,hero.h)
		if on: near.append([d,b])
	near.sort_custom(func(a,b): return a[0]<b[0])
	for n in near.slice(0,3): rivals.append(n[1])

func _happened(kind:String,who,at:Vector3,force:float) -> void:
	var before:=slow
	var away:float=at.distance_to(hero.position)
	# The far end of the forest keeps to itself.
	if away>40.*hero.h+4.*who.h: return
	super._happened(kind,who,at,force)
	if slow>before:
		if stats.time-last_slow<5. and kind!="finish" or scene!="": slow=before
		else: last_slow=stats.time
	if kind=="stage":
		slow=.9
		camera.kick(1.2)
		hud.line(STAGE_LINES[clampi(who.part-1,0,2)],5.)
	if kind=="bite" and who==hero: growth.add("protein",.6)
	if kind=="throw" and who==hero and lesson>=0 and lessons[lesson].id=="throw": did+=1

func hint() -> String:
	if not hero.alive() or result!="": return ""
	if lesson>=0 and not hero.state in ["teeter","down"]: return ""
	match hero.state:
		"tug":
			if hero.tail_of==null: return ""
			var spin:="   우클릭 누르고 있다가 떼면 돌려 던지기" if hero.tail_of.mass<=Brawler.SWING_LIMIT*hero.mass else ""
			return ("마우스를 좌우로 크게: 당겨 넘어뜨리기" if hero.braced_tug() else "Q 누르고 버티기")+"   좌클릭 확 당기기"+spin
		"climb":
			var on=hero.climb_on
			if on.state in ["shake","fall"]: return super.hint()
			match hero.climb_zone():
				_ when "part" in on and on.part>=on.NECK: return "좌클릭 목 때리기   W 머리로 오르기   흔들면 Q"
				"ankle","leg": return "Q 버티기: 걸을 때 발 걸기   좌클릭 때리기   W 오르기   E 뛰어내리기"
				"tail": return "Q 버티기: 움직일 때 넘어뜨리기   W 등으로 오르기   좌클릭 때리기"
				"back": return "좌클릭 때리기   F 뜯어 먹기   W 목으로   흔들면 Q"
		"move","brace":
			if reach_part!="" and hero.climbers.is_empty(): return reach_part
	return super.hint()

const PART_NAMES := {"tail":"꼬리","ankle":"뒤꿈치","leg":"다리","waist":"허리","back":"등","neck":"목","head":"머리"}

# What R would do to the animal under the cursor, in words, with a mark on the spot.
func _show_reach() -> void:
	reach_part=""
	reach_mark.hide()
	if not hero.free_to_act() or scene!="" or lesson>=0 or rivals.is_empty(): return
	var what:Dictionary=game.grab_choice(hero)
	if what.is_empty() or not what.who is Node or not what.who.has_method("guards"): return
	var b=what.who
	if what.kind=="mount":
		reach_part="R 올라타기   좌클릭 내려치기   우클릭 밟기"
		return
	var name:="body"
	var at:Vector3=b.chest_point()
	if what.kind=="climb":
		var s:float=what.part.s
		name="tail" if what.part.leg==DinoRig.TAIL_WAY and s<.42 else ("ankle" if s<.17 else ("leg" if s<.42 else ("waist" if s<.58 else ("back" if s<.76 else ("neck" if s<.94 else "head")))))
		at=b.rig.climb_point(what.part.leg,s,what.part.phi).pos
	elif what.part=="head":
		name="head"
		at=b.head_point()
	elif what.part=="tail":
		name="tail"
		at=b.rig.point("tail_grip")
	var shut:bool=name!="tail" and b.guards(hero)
	if shut: reach_part="정면은 이빨에 막혀요. 옆이나 뒤로 돌거나, 물고 난 틈에 R"
	elif name=="body": reach_part="R 집어 들기"
	elif what.kind=="take" and name=="head": reach_part="지금! R 머리 잡기"
	elif what.kind=="climb": reach_part="R "+PART_NAMES[name]+"에 매달리기"
	else: reach_part="R 꼬리 잡기"
	reach_mark.show()
	reach_mark.position=at
	reach_mark.scale=Vector3.ONE*.055*hero.h*(1.+.15*sin(stats.time*9.))
	reach_mark.material_override.albedo_color=Color(1.,.3,.2,.85) if shut else Color(.35,1.,.85,.85)

# --- animals among themselves -----------------------------------------------------------------------

# When nothing has happened for a while something runs by with something bigger behind it.
const KIND_BY_WEIGHT := [["repenomamus",5.],["compsognathus",26.],["raptor",240.],["dilophosaurus",1300.],["rex",INF]]
const YOUNG := {"repenomamus":"레페노마무스","compsognathus":"콤프소그나투스","raptor":"어린 랩터","dilophosaurus":"어린 딜로포사우루스","rex":"어린 티라노사우루스"}

func _kind_for(kilos:float) -> int:
	for i in KIND_BY_WEIGHT.size():
		if kilos<KIND_BY_WEIGHT[i][1]: return i
	return KIND_BY_WEIGHT.size()-1

func _stir(dt:float) -> void:
	for i in range(beasts.size()-1,-1,-1):
		# Passers-by leave for good once they are out of sight.
		var b=beasts[i]
		if b.has_meta("passing") and b.state=="move" and minds[i].feeding<=0. and b.at().distance_to(hero.at())>24.*hero.h+3.*b.h and minds[i].foe==hero and not minds[i].hunting(): _remove(b)
	if scene!="" or lesson>=0 or not hero.alive() or chapter<1 or chapter>5 or result!="": return
	var busy:bool=not rivals.is_empty() or beasts.any(func(b): return b.has_meta("passing"))
	quiet=0. if busy else quiet+dt
	# Not on the doorstep of the fight that is to come.
	if quiet<(8. if hunts==0 else 13.): return
	if ready_told and targets().any(func(b): return b.at().distance_to(hero.at())<14.*hero.h): return
	if _start_chase(): quiet=0.
	else: quiet-=1.5

func _start_chase() -> bool:
	var h:float=hero.h
	var small:float=hero.prime*world.rng.randf_range(.38,.6)
	var large:float=hero.prime*world.rng.randf_range(1.15,1.6)
	var low:=_kind_for(small)
	var high:=_kind_for(large)
	if high==0: high=1
	if low>=high: low=high-1
	if not KIND_BY_WEIGHT[low][0] in BeastBot.DIET.get(KIND_BY_WEIGHT[high][0],[]): return false
	# Across the picture from one side to the other, a few steps up the screen from the giant.
	var side:=1. if world.rng.randf()<.5 else -1.
	for tries_ in 14:
		var row:float=world.rng.randf_range(-3.6,1.8)*h
		var from:Vector2=hero.at()+Vector2(side*12.*h,row)
		var to:Vector2=hero.at()+Vector2(-side*26.*h,row)
		if from.length()>edge-3.*h or not world.free_spot(from,.12*h) or not world.free_spot(from+Vector2(side*2.6*h,0),.2*h): continue
		var prey=_passer(KIND_BY_WEIGHT[low][0],small,from,Vector2(-side,0))
		var hunter=_passer(KIND_BY_WEIGHT[high][0],large,from+Vector2(side*2.6*h,0),Vector2(-side,0))
		prey.spur=.80
		hunter.spur=1.02
		mind_of(prey).haven=to
		mind_of(prey).feared=hunter
		mind_of(hunter)._after(prey)
		for b in [prey,hunter]:
			mind_of(b).home=to
			mind_of(b).target=to
		sound.play("growl",hunter.position,hunter.h/ref,.8)
		hunts+=1
		if hunts==1: hud.line("저 녀석들도 서로 잡아먹는다. 끼어들까, 남은 걸 노릴까.",5.)
		return true
	return false

func _passer(kind:String,kilos:float,at:Vector2,dir:Vector2):
	var f=_animal({"kind":kind,"mass":kilos,"at":at,"role":"","title":YOUNG[kind],"ignore":.45},100+hunts*2+beasts.size())
	f.set_meta("passing",true)
	f.facing=dir
	f.look=dir
	mind_of(f).see=2.6
	return f

# A mouthful from the kill: the meat lying nearest is gone.
func bite_off(who,at:Vector2) -> void:
	sound.play("bite",who.position,who.h/ref,.5)
	world.dust(Vector3(at.x,.1*who.h,at.y),.08*who.h,Color("#c8654c"))
	for p in game.props:
		if p.gone or p.held_by!=null or not p.bit or p.pulled>0. or Vector2(p.position.x,p.position.z).distance_to(at)>1.1*who.h: continue
		p.gone=true
		p.hide()
		return

# --- the last one, step by step -----------------------------------------------------------------------

const STAGE_LINES := ["앞다리가 꺾였다! 머리로 달려가자. 다음은 뒷다리, 꼬리를 조심.","뒷다리도 끝났다! 이제 목을 땅에 휘두른다. 뛰어넘고, 머리가 땅에 닿아 있을 때 R.","목이 꺾였다! 머리를 끝장내자!"]

func colossus():
	for b in beasts:
		if "part" in b and b.alive(): return b
	return null

func _stage_text() -> String:
	var big=colossus()
	if big==null: return chapters[chapter].goal
	return ["1/3  앞다리에 매달려 꺾기","2/3  뒷다리에 매달려 꺾기","3/3  땅에 닿은 머리를 R로 잡고 목 꺾기","쓰러진 머리를 때려 끝내기"][big.part]

# Where it gives: a pulsing light on both legs, or on the neck.
func _show_weak() -> void:
	var big=colossus() if feuds and chapter==chapters.size()-1 and scene=="" else null
	var spots:=[]
	if big!=null and big in rivals and big.on_feet():
		match big.part:
			big.FORE: spots=[big.rig.point("fore_l"),big.rig.point("fore_r")]
			big.HIND: spots=[big.rig.point("foot_l"),big.rig.point("foot_r")]
			_: spots=[big.rig.point("head")]
	while weak_marks.size()<2:
		var m:=reach_mark.duplicate()
		m.material_override=reach_mark.material_override.duplicate()
		add_child(m)
		weak_marks.append(m)
	for i in 2:
		weak_marks[i].visible=i<spots.size()
		if i>=spots.size(): continue
		weak_marks[i].position=spots[i]+Vector3.UP*.05*big.h
		weak_marks[i].scale=Vector3.ONE*.075*big.h*(1.+.15*sin(stats.time*5.))
		weak_marks[i].material_override.albedo_color=Color(1.,.62,.15,.30+.12*sin(stats.time*5.))

# --- losing and winning ------------------------------------------------------------------------------

func _judge(dt:float) -> void:
	if result=="won":
		over+=dt
		if over>1.6 and hero.on_feet() and hero.state!="win" and not free_roam: hero.enter("win")
		if over>3.6 and not hud.card_open and not free_roam: hud.victory()
		return
	if hero.alive():
		over=0.
		return
	if over==0.:
		slow=1.2
		defeats+=1
		tries+=1
	over+=dt
	hud.banner="쓰러졌다" if over>.8 else ""
	hud.banner_sub="조각을 모아 다시 일어나는 중…"
	if over>3.: _revive()

func _revive() -> void:
	hud.banner=""
	over=0.
	var spot:Vector2=hero.at()
	var foes_:=beasts.filter(func(b): return b.at().distance_to(hero.at())<14.*maxf(b.h,hero.h))
	for b in foes_: spot+=(hero.at()-b.at()).normalized()*7.*maxf(minf(b.h,2.5*hero.h),hero.h)
	if foes_.is_empty(): spot+=Vector2(4.*hero.h,0)
	if spot.length()>edge*.9: spot=spot.normalized()*edge*.7
	if hero.climb_on!=null: hero._let_go()
	for b in beasts:
		if b.carry==hero:
			b.carry=null
			b.enter("move")
		b.hp=minf(b.max_hp,b.hp+.25*(b.max_hp-b.hp))
	hero.holder=null
	hero.pinned_by=null
	hero.carry=null
	hero.position=Vector3(spot.x,0,spot.y)
	# Some of the flesh stays behind on the ground.
	hero.prime=maxf(_floor(),hero.prime*.95)
	hero.lift=0.
	hero.lift_vel=0.
	hero.vel=Vector2.ZERO
	hero.tilt=Vector2.ZERO
	hero.leg_wear=0.
	hero.stamina=100.
	hero.hp=hero.max_hp
	hero_hp=hero.hp
	hero.enter("rise")
	hero.fresh=2.
	_apply_growth()
	for m in minds:
		m.anger=0.
		m.rest=3.
		m.last_hp=m.me.hp
		if m.me.state=="move": m.target=m.home
	camera.started=false
	hud.line(["아직이다. 조금 더 먹고 다시 가자.","조각은 남아 있다. 다시 뭉치면 된다.","움직임이 보였다. 이번엔 다를 거다."][defeats%3],4.)

func roam_on() -> void:
	free_roam=true
	hud.close()
	hero.enter("move")
	playing=true

# --- growth nodes -----------------------------------------------------------------------------------------

func _apply_growth() -> void:
	hero.arm=growth.reach_scale()
	hero.nimble=growth.rise_scale()
	hero.quake=growth.quake_radius_scale()
	hero.breath=growth.inhale_range_scale()
	hero.glare=growth.laser_power()
	hero.hide=fierce*growth.wear_scale()*pow(.86,mini(tries,4))
	hero.brow=(1.35 if growth.has_skill("headbutt") else 1.)*growth.headbutt_power()
	hero.skills=[]
	if growth.has_skill("inhale"): hero.skills.append("inhale")
	if growth.has_skill("laser"): hero.skills.append("laser")

func _buy(id:String) -> void:
	if growth.unlock(id):
		_apply_growth()
		sound.play("chime",hero.position,1.,1.)

func open_growth() -> void:
	playing=false
	hero.intent.clear()
	hud.show_growth(true)

func close_growth() -> void:
	hud.show_growth(false)
	if hero!=null and not hud.menu.visible: playing=true

func pause() -> void:
	playing=false
	hero.intent.clear()
	hud.open("잠시 멈춤",true)

func _unhandled_input(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var code:int=e.physical_keycode if e.physical_keycode else e.keycode
		if code==KEY_TAB:
			if hud.growth_open(): close_growth()
			elif playing: open_growth()
			get_viewport().set_input_as_handled()
			return
		if code==KEY_ESCAPE:
			if hud.growth_open(): close_growth()
			elif hud.card_open: roam_on()
			elif playing: pause()
			else: resume()
			return
		if code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			if scene!="" and playing:
				skip_scene()
				return
			if hud.card_open and code!=KEY_SPACE:
				hud.go_on()
				return
			if not playing and hud.menu.visible and code!=KEY_SPACE:
				hud.begin()
				return
	if e is InputEventMouseButton and e.pressed and playing: _wheel(e)
	if playing and not auto_play and hero!=null and scene=="": pad.event(e,hero.intent)

func resume() -> void:
	if hero==null or not hud.can_resume: return
	hud.close()
	playing=true

# --- the opening --------------------------------------------------------------------------------------------

func _build_meteor() -> void:
	meteor=Node3D.new()
	add_child(meteor)
	var ball:=MeshInstance3D.new()
	var s:=SphereMesh.new()
	s.radius=.5
	s.height=1.
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("#ffd27a")
	s.material=mat
	ball.mesh=s
	meteor.add_child(ball)
	trail=CPUParticles3D.new()
	trail.amount=60
	trail.lifetime=.9
	trail.local_coords=false
	trail.spread=8.
	trail.gravity=Vector3.ZERO
	trail.initial_velocity_min=.5
	trail.initial_velocity_max=2.
	var puff:=SphereMesh.new()
	puff.radius=.42
	puff.height=.84
	puff.radial_segments=8
	puff.rings=4
	var fire:=StandardMaterial3D.new()
	fire.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.vertex_color_use_as_albedo=true
	puff.material=fire
	trail.mesh=puff
	var curve:=Curve.new()
	curve.add_point(Vector2(0,1))
	curve.add_point(Vector2(1,.1))
	trail.scale_amount_curve=curve
	var ramp:=Gradient.new()
	ramp.set_color(0,Color(1.,.75,.3,.95))
	ramp.set_color(1,Color(.35,.30,.28,0.))
	trail.color_ramp=ramp
	meteor.add_child(trail)
	meteor.hide()
	trail.emitting=false

func role(name:String):
	for b in beasts:
		if b.get_meta("role")==name: return b
	return null

func mind_of(b):
	return minds[beasts.find(b)]

func _scene(name:String) -> void:
	scene=name
	scene_t=0.
	locked=true
	match name:
		"fall":
			hero.rig.hide()
			hero.lie_down(Vector2(0,1),99.)
			for m in minds: m.calm=true
			meteor.show()
			trail.emitting=true
			sound.play("whoosh",Vector3(0,2,0),8.,1.)
			camera.eye=Vector3(1.0,.35,3.4)
			camera.look=Vector3(-1.,9.,-20.)
			camera.fov=62.
			hud.line("핵의 빛에 흩어진 거인이, 시간을 거슬러 떨어진다.",3.2)
		"impact":
			meteor.hide()
			trail.emitting=false
			hero.rig.show()
			hud.flash_white=1.
			sound.play("boom",Vector3.ZERO,3.,2.)
			camera.kick(1.4)
			for k in 7: world.dust(Vector3(cos(k*.9)*.4,.1,sin(k*.9)*.4),.55,Color("#cdb48a"))
			world.chips(Vector3(0,.1,0),.05,Color("#8a7154"),26,Vector2.ZERO)
		"giant":
			var big=role("boss")
			big.position=Vector3(-1.25,0,-8.)
			big.facing=Vector2(0,1)
			big.vel=Vector2(0,2.)
			hud.line("…하늘이, 움직인다?",3.)
		"wake":
			hero.down_left=.05
			hero.dizzy=3.
			hud.line("키 10 cm. 한때 도시를 밟던 몸이다.",3.4)
		"rat":
			var rat=role("rat")
			rat.position=Vector3(.30,0,1.15)
			rat.facing=Vector2(-.25,-1).normalized()
			rat.enter("move")
			hero.facing=Vector2(.2,1).normalized()
			sound.play("growl",rat.position,1.,1.)
		"flung":
			pass

func skip_scene() -> void:
	meteor.hide()
	trail.emitting=false
	hero.rig.show()
	hud.flash_white=0.
	hud.clear_lines()
	if hero.state!="move":
		hero.enter("rise")
		hero.vel=Vector2.ZERO
		hero.lift=0.
		hero.lift_vel=0.
	for b in beasts:
		if b.get_meta("role") in ["boss","rat"]: _send_home(b)
	_begin_lessons()

func _send_home(b) -> void:
	for a in animals:
		if a.role==b.get_meta("role") and a.title==b.title: b.position=Vector3(a.at.x,0,a.at.y)
	b.enter("move")
	b.vel=Vector2.ZERO
	mind_of(b).home=b.at()
	mind_of(b).target=b.at()

func _film(eye:Vector3,look:Vector3,angle:float,dt:float,speed:=4.) -> void:
	camera.eye=camera.eye.lerp(eye,1.-exp(-speed*dt))
	camera.look=camera.look.lerp(look,1.-exp(-(speed+1.5)*dt))
	camera.fov=lerpf(camera.fov,angle,1.-exp(-3.*dt))
	camera.shake=maxf(0.,camera.shake-dt*1.6)
	camera.shake_t+=dt*38.
	var amp:float=camera.shake*camera.shake*.02
	camera.position=camera.eye+Vector3(sin(camera.shake_t*1.1),sin(camera.shake_t*1.37+1.),0)*amp
	if camera.position.distance_to(camera.look)>.01: camera.look_at(camera.look)
	camera.near=.01
	camera.started=true

func _play_scene(step:float,dt:float) -> void:
	scene_t+=step
	var h:float=hero.h
	var at:Vector3=hero.position
	match scene:
		"fall":
			var k:=clampf(scene_t/3.,0.,1.)
			meteor.position=Vector3(-6.,24.,-40.).lerp(Vector3(0,.05,0),k*k)
			meteor.scale=Vector3.ONE*lerpf(3.4,.22,k)
			trail.scale_amount_min=lerpf(3.2,.25,k)
			trail.scale_amount_max=lerpf(4.2,.4,k)
			_film(Vector3(1.0,.35,3.4),meteor.position+Vector3.UP*.1,62.,dt,3.)
			if k>=1.: _scene("impact")
		"impact":
			_film(at+Vector3(.35,.16,.75),at+Vector3(0,.03,0),46.,dt,2.)
			if scene_t>2.: _scene("giant")
		"giant":
			var big=role("boss")
			var mind=mind_of(big)
			mind.target=Vector2(-1.25,40.)
			mind.pause=0.
			mind.forced=1.
			_film(at+Vector3(.22,.09,.55),at+Vector3(-.5,1.15,-1.9).lerp(Vector3(-.7,1.2,.2),clampf((scene_t-2.)/2.6,0.,1.)),74.,dt,2.4)
			if scene_t>5.2: _scene("wake")
		"wake":
			_film(at+Vector3(.12,.13,.46),at+Vector3(0,.06,0),44.,dt,2.6)
			if scene_t>2.4: _scene("rat")
		"rat":
			var rat=role("rat")
			if rat==null:
				_begin_lessons()
				return
			var to:Vector2=(hero.at()-rat.at()).normalized()
			rat.intent.aim=at
			rat.hunting=true
			_film(at+Vector3(-.42,.13,-.36),(at+Vector3.UP*.06).lerp(rat.position+Vector3.UP*.08,.4),50.,dt,3.4)
			if scene_t>.9 and rat.state=="move":
				rat.facing=to
				rat.begin("charge")
			if rat.state=="windup": rat.facing=to
			var touch:bool=rat.at().distance_to(hero.at())<1.08*rat.h and rat.state in ["charge","hurt"]
			if touch or scene_t>4.: _fling(rat,to)
		"flung":
			_film(at+Vector3(.25,.20,.62),at+Vector3(0,.04,0),50.,dt,3.)
			var rat=role("rat")
			if rat!=null:
				rat.hunting=false
				mind_of(rat).target=Vector2.ZERO
				for p in game.props:
					if p.lost and (scene_t>4.6 or p.age>1.4 and p.position.distance_to(rat.position)<.9*rat.h):
						p.gone=true
						p.hide()
			if scene_t>1.7 and hero.state=="down": hero.down_left=minf(hero.down_left,.2)
			if scene_t>3.4 and hero.state=="move":
				for p in game.props:
					if p.lost:
						p.gone=true
						p.hide()
				if role("boss")!=null: _send_home(role("boss"))
				if rat!=null:
					mind_of(rat).home=animals[0].at
					mind_of(rat).target=animals[0].at
				_begin_lessons()

func _fling(rat,dir:Vector2) -> void:
	game.note("heavy",hero,1.4)
	hero.tilt=Vector2.ZERO
	hero.tilt_vel=Vector2.ZERO
	hero.freeze=0.
	hero.become_thrown(rat,dir.rotated(.3)*5.2*hero.h*hero.tempo,2.7*hero.h*hero.tempo,.2)
	rat.enter("hurt")
	rat.stun=.6
	slow=.55
	last_slow=stats.time
	camera.kick(1.)
	_set_weight(BEATEN)
	for k in 12:
		var p=world.spawn_morsel("shard",hero.position+Vector3.UP*.05,.006+.003*(k%3),.04,"mineral")
		p.lost=true
		p.kick(dir.rotated(k*.55-3.)*.38,.45+.05*(k%4))
	hud.line("쥐 한 마리에게… 몸이 조각났다.",3.4)
	_scene("flung")
