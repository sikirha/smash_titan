extends SceneTree
# Staged pictures of the Medieval era's own tricks: a person thrown, a house torn out
# and swung, the castle breaking, the armoured giant.
#   xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/medieval_film.gd -- <folder> [person,house,castle,boss,end]

const DT := 1./60.
var s
var folder := "."

class Idle extends RefCounted:
	func step(_dt:float) -> void: pass

func _initialize() -> void:
	s=load("res://medieval.tscn").instantiate()
	s.save_path=""
	s.growth.save_path=""
	root.add_child(s)
	_film.call_deferred(OS.get_cmdline_user_args())

func run(time:float,stop:=Callable()) -> void:
	RenderingServer.render_loop_enabled=false
	var t:=0.
	while t<time:
		s._physics_process(DT)
		t+=DT
		if stop.is_valid() and stop.call(): break
	RenderingServer.render_loop_enabled=true

func shot(name:String) -> void:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder,name])
	print(name," ",s.hero.state," ",snappedf(s.hero.h,.1)," m chapter ",s.chapter)

func begin(chapter:int,mass:float) -> void:
	s.pilot=null
	s.start({"fresh":true,"chapter":chapter,"mass":mass,"seed":4})
	s.pilot=Idle.new()

func stand(at:Vector2,to:Vector2) -> void:
	var me=s.hero
	me.position=Vector3(at.x,0,at.y)
	me.facing=(to-at).normalized()
	me.look=me.facing
	me.intent.aim=Vector3(to.x,1.,to.y)
	s.camera.started=false

func nearest(at:Vector2,limit:float) -> Dictionary:
	var best:={}
	for t in s.world.things:
		if t.has("home") and t.fall<0. and t.tough<limit and (best.is_empty() or t.at.distance_to(at)<best.at.distance_to(at)): best=t
	return best

func _film(a:PackedStringArray) -> void:
	await process_frame
	s.set_physics_process(false)
	folder=a[0]
	var wanted:=a[1].split(",") if a.size()>1 else PackedStringArray(["person","house","castle","boss","end"])
	var me
	if "person" in wanted:
		begin(1,2300.)
		me=s.hero
		stand(Vector2(0,9),Vector2(0,0))
		var one=s.people.list[0]
		one.at=Vector2(0,8)
		one.mood="cower"
		one.t=0.
		run(.15)
		me.intent.tap("grab")
		run(1.,func(): return me.state=="hold")
		run(.5)
		await shot("person_held")
		me.intent.tap("grab")
		run(.42)
		await shot("person_thrown")
	if "house" in wanted:
		begin(3,42000.)
		me=s.hero
		var t:=nearest(Vector2(-6,34),4.4)
		stand(t.at+Vector2(0,t.r+.5*me.h),t.at)
		run(.15)
		me.intent.tap("grab")
		run(1.2,func(): return me.state=="hold")
		run(.5)
		await shot("house_held")
		me.intent.aim=Vector3(0,1.,-6.)
		run(.9)
		me.intent.tap("grab")
		run(.22)
		await shot("house_thrown")
		run(1.)
		await shot("house_burst")
	if "castle" in wanted:
		begin(4,420000.)
		me=s.hero
		run(1.)
		var tower=s.targets()[0].thing
		for m in s.targets(): if m.thing.at.y>tower.at.y or m.thing.at.x<tower.at.x and m.thing.at.y==tower.at.y: tower=m.thing
		stand(tower.at+Vector2(2.,tower.r+.6*me.h),tower.at)
		run(.1)
		s.world.hurt(tower,99.,Vector2(-1,-.3).normalized(),me)
		run(1.5)
		await shot("castle_tower")
	if "boss" in wanted:
		begin(5,1900000.)
		me=s.hero
		run(1.)
		if s.scene!="": s.skip_scene()
		var boss=s.role("boss")
		boss.position=Vector3(6,0,-40)
		stand(Vector2(0,-12),Vector2(6,-40))
		boss.facing=Vector2(0,1)
		run(1.2)
		await shot("boss_duel")
		boss.grace=0.
		boss.battered(14.,Vector2(0,-1))
		boss.grace=0.
		boss.battered(14.,Vector2(0,-1))
		run(.35)
		await shot("boss_plate")
	if "end" in wanted:
		begin(5,2500000.)
		run(1.)
		if s.scene!="": s.skip_scene()
		run(.2)
		var boss=s.role("boss")
		boss.grace=0.
		boss.hurt_by(s.hero,9999.,Vector2.UP)
		run(12.,func(): return s.hud.card_open)
		run(2.)
		await shot("end_card")
	quit()
