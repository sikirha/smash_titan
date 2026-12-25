extends Node3D
# Practice ground for the new controls and fights. Runs beside the older modes
# without touching them; everything it uses can be dropped into another era.
#   godot --path giant-demo res://dojo.tscn

const Match := preload("res://scripts/brawl/brawl_match.gd")
const Brawler := preload("res://scripts/brawl/brawler.gd")
const Rig := preload("res://scripts/brawl/giant_rig.gd")
const World := preload("res://scripts/brawl/dojo_world.gd")
const Cam := preload("res://scripts/brawl/brawl_camera.gd")
const Hud := preload("res://scripts/brawl/brawl_hud.gd")
const Bot := preload("res://scripts/brawl/brawl_bot.gd")
const Pad := preload("res://scripts/brawl/player_input.gd")
const Sound := preload("res://scripts/brawl/brawl_sound.gd")
const Spark := preload("res://scripts/brawl/hit_spark.gd")
const Ring := preload("res://scripts/brawl/lean_ring.gd")

const REF := 8.                 # metres: the size that moves at normal speed here
const LOOKS := {
	"hero":{"tint":Color("#8fd8c8"),"glow":Color("#53ffd8"),"hair":"Hair_SimpleParted","color":Color("#e9e2cf")},
	"rival":{"tint":Color("#e0957a"),"glow":Color("#ffb14a"),"hair":"Hair_Beard","color":Color("#3a1d18")},
	"colossus":{"tint":Color("#b3a2ee"),"glow":Color("#c08cff"),"hair":"Hair_Buzzed","color":Color("#2b2634")},
}

var ref := REF                  # sounds are pitched against this height
var game
var world
var camera
var hud
var sound
var pad := Pad.new()
var hero
var rivals := []
var bots := []
var rings := []
var marks := []
var sparks                      # made with the first blow
var playing := false
var over := 0.
var slow := 0.
var rate := 1.
var choice := {}
var auto_play := false          # a bot drives the hero (tests, screenshots)
var result := ""
var stats := {"time":0.}

func _ready() -> void:
	world=World.new()
	add_child(world)
	game=Match.new()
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
	hud=Hud.new()
	add_child(hud)
	hud.camera=camera
	hud.start_requested.connect(start)
	hud.resume_requested.connect(resume)
	hud.leave_requested.connect(func(): get_tree().change_scene_to_file("res://arena.tscn"))
	game.happened.connect(_happened)
	game.worded.connect(hud.say)
	for i in 4:
		var m:=MeshInstance3D.new()
		var disc:=CylinderMesh.new()
		disc.top_radius=1.
		disc.bottom_radius=1.
		disc.height=.05
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color=Color(1.,.25,.12,.4)
		m.mesh=disc
		m.material_override=mat
		m.hide()
		add_child(m)
		marks.append(m)
	start({"mode":"equal","level":.5,"upper":.5,"skills":["inhale","laser"]})
	playing=false
	hud.open("거인 대전 연습장",false)

func spawn(look:String,mass:float,at:Vector2,upper:float,skills:Array,title:String,team:int):
	var f:=Brawler.new()
	add_child(f)
	f.setup(mass,REF)
	f.upper_share=upper
	f.skills=skills
	f.title=title
	f.team=team
	f.position=Vector3(at.x,0,at.y)
	f.facing=-at.normalized() if at.length()>.1 else Vector2(0,1)
	f.look=f.facing
	f.intent.aim=f.position+Vector3(f.facing.x,0,f.facing.y)*10.
	var rig:=Rig.new()
	add_child(rig)
	var l:Dictionary=LOOKS[look]
	rig.setup(l.tint,l.glow,l.hair,l.color)
	f.rig=rig
	f.set_meta("tint",l.tint)
	game.add_fighter(f)
	rig.sync(f,0.)
	var ring:=Ring.new()
	add_child(ring)
	ring.tint(l.tint)
	rings.append([ring,f])
	return f

func clear() -> void:
	for f in game.fighters:
		f.rig.queue_free()
		f.queue_free()
	for r in rings: r[0].queue_free()
	for p in game.props: p.queue_free()
	game.fighters.clear()
	game.props.clear()
	game.stomp_marks.clear()
	game.tally.clear()
	rings.clear()
	rivals.clear()
	bots.clear()
	hud.words.clear()
	hud.shown_hp.clear()

