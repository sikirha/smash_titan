extends SceneTree
# 이집트 시대의 큰 장면을 만들어 찍는다. 화면이 필요하므로 xvfb에서:
#   xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/egypt_film.gd -- <폴더> <swing|stones|dive|beam|merge>
const DT := 1./60.

class Idle extends RefCounted:
	func step(_dt:float) -> void: pass

var s
var folder:String

func _initialize() -> void:
	root.size=Vector2i(1280,720)
	s=load("res://egypt.tscn").instantiate()
	s.save_path=""
	s.growth.save_path=""
	root.add_child(s)
	_film.call_deferred()

func begin(chapter:int,mass:float) -> void:
	s.pilot=null
	s.start({"fresh":true,"seed":4,"chapter":chapter,"mass":mass})
	s.pilot=Idle.new()

func run(time:float,each:=Callable()) -> void:
	for i in roundi(time/DT):
		if each.is_valid(): each.call()
		s._physics_process(DT)

func shoot(name:String) -> void:
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder+"/"+name+".png")

func kind(name:String):
	var best=null
	for b in s.beasts: if b.kind==name and (best==null or b.mass>best.mass): best=b
	return best

func _film() -> void:
	var args:=OS.get_cmdline_user_args()
	folder=args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	await process_frame
	s.set_physics_process(false)
	for scene in args.slice(1): await call("_"+scene)
	quit()

func _swing() -> void:
	begin(4,24000.)
	var foe=kind("cobra")
	var me=s.hero
	me.position=Vector3(-66,0,70)
	me.facing=Vector2(1,0)
	run(.3)
	foe.position=me.position+Vector3(.5*me.h,0,0)
	me.take(foe)
	me.hold_kind="tail"
	me.intent.tap("kick")
	for i in 3:
		run(.65,func(): me.intent.down["kick"]=true)
		await shoot("swing%d" % i)

func _stones() -> void:
	begin(3,12000.)
	var me=s.hero
	var t:Dictionary=s.world.grid[Vector3i(0,8,15)]
	me.position=Vector3(t.at.x+9.,0,t.at.y+12.)
	me.facing=Vector2(-.5,-1).normalized()
	me.look=me.facing
	run(.5)
	for x in [6,8,10]: s.world.uproot(s.world.grid[Vector3i(0,x,15)])
	for i in 3:
		run(.45)
		await shoot("stones%d" % i)

func _dive() -> void:
	begin(6,66000.)
	run(8.)
	var foe=kind("horus")
	var me=s.hero
	kind("anubis").position=Vector3(0,0,320)
	foe.position=me.position+Vector3(0,0,-16)
	foe.enter("move")
	foe.special()
	run(1.7)
	await shoot("dive0")
	run(.95)
	await shoot("dive1")

func _beam() -> void:
	begin(7,125000.)
	run(9.)
	var foe=s.role("boss")
	var me=s.hero
	foe.position=me.position+Vector3(6,0,-26)
	foe.facing=(me.at()-foe.at()).normalized()
	foe.enter("move")
	foe.intent.aim=me.position
	s.mind_of(foe).calm=false
	foe.begin("beam")
	run(1.5,func(): me.intent.move=Vector2(-1,.2))
	await shoot("beam0")

func _merge() -> void:
	begin(7,125000.)
	run(9.)
	var foe=s.role("boss")
	foe.hp=.4*foe.max_hp
	foe.enter("move")
	for i in 40:
		if s.scene=="merge": break
		run(.1)
	run(1.4)
	await shoot("merge0")
	run(1.7)
	await shoot("merge1")
	run(3.)
	await shoot("merge2")
