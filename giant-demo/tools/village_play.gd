extends SceneTree
# 마을 모드를 실제 화면으로 돌려 보고 장면마다 사진을 남긴다(눈으로 확인용, 테스트 아님).
#   Godot --path giant-demo -s res://tools/village_play.gd -- <출력 폴더> [장면 이름...]
# 리눅스 클라우드에서는 xvfb-run 으로 소프트웨어 렌더링해 찍는다(느리지만 모습 확인은 된다).

var g
var v
var out:="user://village_play"
var only:Array=[]

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()>0: out=args[0]
	for k in range(1,args.size()): only.append(args[k])
	DirAccess.make_dir_recursive_absolute(out)
	run.call_deferred()

func frames(n:int) -> void:
	for i in n: await process_frame

func physics(n:int) -> void:
	for i in n: await physics_frame

func shot(name:String) -> void:
	await process_frame
	await process_frame
	var img:=root.get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name+".png"))
	print("SHOT ",name)

func set_height(metres:float) -> void:
	var p=g.fighters[0]
	var lo:=50.
	var hi:=2000000.
	for k in 60:
		var mid:=sqrt(lo*hi)
		p.mass=mid
		p.refresh_size()
		if v.height_meters()<metres: lo=mid
		else: hi=mid
	p.mass=hi
	p.refresh_size()

func eye_camera(from:Vector3,to:Vector3,fov:=60.) -> Camera3D:
	var cam:=root.get_node_or_null("PlayCam") as Camera3D
	if cam==null:
		cam=Camera3D.new()
		cam.name="PlayCam"
		root.add_child(cam)
	cam.fov=fov
	cam.far=4000.
	cam.look_at_from_position(from,to)
	cam.make_current()
	return cam

func game_camera() -> void:
	var cam:=root.get_node_or_null("PlayCam") as Camera3D
	if cam!=null: cam.clear_current()
	g.camera.make_current()

func want(name:String) -> bool:
	return only.is_empty() or name in only

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await frames(2)
	g.start_village()
	await frames(3)
	v=g.village
	var p=g.fighters[0]
	var M:=func(x:float) -> float: return x/v.UNIT_M
	if want("walkers"):
		# People right beside a 1.8 m giant walk on their own legs.
		await physics(90)
		var at:Vector3=p.global_position
		eye_camera(at+Vector3(M.call(-5.),M.call(1.7),M.call(6.)),at+Vector3(M.call(3.),M.call(1.),M.call(-6.)))
		await shot("walkers")
	if want("quake"):
		game_camera()
		set_height(3.)
		for i in v.villagers:
			if i%5==0:
				v.pos[i]=p.global_position+Vector3(randf_range(-6,6),0,randf_range(-6,6))
				v.vel[i]=Vector3.ZERO
				v.tier[i]=v.DRAWN
		await physics(30)
		g.try_quake()
		await physics(30)
		var at:Vector3=p.global_position
		eye_camera(at+Vector3(M.call(-9.),M.call(4.),M.call(9.)),at)
		await shot("quake")
	if want("fight"):
		game_camera()
		set_height(4.)
		v.heat=60.
		v._update_stars(0.)
		for k in 40: v._step_defenders(1.)
		for i in range(v.villagers,v.pos.size()):
			if v.tier[i]!=v.GONE:
				var a:=randf()*TAU
				v.pos[i]=p.global_position+Vector3(cos(a),0,sin(a))*M.call(randf_range(3.,9.))
		await physics(150)
		var at:Vector3=p.global_position
		eye_camera(at+Vector3(M.call(-8.),M.call(3.),M.call(8.)),at+Vector3(0,M.call(1.),0))
		await shot("fight")
	for h in [4.5,9.,14.]:
		var name:="lod%d" % int(h*10)
		if not want(name) and not want("lod"): continue
		game_camera()
		set_height(h)
		await physics(90)
		await shot(name)
	if want("far"):
		# Crowd seen from far: sprites past 150 units, far meshes, near models.
		game_camera()
		set_height(1.8)
		await physics(30)
		var at:Vector3=p.global_position
		eye_camera(at+Vector3(0,M.call(40.),M.call(110.)),at+Vector3(0,0,M.call(-20.)),35.)
		await frames(4)
		await shot("far")
		eye_camera(at+Vector3(0,M.call(25.),M.call(70.)),at+Vector3(0,0,M.call(-10.)),20.)
		await frames(4)
		await shot("far_zoom")
	if want("giant20"):
		game_camera()
		set_height(20.)
		await physics(120)
		await shot("giant20")
	if want("giant50"):
		game_camera()
		set_height(50.)
		await physics(120)
		await shot("giant50")
	quit()