func start(c:Dictionary) -> void:
	clear()
	choice=c
	world.restore()
	result=""
	over=0.
	slow=0.
	stats={"time":0.}
	var big:=100.*pow(5.,3.)
	var mode:String=c.mode
	hero=spawn("hero",big if mode=="reverse" else 100.,Vector2(0,13) if mode!="reverse" else Vector2(0,32),c.upper,c.skills,"나",0)
	if mode in ["equal","both"]: rivals.append(spawn("rival",105.,Vector2(-4,-11),.52,["inhale","roar"],"붉은 거인",1))
	if mode in ["colossus","both"]:
		var b=spawn("colossus",big,Vector2(0,-34) if mode=="colossus" else Vector2(26,-40),.52,["roar","laser"],"보랏빛 거신",1 if mode=="colossus" else 2)
		b.max_hp=120.
		b.hp=120.
		rivals.append(b)
	if mode=="reverse":
		var s=spawn("rival",100.,Vector2(4,-10),.5,["harden","roar"],"붉은 거인",1)
		rivals.append(s)
	for r in rivals:
		var bot:=Bot.new()
		var kind:="colossus" if r.h>REF*2. else ("climber" if mode=="reverse" else "equal")
		bot.setup(r,hero,kind,c.level,randi() if not auto_play else 11)
		bots.append(bot)
	if auto_play:
		var bot:=Bot.new()
		bot.setup(hero,rivals[0],"colossus" if mode=="reverse" else ("climber" if mode=="colossus" else "equal"),c.get("hero_level",.6),int(c.get("seed",3)))
		bots.append(bot)
	for at in [Vector2(-9,4),Vector2(11,-3),Vector2(-14,-10),Vector2(16,11),Vector2(5,20)]: world.spawn_rock(Vector3(at.x,0,at.y),world.rng.randf_range(.9,1.3))
	for at in [Vector2(-18,3),Vector2(19,-12),Vector2(-6,22),Vector2(22,20)]: world.spawn_food(Vector3(at.x,0,at.y))
	hero.keen=true
	hud.hero=hero
	hud.rivals=rivals
	hud.banner=""
	camera.hero=hero
	# Against a colossus the whole fight is seen from further back.
	camera.room=1.9 if rivals.any(func(r): return r.h>hero.h*2.5) else 1.
	hud.stage_world=world
	camera.started=false
	camera.follow(0.)
	hud.close()
	playing=true

func resume() -> void:
	if result!="" or hero==null: return
	hud.close()
	playing=true

func pause() -> void:
	playing=false
	hero.intent.clear()
	hud.open("잠시 멈춤",result=="")

func _unhandled_input(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				if playing: pause()
				else: resume()
				return
			KEY_ENTER,KEY_KP_ENTER:
				if not playing: hud.begin()
				elif result!="": start(choice)
				return
	if e is InputEventMouseButton and e.pressed and playing: _wheel(e)
	if playing and not auto_play and hero!=null: pad.event(e,hero.intent)

func _wheel(e:InputEventMouseButton) -> void:
	if e.button_index==MOUSE_BUTTON_WHEEL_UP: camera.wheel(-1.)
	if e.button_index==MOUSE_BUTTON_WHEEL_DOWN: camera.wheel(1.)

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and playing and not auto_play and hero!=null: hero.intent.clear()

func _physics_process(dt:float) -> void:
	if not playing: return
	slow=maxf(0.,slow-dt)
	rate=lerpf(rate,.35 if slow>0. else 1.,1.-exp(-14.*dt))
	var step:=dt*rate
	if not auto_play: pad.poll(hero.intent,camera,hero,get_viewport().get_mouse_position())
	for b in bots: b.step(step)
	game.step(step)
	world.step(step)
	world.watch(hero)
	_pick_up_food()
	stats.time+=step
	camera.follow(dt)
	camera.clear_view(game.fighters,dt)
	for r in rings: r[0].show_for(r[1])
	for r in rivals: r.rig.set_outline(game.threat_band(hero,r) if r.alive() and hero.alive() else -1)
	_show_marks()
	hud.hint_text=hint()
	hud.refresh(dt)
	_judge(dt)

# Food is taken in by walking up to it.
func _pick_up_food() -> void:
	if not hero.alive() or not hero.state in ["move","brace"]: return
	for p in game.props:
		if p.gone or p.held_by!=null or p.food<=0. or p.loose() or not p.resting: continue
		if Vector2(p.position.x,p.position.z).distance_to(hero.at())-p.r-hero.radius()<.2*hero.h:
			hero.say(p.taste(),"good")
			p.feed(hero)
			game.note("absorb",hero,.5,p.position)

func _show_marks() -> void:
	for i in marks.size():
		var m:MeshInstance3D=marks[i]
		m.visible=i<game.stomp_marks.size()
		if not m.visible: continue
		var s:Dictionary=game.stomp_marks[i]
		var k:float=1.-s.left/s.total
		m.position=Vector3(s.at.x,.08,s.at.z)
		m.scale=Vector3(s.r,1,s.r)*lerpf(.35,1.,k)
		m.material_override.albedo_color.a=lerpf(.25,.6,k)

func _judge(dt:float) -> void:
	if result=="":
		if not hero.alive(): result="lost"
		elif rivals.all(func(r): return not r.alive()): result="won"
		if result!="": slow=1.1
		return
	over+=dt
	if over>1.9 and hud.banner=="":
		hud.banner="승리!" if result=="won" else "쓰러졌다"
		hud.banner_sub="Enter 다시 싸우기   ·   Esc 상대와 스킬 바꾸기"
		var champ=hero if result=="won" else null
		if result=="lost":
			for r in rivals:
				if r.alive() and r.on_feet(): champ=r
		if champ!=null and champ.on_feet(): champ.enter("win")

# The few keys that matter in this very moment.
func hint() -> String:
	if result!="": return ""
	match hero.state:
		"climb":
			if hero.climb_on.state=="shake": return "Q  꽉 붙잡기!"
			if hero.climb_on.state=="fall": return "E  뛰어내리기!"
			if hero.climb_on.state=="pluck": return "손을 피해 움직이기!"
			match hero.climb_zone():
				"ankle","leg": return "좌클릭 발목 때리기   W 오르기   F 뜯어 먹기   E 뛰어내리기"
				"back": return "W 오르기   F 뜯어 먹고 커지기   A D 옆으로   Q 붙잡기"
				"head": return "A D W  머리를 당겨 넘어뜨리기   좌클릭 때리기   S 내려가기"
		"teeter": return "%s + Q  버티기!" % _against(hero.tilt)
		"held": return "WASD를 이리저리 흔들어 빠져나오기!"
		"down": return "WASD를 흔들어 %s" % ("밀쳐내기!" if hero.pinned_by!=null else "빨리 일어나기")
		"lock": return "앞으로 밀면서 좌클릭 연타!   우클릭 발로 밀어내기"
		"stomp":
			if hero.pinning!=null: return "우클릭을 누르고 있으면 계속 밟아 눌러요"
		"mount":
			if hero.pinning!=null and is_instance_valid(hero.pinning) and hero.pinning.limp>0.: return "기절!   E 두 주먹으로 끝내기"
			if hero.pinning!=null and "tussle" in hero.pinning and hero.pinning.tussle!=null:
				var fight=hero.pinning.tussle
				if fight.what=="buck": return "%s 누르고 버티기!  주먹은 잠깐 멈추기" % _against(fight.dir)
				if fight.what=="snap": return "물려고 한다!  입이 벌어지면 좌클릭"
			return "좌클릭 연타로 기절시키기   E 일어나기"
		"coil": return "누르고 있으면 더 높이"
		"dive":
			if hero.move_name=="dive": return "좌클릭 두 주먹 내려치기   우클릭 두 발 차기   R 붙잡기"
			return ""
		"arm": return "좌클릭을 누른 채 달려서 목에 걸기"
		"brace":
			for r in rivals:
				if r.state=="dive" and r.at().distance_to(hero.at())<1.6*hero.h: return "머리 위로 올 때 Q 떼기!"
		"hold":
			if hero.spin>0.: return "우클릭을 떼면 겨눈 쪽으로 던져요"
			if hero.carry!=null and "food" in hero.carry: return ("F 먹기   " if hero.carry.food>0. else "")+"좌클릭 휘둘러 치기   R 던지기   우클릭 누르면 돌려 던지기   C 내려놓기"
			if hero.light_load(): return "마우스로 휘두르기   좌클릭 때리기   우클릭 걷어차기   R 던지기   F 삼키기"
			if hero.carry!=null and hero.carry.limp>0.: return "기절!   E 머리 내려찍기   우클릭 누르면 돌려 던져 박살"
			if hero.hold_kind=="back": return "마우스를 좌우로 크게: 넘어뜨리기   우클릭 누르면 돌려 던지기"
			if hero.hold_kind=="head": return "좌클릭 연타로 바를 비우면 기절   우클릭 무릎차기, 누르면 돌려 던지기"
			return "좌클릭 박치기로 바를 비우면 기절   우클릭 무릎차기, 누르면 돌려 던지기   R 밀쳐 던지기"
	if hero.counter>0.: return "지금 치면 반격!"
	if hero.charged: return "그대로 부딪히면 어깨치기   우클릭 슬라이딩으로 다리 걸기"
	if not hero.climbers.is_empty(): return "Q 털어내기   R 떼어 내기   E 뒤로 깔아뭉개기"
	if game.downed_near(hero)!=null: return "R 올라타서 파운딩   좌클릭 내려치기   우클릭 밟기"
	for r in rivals:
		if r.alive() and r.h>hero.h*1.7 and r.lying(): return "좌클릭 연타!  머리가 급소" if game.head_down(hero,r) else "쓰러졌다!  머리로 달려가 때리기"
		if r.alive() and r.h>hero.h*1.7 and r.on_feet() and game.nearest_skin(hero,r).gap<2.2*hero.h: return "커서로 부위를 가리키고 R: 뛰어올라 매달리기"
	for p in game.props:
		if p.held_by==null and not p.loose() and Vector2(p.position.x,p.position.z).distance_to(hero.at())<.55*hero.h+p.r: return hands_hint(p)
	return ""

func hands_hint(p) -> String:
	return "F 훔쳐 먹기   R 집기" if p.has_meta("good") else "R 집기"

func _against(lean:Vector2) -> String:
	return camera.key_against(lean)

# Spark, camera push and sound of a blow, all from its force, place and direction.
func _blow_landed(b:Dictionary,at:Vector3,force:float,near:float) -> String:
	if sparks==null:
		sparks=Spark.new()
		add_child(sparks)
	var across:float=b.dir.dot(camera.to_world(Vector2(1,0)))
	var tone:=Color("#ffd98a") if not b.soft else Color("#a9d4ff")
	if force>.95: tone=Color("#ff9d52")
	sparks.burst(at,lerpf(.16,.62,clampf(force/1.5,0.,1.))*minf(b.to.h,b.by.h*1.6),PI if across<0. else 0.,tone,lerpf(.13,.26,clampf(force,0.,1.)))
	if b.by==hero or b.to==hero: camera.thump(b.dir,clampf(force*(.8 if not b.soft else .4),.12,1.2)*near)
	if b.soft: return "block"
	if b.move.get("limb","")=="lower": return "boot"
	if force>.95: return "crunch"
	return "smack" if force>.42 or b.part=="head" else "hit"

func _happened(kind:String,who,at:Vector3,force:float) -> void:
	var size:float=who.h/ref
	var name:String={"stomp":"heavy","slam":"land","fall":"teeter","thud":"heavy","throw":"whoosh","fly":"grunt","lock":"block","harden":"block","ko":"grunt","knock":"step","finish":"land","daze":"teeter"}.get(kind,kind)
	var near:float=1./(1.+at.distance_to(hero.position)/(hero.h*4.))
	if not game.last_blow.is_empty(): name=_blow_landed(game.last_blow,at,force,near)
	sound.play(name,at,size,force)
	match kind:
		"hit":
			camera.kick(clampf(.12+.38*force,.15,.45)*near)
			world.dust(at,.10*hero.h,Color("#fff0cf"))
		"heavy","block":
			camera.kick(.60*near*clampf(force,.6,1.5))
			world.dust(at,.17*hero.h,Color("#ffe6b0"))
		"land":
			camera.kick(clampf(.55*force,.5,1.4)*near)
			world.dust(at,.35*who.h)
			world.dust(at+Vector3(who.h*.25,0,0),.25*who.h)
			if who in rivals and who.h>hero.h*2.: slow=.5
		"slam","stomp":
			camera.kick(clampf(.7*force,.5,1.3)*near)
			world.dust(at,.30*who.h)
		"finish":
			camera.kick(1.1*near)
			slow=.32
			world.dust(at,.40*who.h)
		"crumble": camera.kick(.7*near)
		"step":
			if who.h>hero.h*2.:
				camera.kick(.42*near)
				world.dust(at,.10*who.h)
			elif force>1.4: world.dust(at,.12*who.h)
		"fall":
			if who in rivals and who.h<=hero.h*2.: slow=.22
		"fly","throw": camera.kick(.3*near)
